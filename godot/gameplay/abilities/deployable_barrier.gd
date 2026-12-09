class_name DeployableBarrier
extends StaticBody3D
## Deployable element barrier — full cover that blocks movement and (once
## deployed) bullets. Destructible with visible HP and element-specific
## behaviours.
##
## @remit Wave 1 standalone module. NO controller wiring. Wave 2 adds the
##        ability runner, HUD preview, and hitscan gating.
##
## Mech:    Ricochets Mech bullets (0 damage to barrier), highest HP.
## Photon:  Fastest deploy, emits blind pulse on destroy.
## Doppler: Slowest deploy, AoE knockback on deploy-complete and re-pulses
##          after absorbing enough Doppler-damage hits.

signal damaged(amount: float, ratio: float)
signal destroyed(element_type: int, position: Vector3)
signal blinded(position: Vector3, radius: float)
signal doppler_pulse_triggered(
	origin: Vector3, full_impulse_mps: float, full_radius_m: float, cutoff_radius_m: float
)
signal ricochet_occurred(
	hit_position: Vector3, hit_direction: Vector3, deflected_direction: Vector3
)
signal deploy_complete

const DEPLOY_START_SCALE_Y: float = 0.06

var data: BarrierData
var team: int = TeamId.Team.NEUTRAL
var current_health: float = 0.0
var blocks_bullets: bool = false
var is_dead: bool = false

var _deploy_progress: float = 0.0
var _is_deploying: bool = true
var _doppler_charge_hits: int = 0
var _collision_shape: CollisionShape3D = null
var _original_scale: Vector3 = Vector3.ONE
var _visual_shell: BarrierVisualShell = null


func _ready() -> void:
	_capture_collision_shape()
	if data != null:
		_configure_from_data()
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = data.barrier_size if data != null else Vector3(2.0, 1.5, 0.3)
		_collision_shape.shape = box
		add_child(_collision_shape)


func configure(p_data: BarrierData, p_team: int = TeamId.Team.NEUTRAL) -> void:
	data = p_data
	team = p_team
	_configure_from_data()


func _configure_from_data() -> void:
	if data == null:
		return
	current_health = data.max_health
	_is_deploying = true
	_deploy_progress = 0.0
	_doppler_charge_hits = 0
	is_dead = false
	blocks_bullets = false
	_capture_collision_shape()
	if _collision_shape != null:
		_original_scale = _collision_shape.scale
		_collision_shape.scale.y = DEPLOY_START_SCALE_Y
		var box: BoxShape3D = _collision_shape.shape as BoxShape3D
		if box == null:
			box = BoxShape3D.new()
			_collision_shape.shape = box
		box.size = data.barrier_size
	_refresh_visual_shell()


func is_deploying() -> bool:
	return _is_deploying


func get_deploy_progress() -> float:
	return _deploy_progress


func is_destroyed() -> bool:
	return is_dead


func take_damage(amount: float, attack_type: int) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"damage_dealt": 0.0,
		"ricochet": false,
		"ricochet_direction": Vector3.ZERO,
		"destroyed": false,
		"remaining_health": current_health,
	}

	if is_dead or amount <= 0.0:
		return result

	if not blocks_bullets:
		return result

	# Mech barrier ricochet: Mech bullets bounce off, deal no damage.
	if (
		data != null
		and data.element_type == DamageType.Type.MECH
		and attack_type == DamageType.Type.MECH
	):
		result["accepted"] = true
		result["ricochet"] = true
		result["damage_dealt"] = 0.0
		result["remaining_health"] = current_health
		return result

	# Standard element matrix lookup — shield_type = barrier's element,
	# has_active_shield = true (the barrier IS the shield).
	var mult: float = DamageType.multiplier_for(attack_type, data.element_type, true)
	var effective: float = amount * mult
	var damage_amount: float = minf(current_health, effective)
	current_health = maxf(0.0, current_health - damage_amount)
	result["accepted"] = true
	result["damage_dealt"] = damage_amount
	result["remaining_health"] = current_health

	var ratio: float = current_health / data.max_health if data.max_health > 0.0 else 0.0
	if _visual_shell != null:
		_visual_shell.update_health_ratio(ratio)
	damaged.emit(damage_amount, ratio)

	if current_health <= 0.0:
		result["destroyed"] = true
		_destroy()

	# Doppler charge tracking.
	if (
		data != null
		and data.element_type == DamageType.Type.DOPPLER
		and attack_type == DamageType.Type.DOPPLER
		and not is_dead
	):
		_doppler_charge_hits += 1
		if _doppler_charge_hits >= data.doppler_charge_threshold:
			_doppler_charge_hits = 0
			_emit_doppler_pulse()

	return result


func take_hit(
	base_damage: float,
	hit_position: Vector3 = Vector3.ZERO,
	attack_type: int = DamageType.Type.MECH,
	hit_direction: Vector3 = Vector3.ZERO,
) -> Dictionary:
	var result: Dictionary = take_damage(base_damage, attack_type)

	if result.get("ricochet", false):
		var deflected: Vector3 = _compute_ricochet_direction(hit_direction, hit_position)
		result["ricochet_direction"] = deflected
		ricochet_occurred.emit(hit_position, hit_direction, deflected)

	return result


func step_barrier(delta: float) -> void:
	if delta <= 0.0:
		return
	if not is_dead and _is_deploying:
		_step_deploy(delta)


func _step_deploy(delta: float) -> void:
	if data == null:
		_is_deploying = false
		_deploy_progress = 1.0
		blocks_bullets = true
		return

	var deploy_rate: float = 1.0 / maxf(data.deploy_seconds, 0.001)
	_deploy_progress = minf(1.0, _deploy_progress + deploy_rate * delta)
	if _visual_shell != null:
		_visual_shell.set_deploy_progress(_deploy_progress)

	if _collision_shape != null:
		var scale_y: float = lerpf(DEPLOY_START_SCALE_Y, _original_scale.y, _deploy_progress)
		var new_scale: Vector3 = _collision_shape.scale
		new_scale.y = scale_y
		_collision_shape.scale = new_scale

	if _deploy_progress >= 1.0:
		_is_deploying = false
		blocks_bullets = true
		if _collision_shape != null:
			_collision_shape.scale = _original_scale
		deploy_complete.emit()
		_handle_deploy_complete_element()


func _handle_deploy_complete_element() -> void:
	if data == null:
		return
	if data.element_type == DamageType.Type.DOPPLER:
		_emit_doppler_pulse()


func _emit_doppler_pulse() -> void:
	if data == null:
		return
	(
		doppler_pulse_triggered
		. emit(
			global_position,
			data.knockback_impulse_mps,
			data.knockback_full_radius,
			data.knockback_radius,
		)
	)


func _compute_ricochet_direction(hit_direction: Vector3, _hit_position: Vector3) -> Vector3:
	# Reflect the incoming hit direction around the barrier's surface normal.
	# The barrier faces -Z by default; bullets from the front (+Z → -Z)
	# reflect around the outward-facing normal (+Z) back toward the attacker.
	var surface_normal: Vector3 = global_transform.basis.z.normalized()
	var norm_dir: Vector3 = (
		hit_direction.normalized() if hit_direction.length_squared() > 0.0 else -surface_normal
	)
	return norm_dir.bounce(surface_normal).normalized()


func _refresh_visual_shell() -> void:
	if data == null:
		return
	if _visual_shell == null:
		_visual_shell = BarrierVisualShell.new()
		_visual_shell.name = "BarrierVisualShell"
		add_child(_visual_shell)
	_visual_shell.configure_shell(data.barrier_size, data.element_type)
	_visual_shell.set_deploy_progress(_deploy_progress)
	if data.max_health > 0.0:
		_visual_shell.update_health_ratio(current_health / data.max_health)


func _destroy() -> void:
	if is_dead:
		return
	is_dead = true
	if _visual_shell != null:
		_visual_shell.hide_shell()
	_disable_collision()

	destroyed.emit(data.element_type, global_position)

	if data != null and data.element_type == DamageType.Type.PHOTON:
		blinded.emit(global_position, data.blind_radius)


func _disable_collision() -> void:
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", true)
	collision_layer = 0
	collision_mask = 0


func _capture_collision_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			_collision_shape = child as CollisionShape3D
			_original_scale = _collision_shape.scale
			return
