class_name CombatTarget
extends Node3D
## Respawning target dummy with body/head hitboxes, hit flash, and strafing.

signal damaged(amount: float, is_crit: bool, hit_position: Vector3)
signal eliminated(hit_position: Vector3)
signal respawned

@export var data: TargetData = preload("res://data/combat/target_standard.tres")
@export var strafe_distance_override: float = -1.0
@export var strafe_speed_override: float = -1.0

var _current_health: float = 0.0
var _is_alive: bool = true
var _respawn_remaining: float = 0.0
var _hit_flash_remaining: float = 0.0
var _flash_is_crit: bool = false
var _strafe_phase: float = 0.0
var _visual_root: Node3D = null
var _body_hitbox: HitboxZone = null
var _head_hitbox: HitboxZone = null
var _body_material: StandardMaterial3D = null
var _head_material: StandardMaterial3D = null
var _body_base_albedo: Color = Color.WHITE
var _head_base_albedo: Color = Color.WHITE
var _body_collision_layer: int = 1
var _body_collision_mask: int = 1
var _head_collision_layer: int = 1
var _head_collision_mask: int = 1


func _init() -> void:
	if data != null:
		_current_health = data.max_health


func _ready() -> void:
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	_body_hitbox = get_node_or_null("VisualRoot/BodyHitbox") as HitboxZone
	_head_hitbox = get_node_or_null("VisualRoot/HeadHitbox") as HitboxZone

	if data != null:
		_current_health = data.max_health
	_is_alive = true

	if _body_hitbox != null:
		_body_collision_layer = _body_hitbox.collision_layer
		_body_collision_mask = _body_hitbox.collision_mask
		_body_hitbox.configure_target(self)
		_body_material = _prepare_mesh_material(
			_body_hitbox.get_node_or_null("BodyMesh") as MeshInstance3D
		)
	if _body_material != null:
		_body_base_albedo = _body_material.albedo_color

	if _head_hitbox != null:
		_head_collision_layer = _head_hitbox.collision_layer
		_head_collision_mask = _head_hitbox.collision_mask
		_head_hitbox.configure_target(self)
		_head_material = _prepare_mesh_material(
			_head_hitbox.get_node_or_null("HeadMesh") as MeshInstance3D
		)
	if _head_material != null:
		_head_base_albedo = _head_material.albedo_color

	_set_hitboxes_active(true)


func _process(delta: float) -> void:
	step_target(delta)


func apply_hit(
	base_damage: float,
	is_crit: bool,
	zone_multiplier: float,
	hit_position: Vector3 = Vector3.ZERO,
) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"damage": 0.0,
		"is_crit": is_crit,
		"killed": false,
		"remaining_health": _current_health,
	}
	if not _is_alive or data == null:
		return result

	var multiplier: float = maxf(zone_multiplier, 0.0)
	if is_crit:
		multiplier = maxf(multiplier, data.crit_multiplier)
	var damage: float = maxf(base_damage, 0.0) * multiplier
	_current_health = maxf(_current_health - damage, 0.0)
	var killed: bool = _current_health <= 0.0

	result["accepted"] = true
	result["damage"] = damage
	result["killed"] = killed
	result["remaining_health"] = _current_health

	_trigger_hit_flash(is_crit)
	damaged.emit(damage, is_crit, hit_position)
	if killed:
		_is_alive = false
		_respawn_remaining = maxf(data.respawn_seconds, 0.0)
		_set_hitboxes_active(false)
		_restore_hit_flash_visual()
		if _visual_root != null:
			_visual_root.visible = false
		eliminated.emit(hit_position)
	return result


func is_alive() -> bool:
	return _is_alive


func get_current_health() -> float:
	return _current_health


func step_target(delta: float) -> void:
	if delta <= 0.0:
		return
	if not _is_alive:
		_respawn_remaining -= delta
		if _respawn_remaining <= 0.0:
			_respawn()
		return

	_update_strafe(delta)
	_update_hit_flash(delta)


func _update_strafe(delta: float) -> void:
	if _visual_root == null:
		return
	var distance: float = _effective_strafe_distance()
	var speed: float = _effective_strafe_speed()
	if distance > 0.0 and speed > 0.0:
		_strafe_phase += speed * delta
		_visual_root.position.x = sin(_strafe_phase) * distance
	else:
		_visual_root.position.x = 0.0


func _effective_strafe_distance() -> float:
	if strafe_distance_override >= 0.0:
		return strafe_distance_override
	if data != null:
		return maxf(data.strafe_distance, 0.0)
	return 0.0


func _effective_strafe_speed() -> float:
	if strafe_speed_override >= 0.0:
		return strafe_speed_override
	if data != null:
		return maxf(data.strafe_speed, 0.0)
	return 0.0


func _update_hit_flash(delta: float) -> void:
	if _hit_flash_remaining <= 0.0:
		return
	_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
	var duration: float = data.hit_flash_seconds if data != null else 0.0
	var strength: float = _hit_flash_remaining / duration if duration > 0.0 else 0.0
	_set_hit_flash_visual(strength)


func _trigger_hit_flash(is_crit: bool) -> void:
	if data == null or data.hit_flash_seconds <= 0.0:
		return
	_flash_is_crit = is_crit
	_hit_flash_remaining = data.hit_flash_seconds
	_set_hit_flash_visual(1.0)


func _set_hit_flash_visual(strength: float) -> void:
	_restore_hit_flash_visual()
	var material: StandardMaterial3D = _head_material if _flash_is_crit else _body_material
	if material == null:
		return
	var base_albedo: Color = _head_base_albedo if _flash_is_crit else _body_base_albedo
	material.albedo_color = base_albedo.lerp(Color.WHITE, clampf(strength, 0.0, 1.0))


func _restore_hit_flash_visual() -> void:
	if _body_material != null:
		_body_material.albedo_color = _body_base_albedo
	if _head_material != null:
		_head_material.albedo_color = _head_base_albedo


func _prepare_mesh_material(mesh: MeshInstance3D) -> StandardMaterial3D:
	if mesh == null:
		return null
	var source: Material = mesh.material_override
	if source == null:
		source = mesh.get_active_material(0)
	var standard: StandardMaterial3D = source as StandardMaterial3D
	if standard == null:
		return null
	var instance: StandardMaterial3D = standard.duplicate() as StandardMaterial3D
	mesh.material_override = instance
	return instance


func _set_hitboxes_active(active: bool) -> void:
	_set_hitbox_active(_body_hitbox, _body_collision_layer, _body_collision_mask, active)
	_set_hitbox_active(_head_hitbox, _head_collision_layer, _head_collision_mask, active)


func _set_hitbox_active(
	hitbox: HitboxZone, collision_layer: int, collision_mask: int, active: bool
) -> void:
	if hitbox == null:
		return
	hitbox.collision_layer = collision_layer if active else 0
	hitbox.collision_mask = collision_mask if active else 0
	var shape: CollisionShape3D = hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.set_deferred("disabled", not active)


func _respawn() -> void:
	_is_alive = true
	_current_health = data.max_health if data != null else 0.0
	_respawn_remaining = 0.0
	_hit_flash_remaining = 0.0
	_strafe_phase = 0.0
	if _visual_root != null:
		_visual_root.position.x = 0.0
	_restore_hit_flash_visual()
	_set_hitboxes_active(true)
	if _visual_root != null:
		_visual_root.visible = true
	respawned.emit()
