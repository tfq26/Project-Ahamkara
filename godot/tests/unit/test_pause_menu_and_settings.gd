extends GutTest
## Unit and invariant coverage for Issue #2 pause menu, settings, and resume guard.

const TEST_SETTINGS_PATH: String = "user://test_settings_qa.cfg"
const TEST_SETTINGS_FILE: String = "test_settings_qa.cfg"


func after_each() -> void:
	get_tree().paused = false
	Input.action_release("fire")
	_remove_test_settings()


func test_pause_action_is_registered() -> void:
	assert_true(InputMap.has_action(&"pause"), "InputMap should define the pause action")


func test_controller_ui_accept_cancel_bindings_include_joypad_buttons() -> void:
	assert_true(
		_action_has_joypad_button(&"ui_accept", JOY_BUTTON_A),
		"ui_accept should include Cross/A for controller menu confirmation",
	)
	assert_true(
		_action_has_joypad_button(&"ui_cancel", JOY_BUTTON_B),
		"ui_cancel should include Circle/B for controller menu cancel",
	)
	assert_true(
		_action_has_key(&"ui_accept", KEY_ENTER),
		"Controller bindings must preserve built-in keyboard ui_accept",
	)
	assert_true(
		_action_has_key(&"ui_cancel", KEY_ESCAPE),
		"Controller bindings must preserve built-in keyboard ui_cancel",
	)


func test_pause_menu_cross_button_activates_focused_resume() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)
	menu.open_pause()
	assert_true(menu.is_menu_open())

	var cross_press := InputEventJoypadButton.new()
	cross_press.button_index = JOY_BUTTON_A
	cross_press.pressed = true
	Input.parse_input_event(cross_press)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame

	cross_press.pressed = false
	Input.parse_input_event(cross_press)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame

	assert_false(
		menu.is_menu_open(),
		"Cross/A should activate the focused Resume button through ui_accept",
	)


func test_default_player_settings_validate_cleanly() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	assert_true(
		settings.validate().is_empty(),
		"Default PlayerSettings should pass validate(): %s" % ", ".join(settings.validate()),
	)


func test_out_of_range_settings_fail_validation_and_clamp_recovers() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	settings.mouse_sensitivity = 0.5
	settings.stick_look_sensitivity = 0.0
	settings.ads_sensitivity_multiplier = 9.0
	settings.fov_degrees = 140.0
	settings.stick_deadzone = 0.0
	settings.master_volume = -1.0

	assert_false(settings.validate().is_empty(), "Out-of-range values must fail validate()")
	settings.clamp_values()
	assert_true(
		settings.validate().is_empty(),
		"clamp_values() should recover valid ranges: %s" % ", ".join(settings.validate()),
	)


func test_reset_to_defaults_restores_every_field() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	settings.mouse_sensitivity = 0.009
	settings.stick_look_sensitivity = 5.5
	settings.ads_sensitivity_multiplier = 1.2
	settings.fov_degrees = 101.0
	settings.stick_deadzone = 0.25
	settings.invert_y = true
	settings.ads_toggle = true
	settings.aim_assist_enabled = false
	settings.master_volume = 0.2

	settings.reset_to_defaults()
	var defaults: PlayerSettings = PlayerSettings.new()
	assert_almost_eq(settings.mouse_sensitivity, defaults.mouse_sensitivity, 0.000001)
	assert_almost_eq(settings.stick_look_sensitivity, defaults.stick_look_sensitivity, 0.000001)
	assert_almost_eq(
		settings.ads_sensitivity_multiplier,
		defaults.ads_sensitivity_multiplier,
		0.000001,
	)
	assert_almost_eq(settings.fov_degrees, defaults.fov_degrees, 0.000001)
	assert_almost_eq(settings.stick_deadzone, defaults.stick_deadzone, 0.000001)
	assert_eq(settings.invert_y, defaults.invert_y)
	assert_eq(settings.ads_toggle, defaults.ads_toggle)
	assert_eq(settings.aim_assist_enabled, defaults.aim_assist_enabled)
	assert_almost_eq(settings.master_volume, defaults.master_volume, 0.000001)


func test_settings_save_and_load_round_trip() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	settings.mouse_sensitivity = 0.0042
	settings.stick_look_sensitivity = 3.25
	settings.ads_sensitivity_multiplier = 0.85
	settings.fov_degrees = 96.0
	settings.stick_deadzone = 0.18
	settings.invert_y = true
	settings.ads_toggle = true
	settings.aim_assist_enabled = false
	settings.master_volume = 0.35

	assert_eq(settings.save_to_path(TEST_SETTINGS_PATH), OK)
	var loaded: PlayerSettings = PlayerSettings.load_from_path(TEST_SETTINGS_PATH)
	assert_almost_eq(loaded.mouse_sensitivity, settings.mouse_sensitivity, 0.000001)
	assert_almost_eq(loaded.stick_look_sensitivity, settings.stick_look_sensitivity, 0.000001)
	assert_almost_eq(
		loaded.ads_sensitivity_multiplier,
		settings.ads_sensitivity_multiplier,
		0.000001,
	)
	assert_almost_eq(loaded.fov_degrees, settings.fov_degrees, 0.000001)
	assert_almost_eq(loaded.stick_deadzone, settings.stick_deadzone, 0.000001)
	assert_eq(loaded.invert_y, settings.invert_y)
	assert_eq(loaded.ads_toggle, settings.ads_toggle)
	assert_eq(loaded.aim_assist_enabled, settings.aim_assist_enabled)
	assert_almost_eq(loaded.master_volume, settings.master_volume, 0.000001)
	_remove_test_settings()


func test_pause_menu_opens_closes_and_switches_panels() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)
	watch_signals(menu)

	assert_false(menu.is_menu_open())
	assert_eq(menu.get_active_panel(), &"main")

	menu.open_pause()
	assert_true(menu.is_menu_open())
	assert_true(get_tree().paused)
	assert_signal_emitted_with_parameters(menu, "pause_toggled", [true])

	menu.show_panel(&"controls")
	assert_eq(menu.get_active_panel(), &"controls")
	menu.show_panel(&"settings")
	assert_eq(menu.get_active_panel(), &"settings")
	menu.show_panel(&"main")
	assert_eq(menu.get_active_panel(), &"main")

	menu.toggle_pause()
	assert_false(menu.is_menu_open())
	assert_false(get_tree().paused)
	assert_signal_emitted(menu, "resumed")
	assert_signal_emitted_with_parameters(menu, "pause_toggled", [false])


func test_settings_store_propagates_to_fps_controller_and_inverts_pitch() -> void:
	var store: SettingsStoreNode = get_node_or_null("/root/SettingsStore") as SettingsStoreNode
	assert_not_null(store, "SettingsStore autoload should be available")
	var original: PlayerSettings = _copy_settings(store.get_settings())
	var controller: FpsController = _make_controller()

	var updated: PlayerSettings = PlayerSettings.new()
	updated.mouse_sensitivity = 0.005
	updated.stick_look_sensitivity = 4.0
	updated.ads_sensitivity_multiplier = 0.9
	updated.fov_degrees = 100.0
	updated.stick_deadzone = 0.22
	updated.invert_y = true
	updated.ads_toggle = true
	updated.master_volume = 0.5
	store.update_settings(updated, false)

	assert_almost_eq(controller.mouse_sensitivity, 0.005, 0.000001)
	assert_almost_eq(controller.stick_look_sensitivity, 4.0, 0.000001)
	assert_almost_eq(controller.ads_sensitivity_multiplier, 0.9, 0.000001)
	assert_almost_eq(controller.stick_deadzone, 0.22, 0.000001)
	assert_eq(controller.invert_y, true)
	assert_eq(controller.ads_toggle, true)
	assert_almost_eq(controller.camera.fov, 100.0, 0.000001)

	controller.camera_pivot.rotation.x = 0.0
	controller._apply_look(0.0, 0.1)
	assert_true(controller.camera_pivot.rotation.x < 0.0, "Invert Y should flip pitch down")

	var non_inverted: PlayerSettings = _copy_settings(updated)
	non_inverted.invert_y = false
	store.update_settings(non_inverted, false)
	controller.camera_pivot.rotation.x = 0.0
	controller._apply_look(0.0, 0.1)
	assert_true(controller.camera_pivot.rotation.x > 0.0, "Normal pitch should look up")

	store.update_settings(original, false)


func test_resume_guard_suppresses_fire_until_release() -> void:
	var controller: FpsController = _make_controller()
	controller.on_resumed_from_pause()
	assert_true(controller.is_fire_suppressed())

	Input.action_press("fire")
	assert_false(
		controller.fire_weapon(),
		"Resume guard must block firing while the fire input is still held",
	)
	controller._update_weapon(0.016)
	assert_true(controller.is_fire_suppressed())

	Input.action_release("fire")
	controller._update_weapon(0.016)
	assert_false(controller.is_fire_suppressed())
	assert_true(controller.fire_weapon(), "Firing should resume after the input is released")


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	add_child_autofree(controller)
	return controller


func _copy_settings(source: PlayerSettings) -> PlayerSettings:
	var copy: PlayerSettings = PlayerSettings.new()
	copy.mouse_sensitivity = source.mouse_sensitivity
	copy.stick_look_sensitivity = source.stick_look_sensitivity
	copy.ads_sensitivity_multiplier = source.ads_sensitivity_multiplier
	copy.fov_degrees = source.fov_degrees
	copy.stick_deadzone = source.stick_deadzone
	copy.invert_y = source.invert_y
	copy.ads_toggle = source.ads_toggle
	copy.aim_assist_enabled = source.aim_assist_enabled
	copy.master_volume = source.master_volume
	return copy


func _action_has_joypad_button(action: StringName, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = event as InputEventJoypadButton
			if int(joy_event.button_index) == button_index:
				return true
	return false


func _action_has_key(action: StringName, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if int(key_event.keycode) == keycode:
				return true
	return false


func _remove_test_settings() -> void:
	var dir: DirAccess = DirAccess.open("user://")
	if dir != null and dir.file_exists(TEST_SETTINGS_FILE):
		dir.remove(TEST_SETTINGS_FILE)


func test_main_panel_copy_build_details_button_keeps_confirmation() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)
	menu.open_pause()
	var panel: Node = menu.find_child("MainPanel", true, false)
	for child: Node in panel.get_children():
		if child is Button and child.text == "Copy build details":
			child.pressed.emit()
			assert_eq(child.text, "Copied")
			menu.close_pause()
			menu.open_pause()
			assert_eq(child.text, "Copied")
			return
	fail_test("Main panel is missing the Copy build details button")
