class_name HitboxZone
extends StaticBody3D
## Collision zone that forwards projectile/hitscan damage to its CombatTarget.

@export var is_crit: bool = false
@export var damage_multiplier: float = 1.0

var _target: CombatTarget = null


func _ready() -> void:
	add_to_group("combat_hitbox")


func get_target() -> CombatTarget:
	return _target


func configure_target(target: CombatTarget) -> void:
	_target = target


func is_active() -> bool:
	return collision_layer != 0 and is_instance_valid(_target) and _target.is_alive()


func get_aim_point() -> Vector3:
	var shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		return shape.global_position
	return global_position


func take_hit(
	base_damage: float,
	hit_position: Vector3 = Vector3.ZERO,
	attack_type: int = DamageType.Type.MECH,
) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"damage": 0.0,
		"is_crit": is_crit,
		"killed": false,
		"remaining_health": 0.0,
	}
	if not is_instance_valid(_target) or not _target.is_alive():
		return result
	return _target.apply_hit(base_damage, is_crit, damage_multiplier, hit_position, attack_type)
