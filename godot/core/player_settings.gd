class_name PlayerSettings
extends Resource
## Player-facing input, display, and audio settings persisted to user://settings.cfg.

const DEFAULT_SETTINGS_PATH: String = "user://settings.cfg"
const CONFIG_SECTION: String = "player_settings"

const MOUSE_SENSITIVITY_MIN: float = 0.0004
const MOUSE_SENSITIVITY_MAX: float = 0.01
const STICK_LOOK_SENSITIVITY_MIN: float = 0.5
const STICK_LOOK_SENSITIVITY_MAX: float = 6.0
const ADS_SENSITIVITY_MULTIPLIER_MIN: float = 0.2
const ADS_SENSITIVITY_MULTIPLIER_MAX: float = 1.5
const FOV_DEGREES_MIN: float = 75.0
const FOV_DEGREES_MAX: float = 105.0
const STICK_DEADZONE_MIN: float = 0.05
const STICK_DEADZONE_MAX: float = 0.30
const MASTER_VOLUME_MIN: float = 0.0
const MASTER_VOLUME_MAX: float = 1.0
const UI_SCALE_MIN: float = 0.5
const UI_SCALE_MAX: float = 2.0
const UI_SCALE_DEFAULT: float = 1.0
const UI_SCALE_STEP: float = 0.25
const SILENT_VOLUME_THRESHOLD: float = 0.001

@export_range(0.0004, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022
@export_range(0.5, 6.0, 0.05) var stick_look_sensitivity: float = 2.4
@export_range(0.2, 1.5, 0.05) var ads_sensitivity_multiplier: float = 0.6
@export_range(75.0, 105.0, 1.0) var fov_degrees: float = 90.0
@export_range(0.05, 0.30, 0.01) var stick_deadzone: float = 0.12
@export var invert_y: bool = false
@export var ads_toggle: bool = false
@export var aim_assist_enabled: bool = true
@export var sprint_toggle: bool = false
@export_range(0.0, 1.0, 0.01) var master_volume: float = 1.0
@export_range(0.5, 2.0, 0.25) var ui_scale: float = UI_SCALE_DEFAULT


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if mouse_sensitivity < MOUSE_SENSITIVITY_MIN or mouse_sensitivity > MOUSE_SENSITIVITY_MAX:
		errors.append("mouse_sensitivity must be within 0.0004..0.01")
	if (
		stick_look_sensitivity < STICK_LOOK_SENSITIVITY_MIN
		or stick_look_sensitivity > STICK_LOOK_SENSITIVITY_MAX
	):
		errors.append("stick_look_sensitivity must be within 0.5..6.0")
	if (
		ads_sensitivity_multiplier < ADS_SENSITIVITY_MULTIPLIER_MIN
		or ads_sensitivity_multiplier > ADS_SENSITIVITY_MULTIPLIER_MAX
	):
		errors.append("ads_sensitivity_multiplier must be within 0.2..1.5")
	if fov_degrees < FOV_DEGREES_MIN or fov_degrees > FOV_DEGREES_MAX:
		errors.append("fov_degrees must be within 75..105")
	if stick_deadzone < STICK_DEADZONE_MIN or stick_deadzone > STICK_DEADZONE_MAX:
		errors.append("stick_deadzone must be within 0.05..0.30")
	if master_volume < MASTER_VOLUME_MIN or master_volume > MASTER_VOLUME_MAX:
		errors.append("master_volume must be within 0.0..1.0")
	if ui_scale < UI_SCALE_MIN or ui_scale > UI_SCALE_MAX:
		errors.append("ui_scale must be within 0.5..2.0")
	return errors


func clamp_values() -> void:
	mouse_sensitivity = clampf(mouse_sensitivity, MOUSE_SENSITIVITY_MIN, MOUSE_SENSITIVITY_MAX)
	stick_look_sensitivity = clampf(
		stick_look_sensitivity, STICK_LOOK_SENSITIVITY_MIN, STICK_LOOK_SENSITIVITY_MAX
	)
	ads_sensitivity_multiplier = clampf(
		ads_sensitivity_multiplier,
		ADS_SENSITIVITY_MULTIPLIER_MIN,
		ADS_SENSITIVITY_MULTIPLIER_MAX,
	)
	fov_degrees = clampf(fov_degrees, FOV_DEGREES_MIN, FOV_DEGREES_MAX)
	stick_deadzone = clampf(stick_deadzone, STICK_DEADZONE_MIN, STICK_DEADZONE_MAX)
	master_volume = clampf(master_volume, MASTER_VOLUME_MIN, MASTER_VOLUME_MAX)
	ui_scale = clampf(ui_scale, UI_SCALE_MIN, UI_SCALE_MAX)


func reset_to_defaults() -> void:
	var defaults: PlayerSettings = PlayerSettings.new()
	mouse_sensitivity = defaults.mouse_sensitivity
	stick_look_sensitivity = defaults.stick_look_sensitivity
	ads_sensitivity_multiplier = defaults.ads_sensitivity_multiplier
	fov_degrees = defaults.fov_degrees
	stick_deadzone = defaults.stick_deadzone
	invert_y = defaults.invert_y
	ads_toggle = defaults.ads_toggle
	aim_assist_enabled = defaults.aim_assist_enabled
	sprint_toggle = defaults.sprint_toggle
	master_volume = defaults.master_volume
	ui_scale = defaults.ui_scale


func to_config_file() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(CONFIG_SECTION, "mouse_sensitivity", mouse_sensitivity)
	config.set_value(CONFIG_SECTION, "stick_look_sensitivity", stick_look_sensitivity)
	config.set_value(CONFIG_SECTION, "ads_sensitivity_multiplier", ads_sensitivity_multiplier)
	config.set_value(CONFIG_SECTION, "fov_degrees", fov_degrees)
	config.set_value(CONFIG_SECTION, "stick_deadzone", stick_deadzone)
	config.set_value(CONFIG_SECTION, "invert_y", invert_y)
	config.set_value(CONFIG_SECTION, "ads_toggle", ads_toggle)
	config.set_value(CONFIG_SECTION, "aim_assist_enabled", aim_assist_enabled)
	config.set_value(CONFIG_SECTION, "sprint_toggle", sprint_toggle)
	config.set_value(CONFIG_SECTION, "master_volume", master_volume)
	config.set_value(CONFIG_SECTION, "ui_scale", ui_scale)
	return config


static func from_config_file(config: ConfigFile) -> PlayerSettings:
	var settings: PlayerSettings = PlayerSettings.new()
	if config == null:
		return settings
	settings.mouse_sensitivity = float(
		config.get_value(CONFIG_SECTION, "mouse_sensitivity", settings.mouse_sensitivity)
	)
	settings.stick_look_sensitivity = float(
		config.get_value(CONFIG_SECTION, "stick_look_sensitivity", settings.stick_look_sensitivity)
	)
	settings.ads_sensitivity_multiplier = float(
		(
			config
			. get_value(
				CONFIG_SECTION,
				"ads_sensitivity_multiplier",
				settings.ads_sensitivity_multiplier,
			)
		)
	)
	settings.fov_degrees = float(
		config.get_value(CONFIG_SECTION, "fov_degrees", settings.fov_degrees)
	)
	settings.stick_deadzone = float(
		config.get_value(CONFIG_SECTION, "stick_deadzone", settings.stick_deadzone)
	)
	settings.invert_y = bool(config.get_value(CONFIG_SECTION, "invert_y", settings.invert_y))
	settings.ads_toggle = bool(config.get_value(CONFIG_SECTION, "ads_toggle", settings.ads_toggle))
	settings.aim_assist_enabled = bool(
		config.get_value(CONFIG_SECTION, "aim_assist_enabled", settings.aim_assist_enabled)
	)
	settings.sprint_toggle = bool(
		config.get_value(CONFIG_SECTION, "sprint_toggle", settings.sprint_toggle)
	)
	settings.master_volume = float(
		config.get_value(CONFIG_SECTION, "master_volume", settings.master_volume)
	)
	settings.ui_scale = float(config.get_value(CONFIG_SECTION, "ui_scale", settings.ui_scale))
	settings._migrate_ui_scale()
	settings.clamp_values()
	return settings


func save_to_path(path: String = DEFAULT_SETTINGS_PATH) -> Error:
	return to_config_file().save(path)


static func load_from_path(path: String = DEFAULT_SETTINGS_PATH) -> PlayerSettings:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return PlayerSettings.new()
	return PlayerSettings.from_config_file(config)


func _migrate_ui_scale() -> void:
	# Old builds shipped with UI_SCALE_DEFAULT = 1.5. New default is 1.0.
	# Any config file that still carries the old default gets reset.
	const LEGACY_DEFAULT: float = 1.5
	const MIGRATION_EPSILON: float = 0.001
	if absf(ui_scale - LEGACY_DEFAULT) < MIGRATION_EPSILON:
		ui_scale = UI_SCALE_DEFAULT


func apply_audio() -> void:
	var bus_index: int = AudioServer.get_bus_index("Master")
	if bus_index < 0:
		return

	if master_volume <= SILENT_VOLUME_THRESHOLD:
		AudioServer.set_bus_mute(bus_index, true)
		AudioServer.set_bus_volume_db(bus_index, -80.0)
		return

	AudioServer.set_bus_mute(bus_index, false)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(master_volume))
