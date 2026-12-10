extends GutTest
## Regression tests for Issue #37: HUD auto-fit to window and UI Scale slider.

const TEST_SETTINGS_FILE: String = "test_ui_scale_37.cfg"


func after_each() -> void:
	_remove_test_settings()


# ---------------------------------------------------------------------------
# Requirement 1: Stretch mode is configured (canvas_items, expand)
# ---------------------------------------------------------------------------


func test_stretch_mode_is_canvas_items_with_expand() -> void:
	var mode: String = ProjectSettings.get_setting("display/window/stretch/mode")
	assert_eq(mode, "canvas_items", "Stretch mode must be canvas_items for 2D UI auto-fit")

	var aspect: String = ProjectSettings.get_setting("display/window/stretch/aspect")
	assert_eq(aspect, "expand", "Stretch aspect must be expand to keep proportions")


# ---------------------------------------------------------------------------
# Requirement 2: Slider range is 0.5 to 2.0, default 1.0
# ---------------------------------------------------------------------------


func test_ui_scale_constants_and_defaults() -> void:
	assert_eq(PlayerSettings.UI_SCALE_MIN, 0.5, "UI_SCALE_MIN should be 0.5")
	assert_eq(PlayerSettings.UI_SCALE_MAX, 2.0, "UI_SCALE_MAX should be 2.0")
	assert_eq(PlayerSettings.UI_SCALE_DEFAULT, 1.0, "UI_SCALE_DEFAULT should be 1.0")
	assert_eq(PlayerSettings.UI_SCALE_STEP, 0.25, "UI_SCALE_STEP should be 0.25")

	var settings: PlayerSettings = PlayerSettings.new()
	assert_eq(settings.ui_scale, 1.0, "Default ui_scale value should be 1.0")
	assert_true(
		settings.validate().is_empty(),
		"Default PlayerSettings must validate: %s" % ", ".join(settings.validate()),
	)


func test_ui_scale_clamps_to_new_range() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	settings.ui_scale = 3.0
	settings.clamp_values()
	assert_eq(settings.ui_scale, 2.0, "ui_scale above max must clamp to 2.0")

	settings.ui_scale = 0.1
	settings.clamp_values()
	assert_eq(settings.ui_scale, 0.5, "ui_scale below min must clamp to 0.5")


# ---------------------------------------------------------------------------
# Requirement 3: Scale change reaches every 2D widget
# ---------------------------------------------------------------------------


func test_ui_scale_changes_combat_hud_root_scale() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_ui_scale_changed(0.5)
	assert_eq(hud.scale, Vector2(0.5, 0.5), "CombatHud root scale should be set to 0.5")

	hud.on_ui_scale_changed(1.0)
	assert_eq(hud.scale, Vector2(1.0, 1.0), "CombatHud root scale should be set to 1.0")

	hud.on_ui_scale_changed(2.0)
	assert_eq(hud.scale, Vector2(2.0, 2.0), "CombatHud root scale should be set to 2.0")


func test_ui_scale_clamps_at_combat_hud_level() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_ui_scale_changed(3.0)
	assert_eq(hud.scale, Vector2(2.0, 2.0), "scale above max must clamp to 2.0")

	hud.on_ui_scale_changed(0.1)
	assert_eq(hud.scale, Vector2(0.5, 0.5), "scale below min must clamp to 0.5")


# ---------------------------------------------------------------------------
# Requirement 4: Damage numbers ignore the UI scale
# ---------------------------------------------------------------------------


func test_damage_number_has_no_ui_scale_method() -> void:
	var dn: DamageNumber3D = DamageNumber3D.new()
	add_child_autofree(dn)
	assert_false(dn.has_method("set_ui_scale"), "DamageNumber3D must not have set_ui_scale")


func test_damage_number_is_world_space_not_control() -> void:
	var dn: DamageNumber3D = DamageNumber3D.new()
	add_child_autofree(dn)
	assert_true(dn is Node3D, "DamageNumber3D must be Node3D (world-space, not 2D UI)")
	assert_false(dn.is_class("Control"), "DamageNumber3D must not be a Control node")


# ---------------------------------------------------------------------------
# Requirement 5: Old saved 1.5 migrates to 1.0
# ---------------------------------------------------------------------------


func test_old_default_ui_scale_migrates_to_1_0() -> void:
	var config: ConfigFile = ConfigFile.new()
	# Simulate an old-build save with the legacy default ui_scale = 1.5
	config.set_value("player_settings", "mouse_sensitivity", 0.0022)
	config.set_value("player_settings", "stick_look_sensitivity", 2.4)
	config.set_value("player_settings", "ads_sensitivity_multiplier", 0.6)
	config.set_value("player_settings", "fov_degrees", 90.0)
	config.set_value("player_settings", "stick_deadzone", 0.12)
	config.set_value("player_settings", "invert_y", false)
	config.set_value("player_settings", "ads_toggle", false)
	config.set_value("player_settings", "aim_assist_enabled", true)
	config.set_value("player_settings", "sprint_toggle", false)
	config.set_value("player_settings", "master_volume", 1.0)
	config.set_value("player_settings", "ui_scale", 1.5)  # old default

	var path: String = "user://%s" % TEST_SETTINGS_FILE
	assert_eq(config.save(path), OK, "Test config must save successfully")

	var loaded: PlayerSettings = PlayerSettings.load_from_path(path)
	assert_eq(
		loaded.ui_scale,
		1.0,
		"Old default ui_scale 1.5 must migrate to new default 1.0",
	)


func test_new_values_are_preserved_after_save_load() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	settings.ui_scale = 0.75
	var path: String = "user://%s" % TEST_SETTINGS_FILE
	assert_eq(settings.save_to_path(path), OK)

	var loaded: PlayerSettings = PlayerSettings.load_from_path(path)
	assert_eq(loaded.ui_scale, 0.75, "New value 0.75 should be preserved on reload")

	settings.ui_scale = 2.0
	assert_eq(settings.save_to_path(path), OK)
	loaded = PlayerSettings.load_from_path(path)
	assert_eq(loaded.ui_scale, 2.0, "New value 2.0 should be preserved on reload")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _remove_test_settings() -> void:
	var dir: DirAccess = DirAccess.open("user://")
	if dir != null and dir.file_exists(TEST_SETTINGS_FILE):
		dir.remove(TEST_SETTINGS_FILE)
