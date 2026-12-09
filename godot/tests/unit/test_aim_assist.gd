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


func test_magnetism_candidate_selection_crit_preference() -> void:
	var origin: Vector3 = Vector3(0.0, 1.0, 0.0)
	var forward: Vector3 = Vector3(0.0, 0.0, -1.0)

	# Two candidates at the same angle, one crit
	var body_candidate: Dictionary = {
		"point": Vector3(0.1, 1.0, -10.0),
		"is_crit": false,
		"zone": {},
	}
	var crit_candidate: Dictionary = {
		"point": Vector3(-0.1, 1.0, -10.0),
		"is_crit": true,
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
	assert_true(
		bool(best.get("is_crit", false)),
		"Crit candidate should be preferred at similar angles",
	)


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
	var target: Vector3 = Vector3(0.0, 1.5, -10.0)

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
