extends GutTest
## Unit tests for Destiny-style AimAssist module: cone angle math, reticle
## friction curve, bullet magnetism candidate selection, and soft tracking
## direction sign.


func test_compute_angle_deg_zero_for_straight_ahead() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	var target: Vector3 = Vector3(0.0, 1.0, -10.0)
	var angle: float = AimAssist.compute_angle_deg(origin, forward, target)
	assert_almost_eq(angle, 0.0, 0.001)


func test_compute_angle_deg_90_for_perpendicular() -> void:
	var origin: Vector3 = Vector3.ZERO
	var forward: Vector3 = Vector3.FORWARD  # (0,0,-1) in Godot
	var target: Vector3 = Vector3(10.0, 0.0, 0.0)  # 90° right
	var angle: float = AimAssist.compute_angle_deg(origin, forward, target)
	assert_almost_eq(angle, 90.0, 0.01)


func test_reticle_friction_min_at_center_max_outside_cone() -> void:
	assert_almost_eq(
		AimAssist.compute_reticle_friction(0.0),
		AimAssist.FRICTION_MIN_SCALE,
		0.001,
	)
	assert_almost_eq(
		AimAssist.compute_reticle_friction(0.0, 5.5, 0.45),
		0.45,
		0.001,
	)
	assert_almost_eq(
		AimAssist.compute_reticle_friction(5.5, 5.5, 0.45),
		1.0,
		0.001,
	)
	assert_almost_eq(
		AimAssist.compute_reticle_friction(10.0, 5.5, 0.45),
		1.0,
		0.001,
	)
	assert_almost_eq(
		AimAssist.compute_reticle_friction(0.0, 5.5, 0.45, 0.0),
		1.0,
		0.001,
		"Zero weapon strength must disable centered friction",
	)


func test_reticle_friction_increases_monotonically() -> void:
	var prev: float = -1.0
	var cone: float = 5.5
	var angle_step: float = 0.0
	while angle_step <= cone:
		var val: float = AimAssist.compute_reticle_friction(angle_step, cone, 0.45)
		assert_true(val >= prev, "Friction should increase with angle")
		prev = val
		angle_step += 0.5


func test_reticle_friction_midpoint_is_between_min_and_max() -> void:
	var mid: float = AimAssist.compute_reticle_friction(2.75, 5.5, 0.45)  # 50% through cone
	assert_gt(mid, 0.45, "Midpoint friction > min")
	assert_lt(mid, 1.0, "Midpoint friction < max")


func test_magnetism_candidate_selection_tie_prefers_smaller_angle() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)

	# Two targets at equal distance; the closer angle breaks the tie.
	var body_candidate: Dictionary = {
		"point": Vector3(0.1, 1.0, -10.0),
		"is_crit": false,
		"zone": {},
	}
	var crit_candidate: Dictionary = {
		"point": Vector3(0.05, 1.0, -10.0),
		"is_crit": false,
		"zone": {},
	}

	var candidates: Array[Dictionary] = [body_candidate, crit_candidate]
	var best: Dictionary = (
		AimAssist
		. select_best_magnetism_candidate(
			origin,
			forward,
			candidates,
			AimAssist.MAGNETISM_ADS_CONE_DEG,
		)
	)
	assert_false(best.is_empty(), "Should find at least one candidate")
	assert_eq(best, crit_candidate, "Smaller angle should win a distance tie")


func test_magnetism_rejects_outside_cone() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)

	var far_candidate: Dictionary = {
		"point": Vector3(5.0, 1.0, -10.0),  # ~26° off, well outside 2.4° cone
		"is_crit": false,
		"zone": {},
	}

	var candidates: Array[Dictionary] = [far_candidate]
	var best: Dictionary = (
		AimAssist
		. select_best_magnetism_candidate(
			origin,
			forward,
			candidates,
			AimAssist.MAGNETISM_ADS_CONE_DEG,
		)
	)
	assert_true(best.is_empty(), "Candidate outside max cone should be rejected")


func test_magnetism_prefers_nearest_candidate_inside_cone() -> void:
	var origin: Vector3 = Vector3.ZERO
	var forward: Vector3 = Vector3.FORWARD
	var far_candidate: Dictionary = {
		"point": Vector3(0.0, 0.0, -50.0),
		"is_crit": false,
	}
	var near_candidate: Dictionary = {
		"point": Vector3(0.2, 0.0, -10.0),
		"is_crit": false,
	}
	var best: Dictionary = AimAssist.select_best_magnetism_candidate(
		origin, forward, [far_candidate, near_candidate], 2.0
	)
	assert_eq(best, near_candidate, "Nearest in-cone target should win")


func test_assist_strength_falls_off_to_zero_at_weapon_range() -> void:
	assert_almost_eq(AimAssist.compute_distance_falloff(1.0, 100.0), 1.0, 0.001)
	assert_almost_eq(AimAssist.compute_distance_falloff(100.0, 100.0), 0.0, 0.001)
	assert_almost_eq(AimAssist.compute_distance_falloff(101.0, 100.0), 0.0, 0.001)


func test_assist_scale_combines_weapon_strength_and_distance_falloff() -> void:
	assert_almost_eq(AimAssist.compute_assist_scale(0.5, 52.5, 100.0), 0.25, 0.001)
	assert_almost_eq(AimAssist.compute_assist_scale(1.5, 1.0, 100.0), 1.0, 0.001)


func test_zero_weapon_strength_disables_magnetism() -> void:
	var target: Dictionary = {"point": Vector3(0.1, 0.0, -10.0)}
	var best: Dictionary = AimAssist.select_best_magnetism_candidate(
		Vector3.ZERO, Vector3.FORWARD, [target], 2.0, 0.0
	)
	assert_true(best.is_empty(), "Zero weapon strength must disable magnetism")


func test_bullet_magnetism_accepts_target_inside_small_cone() -> void:
	var target: Dictionary = {"point": Vector3(0.2, 0.0, -10.0)}
	var best: Dictionary = AimAssist.select_best_magnetism_candidate(
		Vector3.ZERO, Vector3.FORWARD, [target], AimAssist.MAGNETISM_HIP_CONE_DEG
	)
	assert_eq(best, target, "Bullet magnetism should retain its small targeting cone")


func test_mouse_look_disables_sticky_assist() -> void:
	var controller: FpsController = FpsController.new()
	controller._last_look_was_stick = false
	controller._soft_tracking_delta = Vector2(0.1, 0.1)
	var friction: float = ShotTracer.update_aim_assist(controller, 0.016)
	assert_almost_eq(friction, 1.0, 0.001, "Mouse look should not receive friction")
	assert_eq(
		controller._soft_tracking_delta, Vector2.ZERO, "Mouse look should not receive tracking"
	)
	controller.free()


func test_soft_tracking_zero_outside_cone() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	var far_point: Vector3 = Vector3(5.0, 1.0, 0.0)  # ~90° off

	var delta: Vector2 = (
		AimAssist
		. compute_soft_tracking_delta(
			origin,
			forward,
			far_point,
			0.016,
		)
	)
	assert_eq(delta, Vector2.ZERO, "Soft tracking should be zero outside cone")


func test_soft_tracking_pulls_toward_target() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	# Target slightly to the right
	var target: Vector3 = Vector3(0.3, 1.0, -10.0)

	var delta: Vector2 = (
		AimAssist
		. compute_soft_tracking_delta(
			origin,
			forward,
			target,
			0.016,
		)
	)
	# Yaw should be negative (target to the right = rotate right = negative yaw)
	assert_lt(delta.x, 0.0, "Should pull yaw toward the target on the right")
	# Pitch should be near zero since target is at same height
	assert_almost_eq(delta.y, 0.0, 0.01)


func test_soft_tracking_pulls_upward() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	# Target above
	var target: Vector3 = Vector3(0.0, 1.3, -10.0)

	var delta: Vector2 = (
		AimAssist
		. compute_soft_tracking_delta(
			origin,
			forward,
			target,
			0.016,
		)
	)
	# Pitch should be negative (target above = look up = negative pitch)
	assert_lt(delta.y, 0.0, "Should pull pitch toward the target above")


func test_find_target_zone_returns_empty_for_no_zones() -> void:
	var result: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			null,  # space_state — unused when zones is empty
			Vector3.ZERO,
			Vector3.FORWARD,
			[],
			[],
			100.0,
			5.0,
		)
	)
	assert_true(result.is_empty(), "Empty zone list should return empty dict")
