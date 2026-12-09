extends GutTest

const TEST_MAG_SIZE: int = 2
const TEST_FIRE_RATE: float = 10.0
const TEST_RELOAD_SECONDS: float = 0.5


func test_input_actions_are_registered() -> void:
	var actions: Array[StringName] = [
		&"fire",
		&"reload",
		&"look_left",
		&"look_right",
		&"look_up",
		&"look_down",
		&"move_left",
		&"move_right",
		&"move_forward",
		&"move_backward",
		&"jump",
		&"weapon_slot_1",
		&"weapon_slot_2",
		&"weapon_swap",
	]
	for action: StringName in actions:
		assert_true(InputMap.has_action(action), "InputMap should define %s" % action)


func test_stick_curve_is_zero_inside_radial_deadzone() -> void:
	assert_eq(LookMath.apply_stick_curve(Vector2.ZERO), Vector2.ZERO)
	assert_eq(LookMath.apply_stick_curve(Vector2(0.06, 0.06)), Vector2.ZERO)
	assert_eq(LookMath.apply_stick_curve(Vector2(0.12, 0.0)), Vector2.ZERO)


func test_stick_curve_is_strictly_monotonic_above_deadzone() -> void:
	var previous: float = 0.0
	for magnitude: float in [0.2, 0.4, 0.6, 0.8, 1.0]:
		var current: float = LookMath.apply_stick_curve(Vector2(magnitude, 0.0)).length()
		assert_gt(current, previous, "Stick response should increase with input magnitude")
		previous = current


func test_stick_curve_clamps_to_unit_length_and_preserves_direction() -> void:
	var diagonal: Vector2 = LookMath.apply_stick_curve(Vector2(0.3, -0.4))
	var expected_magnitude: float = pow((0.5 - 0.12) / (1.0 - 0.12), 1.8)
	assert_almost_eq(diagonal.length(), expected_magnitude, 0.0001)
	assert_true(diagonal.normalized().is_equal_approx(Vector2(0.6, -0.8)))

	var max_input: Vector2 = LookMath.apply_stick_curve(Vector2(1.0, 0.0))
	assert_almost_eq(max_input.length(), 1.0, 0.0001)

	var over_input: Vector2 = LookMath.apply_stick_curve(Vector2(3.0, 0.0))
	assert_almost_eq(over_input.length(), 1.0, 0.0001)


func test_controller_fire_reload_and_signal_invariants() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data())
	watch_signals(controller)

	assert_true(controller.fire_weapon(), "First shot should succeed with a loaded magazine")
	assert_signal_emitted(controller, "shot_fired")
	assert_signal_emitted_with_parameters(controller, "ammo_changed", [1, TEST_MAG_SIZE, false])
	assert_false(controller.fire_weapon(), "Cadence should reject an immediate second shot")

	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon(), "Second shot should succeed after cooldown")
	assert_eq(controller.weapon_state.ammo_in_mag, 0)
	assert_false(controller.fire_weapon(), "Empty magazine should reject firing")

	assert_true(controller.reload_weapon(), "Reload should start below max ammo")
	assert_signal_emitted_with_parameters(controller, "ammo_changed", [0, TEST_MAG_SIZE, true])
	controller.advance_weapon(TEST_RELOAD_SECONDS * 0.5)
	assert_true(controller.weapon_state.is_reloading)

	controller.advance_weapon(TEST_RELOAD_SECONDS * 0.5)
	assert_false(controller.weapon_state.is_reloading)
	assert_signal_emitted_with_parameters(
		controller, "ammo_changed", [TEST_MAG_SIZE, TEST_MAG_SIZE, false]
	)
	assert_true(controller.fire_weapon(), "Reloaded weapon should fire again")

	for shot_index: int in range(2):
		var shot_params: Array = get_signal_parameters(controller, "shot_fired", shot_index)
		assert_false(shot_params[0], "Unobstructed test ray should report a miss")


func test_combat_hud_formats_ammo_and_flashes_hitmarker() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_ammo_changed(7, 12, false)
	assert_eq(hud.get_ammo_text(), "7 / 12")
	hud.on_ammo_changed(7, 12, true)
	assert_eq(hud.get_ammo_text(), "RELOADING...")

	hud.on_shot_fired(false)
	assert_false(hud.is_hitmarker_visible())
	hud.on_shot_fired(true)
	assert_true(hud.is_hitmarker_visible())


func _make_weapon_data() -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.weapon_id = &"test_hand_cannon"
	data.display_name = "Test Hand Cannon"
	data.damage = 40.0
	data.fire_rate_rps = TEST_FIRE_RATE
	data.mag_size = TEST_MAG_SIZE
	data.reload_seconds = TEST_RELOAD_SECONDS
	return data


func _make_controller(data: WeaponData) -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = data

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	add_child_autofree(controller)
	return controller
