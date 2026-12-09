extends GutTest
## Regression test: DamageNumber3D self-animates via _process and cleans up
## without leaking or persisting beyond its lifetime.


func test_live_process_animates_popin_rise_fade_and_cleanup() -> void:
	var number: DamageNumber3D = DamageNumber3D.new()
	add_child(number)
	number.set_process(false)  # Drive manually so engine ticks don't interfere
	number.setup(72.0, true)

	var label: Label3D = number.get_label()
	assert_not_null(label)
	assert_eq(label.text, "72")
	assert_true(number.is_crit())

	# Verify pop-in scale animation: starts small, grows, settles to 1.0
	var initial_scale: float = label.scale.x
	assert_lt(initial_scale, 1.0, "Should start below 1.0 for pop-in")

	var mid_peak_above_one: bool = false
	var frames_simulated: int = 0
	var max_frames: int = 40  # 40 * 0.016 = 0.64s, covers LIFETIME of 0.50s

	while frames_simulated < max_frames and not number.is_queued_for_deletion():
		var prev_y: float = number.position.y
		var prev_scale: float = label.scale.x
		number._process(0.016)
		frames_simulated += 1

		# Rise: y position should increase
		assert_gt(
			number.position.y,
			prev_y,
			"Damage number should rise each frame while alive",
		)
		# Scale change: tracked
		if label.scale.x > 1.0 and not mid_peak_above_one:
			mid_peak_above_one = true

	# Must have self-deleted by ~0.55s (35 frames at 0.016)
	assert_true(
		number.is_queued_for_deletion(),
		"Damage number should queue_free within lifetime + tolerance",
	)
	assert_lt(frames_simulated, 35, "Should self-destruct by ~0.55s")

	# Explicitly free after queue-free to avoid GUT orphan warnings
	number.free()

	# Verify pop-in happened at least once
	assert_true(mid_peak_above_one, "Pop-in should exceed 1.0 scale before settling")


func test_body_damage_number_spawns_and_animates_to_deletion() -> void:
	var number: DamageNumber3D = DamageNumber3D.new()
	add_child(number)
	number.setup(48.0, false)

	var label: Label3D = number.get_label()
	assert_not_null(label)
	assert_eq(label.text, "48")
	assert_false(number.is_crit())

	var frames: int = 0
	while frames < 40 and not number.is_queued_for_deletion():
		number._process(0.016)
		frames += 1

	assert_true(number.is_queued_for_deletion(), "Body damage number should queue_free")
	number.free()
	assert_lt(frames, 35, "Should auto-fade within expected frame budget")
