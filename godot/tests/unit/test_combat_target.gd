extends GutTest

const MAGNUM_DAMAGE: float = 40.0
const AUTO_RIFLE_DAMAGE: float = 20.0
const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const TARGET_DATA: TargetData = preload("res://data/combat/target_standard.tres")


func test_target_standard_resource_loads_and_validates() -> void:
	assert_not_null(TARGET_DATA)
	assert_true(TARGET_DATA.validate().is_empty(), "Standard target data should be valid")
	assert_eq(TARGET_DATA.max_health, 150.0)
	assert_eq(TARGET_DATA.crit_multiplier, 1.5)


func test_target_data_validation_rejects_invalid_values() -> void:
	var data: TargetData = TargetData.new()
	data.max_health = 0.0
	data.crit_multiplier = 0.5
	data.respawn_seconds = -1.0
	data.hit_flash_seconds = -1.0
	data.strafe_distance = -1.0
	data.strafe_speed = -1.0
	assert_eq(data.validate().size(), 6)


func test_three_magnum_crits_eliminate_target() -> void:
	var target: CombatTarget = _make_target()
	var head: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone
	watch_signals(target)

	var first: Dictionary = head.take_hit(MAGNUM_DAMAGE)
	assert_true(bool(first["accepted"]))
	assert_eq(float(first["damage"]), 60.0)
	assert_true(bool(first["is_crit"]))
	assert_false(bool(first["killed"]))
	assert_eq(float(first["remaining_health"]), 90.0)

	var second: Dictionary = head.take_hit(MAGNUM_DAMAGE)
	assert_eq(float(second["damage"]), 60.0)
	assert_eq(float(second["remaining_health"]), 30.0)

	var third: Dictionary = head.take_hit(MAGNUM_DAMAGE, Vector3(0.0, 1.55, 0.0))
	assert_true(bool(third["killed"]))
	assert_eq(float(third["remaining_health"]), 0.0)
	assert_false(target.is_alive())
	assert_signal_emit_count(target, "damaged", 3)
	assert_signal_emitted_with_parameters(target, "eliminated", [Vector3(0.0, 1.55, 0.0)])


func test_five_auto_rifle_crits_eliminate_target() -> void:
	var target: CombatTarget = _make_target()
	var head: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone

	for shot_index: int in range(4):
		var result: Dictionary = head.take_hit(AUTO_RIFLE_DAMAGE)
		assert_true(bool(result["accepted"]))
		assert_eq(float(result["damage"]), 30.0)
		assert_true(bool(result["is_crit"]))
		assert_false(bool(result["killed"]), "Shot %d should not kill" % (shot_index + 1))
		assert_eq(float(result["remaining_health"]), 150.0 - 30.0 * float(shot_index + 1))

	var final_shot: Dictionary = head.take_hit(AUTO_RIFLE_DAMAGE)
	assert_true(bool(final_shot["killed"]))
	assert_eq(float(final_shot["remaining_health"]), 0.0)
	assert_false(target.is_alive())


func test_four_body_shots_eliminate_target() -> void:
	var target: CombatTarget = _make_target()
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone

	for shot_index: int in range(3):
		var result: Dictionary = body.take_hit(MAGNUM_DAMAGE)
		assert_true(bool(result["accepted"]))
		assert_eq(float(result["damage"]), 40.0)
		assert_false(bool(result["is_crit"]))
		assert_false(bool(result["killed"]), "Shot %d should not kill" % (shot_index + 1))
		assert_eq(float(result["remaining_health"]), 150.0 - 40.0 * float(shot_index + 1))

	var final_shot: Dictionary = body.take_hit(MAGNUM_DAMAGE)
	assert_true(bool(final_shot["killed"]))
	assert_eq(float(final_shot["remaining_health"]), 0.0)
	assert_false(target.is_alive())


func test_hits_while_dead_are_rejected() -> void:
	var target: CombatTarget = _make_target()
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	var head: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone

	target.apply_hit(200.0, false, 1.0)
	assert_false(target.is_alive())
	assert_eq(body.collision_layer, 0)
	assert_eq(head.collision_layer, 0)

	var body_result: Dictionary = body.take_hit(MAGNUM_DAMAGE)
	assert_false(bool(body_result["accepted"]))
	assert_eq(float(body_result["damage"]), 0.0)
	assert_eq(float(body_result["remaining_health"]), 0.0)

	var head_result: Dictionary = head.take_hit(MAGNUM_DAMAGE)
	assert_false(bool(head_result["accepted"]))

	var direct_result: Dictionary = target.apply_hit(MAGNUM_DAMAGE, true, 1.5)
	assert_false(bool(direct_result["accepted"]))


func test_respawn_restores_full_health_and_emits_signal() -> void:
	var target: CombatTarget = _make_target()
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	watch_signals(target)

	target.apply_hit(200.0, false, 1.0)
	assert_false(target.is_alive())
	assert_signal_emitted(target, "eliminated")

	target.step_target(1.0)
	assert_false(target.is_alive(), "Target should stay dead before respawn timer expires")
	target.step_target(1.0)

	assert_true(target.is_alive())
	assert_eq(target.get_current_health(), 150.0)
	assert_ne(body.collision_layer, 0)
	assert_signal_emitted(target, "respawned")

	var result: Dictionary = body.take_hit(MAGNUM_DAMAGE)
	assert_true(bool(result["accepted"]), "Respawned target should accept hits")
	assert_eq(float(result["remaining_health"]), 110.0)


func test_strafe_distance_moves_visual_root_laterally() -> void:
	var target: CombatTarget = _make_target()
	target.strafe_distance_override = 2.0
	target.strafe_speed_override = 2.0
	var visual_root: Node3D = target.get_node("VisualRoot") as Node3D

	target.step_target(0.25)
	var first_x: float = visual_root.position.x
	assert_gt(absf(first_x), 0.001, "Strafing target should move off center")

	target.step_target(0.25)
	assert_gt(
		absf(visual_root.position.x - first_x),
		0.0001,
		"Strafing target should keep moving over time",
	)
	assert_eq(visual_root.position.y, 0.0)
	assert_eq(visual_root.position.z, 0.0)


func _make_target() -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	add_child_autofree(target)
	target.set_process(false)
	return target
