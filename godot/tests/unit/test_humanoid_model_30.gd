extends GutTest
## Issue #30: Quaternius humanoid model with idle/walk locomotion.

const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")


func _make_target(strafe_distance: float, strafe_speed: float) -> CombatTarget:
	var data: TargetData = TargetData.new()
	data.max_health = 150.0
	data.crit_multiplier = 1.5
	data.respawn_seconds = 2.0
	data.hit_flash_seconds = 0.1
	data.strafe_distance = strafe_distance
	data.strafe_speed = strafe_speed
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.data = data
	target.has_shield = false
	add_child_autofree(target)
	target.set_process(false)
	return target


func _anim_player(target: CombatTarget) -> AnimationPlayer:
	return target.get_node("VisualRoot/RigModel/AnimationPlayer") as AnimationPlayer


func _has_anim(ap: AnimationPlayer, base: String) -> bool:
	if ap.has_animation(base):
		return true
	for lib in ap.get_animation_library_list():
		if ap.has_animation(String(lib) + "/" + base):
			return true
	return false


func test_scene_has_rig_model_with_locomotion_animations() -> void:
	var target: CombatTarget = _make_target(0.0, 0.0)
	var rig: Node3D = target.get_node("VisualRoot/RigModel") as Node3D
	assert_not_null(rig, "Quaternius rig must be instanced under VisualRoot")
	var ap: AnimationPlayer = _anim_player(target)
	assert_not_null(ap, "Rig must expose an AnimationPlayer")
	assert_true(_has_anim(ap, "Idle"), "Rig must have an Idle animation")
	assert_true(_has_anim(ap, "Walk"), "Rig must have a Walk animation")


func test_stationary_target_plays_idle() -> void:
	var target: CombatTarget = _make_target(0.0, 0.0)
	var ap: AnimationPlayer = _anim_player(target)
	assert_true(ap.current_animation == "Idle", "Stationary target plays idle")


func test_strafing_target_plays_walk() -> void:
	var target: CombatTarget = _make_target(2.0, 3.0)
	var ap: AnimationPlayer = _anim_player(target)
	target.step_target(0.05)
	assert_true(ap.current_animation == "Walk", "Strafing target plays walk")
	assert_true(target.get_node("VisualRoot").position.x > 0.0, "Strafe still drives movement")


func test_death_hides_rig_model() -> void:
	var target: CombatTarget = _make_target(0.0, 0.0)
	var rig: Node3D = target.get_node("VisualRoot/RigModel") as Node3D
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	var result: Dictionary = body.take_hit(500.0, Vector3.ZERO)
	assert_true(bool(result.get("killed", false)))
	assert_false(target.is_alive())
	assert_false(rig.is_visible_in_tree(), "Dead target must hide the humanoid model")
