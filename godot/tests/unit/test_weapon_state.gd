extends GutTest
## Behavioral invariant tests for WeaponData validation and WeaponState cadence/reload.


func test_prototype_hand_cannon_resource_is_valid() -> void:
	var weapon_data: WeaponData = load("res://data/weapons/hand_cannon_proto.tres") as WeaponData
	assert_not_null(weapon_data, "hand_cannon_proto.tres should load as WeaponData")
	assert_eq(weapon_data.validate().size(), 0, "hand_cannon_proto.tres should pass validation")


func test_emptying_magazine_blocks_next_shot_until_reload_completes() -> void:
	var data: WeaponData = WeaponData.new()
	data.mag_size = 3
	data.fire_rate_rps = 10.0
	data.reload_seconds = 1.0
	var state: WeaponState = WeaponState.new(data)

	for _i: int in range(3):
		assert_true(state.try_fire(), "Shot within mag capacity should succeed")
		state.tick(0.1)

	assert_eq(state.ammo_in_mag, 0, "Magazine should be empty after 3 shots")
	assert_false(state.try_fire(), "Shot 4 must fail when magazine is empty")

	assert_true(state.start_reload(), "Reload should start when magazine is below max")
	state.tick(0.5)
	assert_false(state.try_fire(), "Cannot fire mid-reload")

	state.tick(0.6)
	assert_eq(state.ammo_in_mag, 3, "Magazine should refill once reload completes")
	assert_true(state.try_fire(), "Firing should succeed after reload completes")


func test_emptying_magazine_auto_reloads_after_short_beat() -> void:
	var data: WeaponData = WeaponData.new()
	data.mag_size = 3
	data.fire_rate_rps = 10.0
	data.reload_seconds = 1.0
	var state: WeaponState = WeaponState.new(data)

	for shot_index: int in range(3):
		assert_true(state.try_fire(), "Shot within mag capacity should succeed")
		if shot_index < 2:
			state.tick(0.1)

	assert_eq(state.ammo_in_mag, 0, "Magazine should be empty after final shot")
	assert_true(state.auto_reload_pending, "Final shot should arm the auto-reload beat")
	assert_almost_eq(
		state.auto_reload_remaining,
		WeaponState.AUTO_RELOAD_DELAY_SECONDS,
		0.0001,
		"Auto-reload beat should start at the configured delay"
	)
	assert_false(state.is_reloading, "Reload must wait for the post-shot beat")

	state.tick(0.11)
	assert_true(state.auto_reload_pending, "Beat should still be pending before 0.12s elapses")
	assert_false(state.is_reloading, "Reload must not start before the beat elapses")

	state.tick(0.02)
	assert_false(state.auto_reload_pending, "Beat expiry should clear the pending flag")
	assert_true(state.is_reloading, "Beat expiry should start the reload")
	assert_almost_eq(state.reload_remaining, 1.0, 0.0001, "Reload should use weapon data")


func test_manual_reload_during_auto_reload_beat_cancels_pending_auto_reload() -> void:
	var data: WeaponData = WeaponData.new()
	data.mag_size = 2
	data.fire_rate_rps = 10.0
	data.reload_seconds = 0.5
	var state: WeaponState = WeaponState.new(data)

	assert_true(state.try_fire())
	state.tick(0.1)
	assert_true(state.try_fire())
	assert_true(state.auto_reload_pending, "Emptying the mag should arm auto reload")

	assert_true(state.start_reload(), "Manual reload should be allowed during the beat")
	assert_false(state.auto_reload_pending, "Manual reload should cancel the pending beat")
	assert_almost_eq(state.auto_reload_remaining, 0.0, 0.0001)
	assert_true(state.is_reloading, "Manual reload should start immediately")

	state.tick(0.5)
	assert_eq(state.ammo_in_mag, 2, "Manual reload should complete normally")
	assert_false(state.is_reloading)


func test_low_ammo_threshold_is_twenty_percent_of_magazine() -> void:
	var data: WeaponData = WeaponData.new()
	data.mag_size = 12
	var state: WeaponState = WeaponState.new(data)

	state.ammo_in_mag = 3
	assert_false(state.is_low_ammo(), "3/12 is above the 20% low-ammo threshold")

	state.ammo_in_mag = 2
	assert_true(state.is_low_ammo(), "2/12 is at or below the 20% low-ammo threshold")

	state.ammo_in_mag = 0
	assert_true(state.is_low_ammo(), "Empty magazine should read as low ammo")

	state.ammo_in_mag = 12
	assert_false(state.is_low_ammo(), "Full magazine should not read as low ammo")

	var zero_capacity_data: WeaponData = WeaponData.new()
	zero_capacity_data.mag_size = 0
	var zero_capacity_state: WeaponState = WeaponState.new(zero_capacity_data)
	assert_false(zero_capacity_state.is_low_ammo(), "Zero-capacity data must not divide by zero")
