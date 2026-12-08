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
		state.tick(0.2)

	assert_eq(state.ammo_in_mag, 0, "Magazine should be empty after 3 shots")
	assert_false(state.try_fire(), "Shot 4 must fail when magazine is empty")

	assert_true(state.start_reload(), "Reload should start when magazine is below max")
	state.tick(0.5)
	assert_false(state.try_fire(), "Cannot fire mid-reload")

	state.tick(0.6)
	assert_eq(state.ammo_in_mag, 3, "Magazine should refill once reload completes")
	assert_true(state.try_fire(), "Firing should succeed after reload completes")
