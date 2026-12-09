class_name AbilityRunner
extends Node
## Owns grenade and deployable-barrier cooldowns, world spawning, and ability
## signal forwarding. Barrier instances are world-owned so they survive death.

signal ability_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
)
signal detonated(impact_position: Vector3, hits: Array[Dictionary])
signal self_damage(damage: float, damage_type: int)
signal barrier_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
)
signal barrier_deployed(barrier: DeployableBarrier)
signal barrier_destroyed(element_type: int, position: Vector3)
signal barrier_damaged(barrier: DeployableBarrier, amount: float, ratio: float)
signal barrier_blinded(position: Vector3, radius: float)
signal barrier_doppler_pulse(
	origin: Vector3,
	full_impulse_mps: float,
	full_radius_m: float,
	cutoff_radius_m: float,
)
signal barrier_ricochet(
	hit_position: Vector3,
	hit_direction: Vector3,
	deflected_direction: Vector3,
)

const BARRIER_KEY_HINT: String = "F / RB"
const BARRIER_DISPLAY_NAME: String = "BARRIER"
const BARRIER_MECH_DATA: BarrierData = preload("res://data/abilities/barrier_mech.tres")
const BARRIER_PHOTON_DATA: BarrierData = preload("res://data/abilities/barrier_photon.tres")
const BARRIER_DOPPLER_DATA: BarrierData = preload("res://data/abilities/barrier_doppler.tres")

var ability_state: AbilityState
var ability_data: AbilityData
var movement_state: MovementState
var combat_audio: CombatAudio
var key_hint: String = ""
var barrier_state: BarrierAbilityState
var barrier_data: BarrierData
var barrier_key_hint: String = BARRIER_KEY_HINT
var active_barriers: Array[DeployableBarrier] = []
var last_deployed_barrier: DeployableBarrier


func setup(
	p_ability_state: AbilityState,
	p_ability_data: AbilityData,
	p_movement_state: MovementState,
	p_combat_audio: CombatAudio,
	p_key_hint: String,
) -> void:
	ability_state = p_ability_state
	ability_data = p_ability_data
	movement_state = p_movement_state
	combat_audio = p_combat_audio
	key_hint = p_key_hint


func setup_barrier(
	p_barrier_data: BarrierData,
	p_key_hint: String = BARRIER_KEY_HINT,
) -> void:
	if p_barrier_data == null:
		return
	if barrier_state == null:
		barrier_state = BarrierAbilityState.new(p_barrier_data)
	else:
		barrier_state.set_data(p_barrier_data)
	barrier_data = p_barrier_data
	barrier_key_hint = p_key_hint
	_emit_barrier_changed()


func set_barrier_element(element_type: int) -> void:
	var next_data: BarrierData = barrier_data_for_element(element_type)
	if barrier_state == null:
		barrier_state = BarrierAbilityState.new(next_data)
	else:
		barrier_state.set_data(next_data)
	barrier_data = next_data
	_emit_barrier_changed()


func barrier_data_for_element(element_type: int) -> BarrierData:
	match element_type:
		DamageType.Type.PHOTON:
			return BARRIER_PHOTON_DATA
		DamageType.Type.DOPPLER:
			return BARRIER_DOPPLER_DATA
		_:
			return BARRIER_MECH_DATA


func tick(delta: float) -> void:
	if ability_state != null:
		var previous_cooldown: float = ability_state.cooldown_remaining
		ability_state.tick(delta)
		if not is_equal_approx(previous_cooldown, ability_state.cooldown_remaining):
			_emit_changed()
	_tick_barrier(delta)


func try_throw_from(
	camera: Camera3D,
	world_anchor: Node3D,
	fallback_parent: Node,
	spawn_height: float,
	exclude_rids: Array[RID],
	self_position_provider: Callable,
) -> bool:
	var parent: Node = fallback_parent
	if is_inside_tree():
		var current_scene: Node = get_tree().current_scene
		if current_scene != null:
			parent = current_scene
	var origin: Vector3 = Vector3.UP * spawn_height
	var forward: Vector3 = Vector3.FORWARD
	if world_anchor != null:
		origin = world_anchor.global_position + Vector3.UP * spawn_height
		forward = -world_anchor.global_transform.basis.z
	if camera != null and camera.is_inside_tree():
		origin = camera.global_position
		forward = -camera.global_transform.basis.z
	return try_throw(origin, forward, parent, exclude_rids, self_position_provider)


func try_throw(
	origin: Vector3,
	forward: Vector3,
	parent: Node,
	exclude_rids: Array[RID],
	self_position_provider: Callable,
) -> bool:
	if ability_state == null or not ability_state.try_trigger():
		return false

	if movement_state != null:
		movement_state.cancel_sprint()
	if combat_audio != null:
		combat_audio.play_grenade_throw()

	var data: AbilityData = ability_state.data
	if data == null:
		data = ability_data
	if data == null or parent == null:
		return false

	var initial_velocity: Vector3 = forward * data.throw_speed + Vector3.UP * data.upward_boost
	var projectile: GrenadeProjectile = GrenadeProjectile.new()
	parent.add_child(projectile)
	var self_damage_config: Dictionary = {
		"allows_self_damage": data.allows_self_damage,
		"self_damage_scale": data.self_damage_scale,
		"damage_type": data.damage_type,
		"self_position_provider": self_position_provider,
	}
	(
		projectile
		. launch(
			origin,
			initial_velocity,
			data.max_damage,
			data.blast_radius,
			data.fuse_seconds,
			data.bounce_damping,
			data.max_bounces,
			data.detonate_on_target_hit,
			exclude_rids,
			self_damage_config,
		)
	)
	projectile.detonated.connect(_on_projectile_detonated)
	projectile.self_damage_triggered.connect(_on_projectile_self_damage)
	_emit_changed()
	return true


func try_deploy_barrier(
	origin: Vector3,
	forward: Vector3,
	parent: Node,
	element_type: int = DamageType.Type.MECH,
	p_team: int = TeamId.Team.GOVERNMENT,
) -> bool:
	if parent == null:
		return false
	var deploy_data: BarrierData = barrier_data_for_element(element_type)
	if barrier_state == null:
		barrier_state = BarrierAbilityState.new(deploy_data)
	else:
		barrier_state.set_data(deploy_data)
	barrier_data = deploy_data
	if not barrier_state.try_trigger():
		_emit_barrier_changed()
		return false

	if movement_state != null:
		movement_state.cancel_sprint()
	if combat_audio != null:
		combat_audio.play_barrier_deploy()

	var barrier: DeployableBarrier = DeployableBarrier.new()
	barrier.name = "DeployableBarrier"
	barrier.configure(deploy_data, p_team)
	barrier.destroyed.connect(_on_barrier_destroyed)
	barrier.damaged.connect(_on_barrier_damaged.bind(barrier))
	barrier.blinded.connect(_on_barrier_blinded)
	barrier.doppler_pulse_triggered.connect(_on_barrier_doppler_pulse)
	barrier.ricochet_occurred.connect(_on_barrier_ricochet)
	parent.add_child(barrier)

	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z)
	if flat_forward.length_squared() < 0.0001:
		flat_forward = Vector3.FORWARD
	var facing_basis: Basis = Basis.looking_at(flat_forward.normalized(), Vector3.UP)
	barrier.global_transform = Transform3D(facing_basis, origin)

	active_barriers.append(barrier)
	last_deployed_barrier = barrier
	barrier_deployed.emit(barrier)
	_emit_barrier_changed()
	return true


func reset_barrier_cooldown() -> void:
	if barrier_state == null:
		return
	barrier_state.reset()
	_emit_barrier_changed()


func sync_barrier_state() -> void:
	_emit_barrier_changed()


func get_barrier_cooldown_remaining() -> float:
	return barrier_state.cooldown_remaining if barrier_state != null else 0.0


func get_barrier_cooldown_total() -> float:
	if barrier_data == null:
		return 0.0
	return barrier_data.cooldown_seconds


func sync_state() -> void:
	_emit_changed()
	_emit_barrier_changed()


func _emit_changed() -> void:
	var display_name: String = ""
	var cooldown_remaining: float = 0.0
	var cooldown_total: float = 0.0
	var data: AbilityData = ability_data
	if ability_state != null:
		cooldown_remaining = ability_state.cooldown_remaining
		if ability_state.data != null:
			data = ability_state.data
	if data != null:
		display_name = data.display_name
		cooldown_total = data.cooldown_seconds
	ability_changed.emit(display_name, key_hint, cooldown_remaining, cooldown_total)


func _on_projectile_detonated(impact_position: Vector3, hits: Array[Dictionary]) -> void:
	detonated.emit(impact_position, hits)


func _on_projectile_self_damage(damage: float, damage_type: int) -> void:
	self_damage.emit(damage, damage_type)


func _tick_barrier(delta: float) -> void:
	if barrier_state != null:
		var previous_cooldown: float = barrier_state.cooldown_remaining
		barrier_state.tick(delta)
		if not is_equal_approx(previous_cooldown, barrier_state.cooldown_remaining):
			_emit_barrier_changed()
	for barrier: DeployableBarrier in active_barriers.duplicate():
		if not is_instance_valid(barrier):
			active_barriers.erase(barrier)
			continue
		barrier.step_barrier(delta)


func _emit_barrier_changed() -> void:
	(
		barrier_changed
		. emit(
			BARRIER_DISPLAY_NAME,
			barrier_key_hint,
			get_barrier_cooldown_remaining(),
			get_barrier_cooldown_total(),
		)
	)


func _on_barrier_destroyed(element_type: int, position: Vector3) -> void:
	for index: int in range(active_barriers.size() - 1, -1, -1):
		var barrier: DeployableBarrier = active_barriers[index]
		if not is_instance_valid(barrier) or barrier.is_destroyed():
			active_barriers.remove_at(index)
	barrier_destroyed.emit(element_type, position)


func _on_barrier_damaged(amount: float, ratio: float, barrier: DeployableBarrier) -> void:
	barrier_damaged.emit(barrier, amount, ratio)


func _on_barrier_blinded(position: Vector3, radius: float) -> void:
	barrier_blinded.emit(position, radius)


func _on_barrier_doppler_pulse(
	origin: Vector3, full_impulse_mps: float, full_radius_m: float, cutoff_radius_m: float
) -> void:
	barrier_doppler_pulse.emit(origin, full_impulse_mps, full_radius_m, cutoff_radius_m)


func _on_barrier_ricochet(
	hit_position: Vector3, hit_direction: Vector3, deflected_direction: Vector3
) -> void:
	barrier_ricochet.emit(hit_position, hit_direction, deflected_direction)
