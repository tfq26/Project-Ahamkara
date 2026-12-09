class_name AbilityRunner
extends Node
## Owns grenade ability cooldown, throw spawning, and detonation forwarding.
## Leaves a clean seam for the Phase 2.2 deployable barrier ability.

signal ability_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
)
signal detonated(impact_position: Vector3, hits: Array[Dictionary])
signal self_damage(damage: float, damage_type: int)

var ability_state: AbilityState
var ability_data: AbilityData
var movement_state: MovementState
var combat_audio: CombatAudio
var key_hint: String = ""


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


func tick(delta: float) -> void:
	if ability_state == null:
		return
	var previous_cooldown: float = ability_state.cooldown_remaining
	ability_state.tick(delta)
	if not is_equal_approx(previous_cooldown, ability_state.cooldown_remaining):
		_emit_changed()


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


func sync_state() -> void:
	_emit_changed()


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
