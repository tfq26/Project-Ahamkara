class_name PauseMenu
extends Control
## Controller-navigable pause overlay with controls reference and saved settings.

signal pause_toggled(is_paused: bool)
signal resumed

const PANEL_MAIN: StringName = &"main"
const PANEL_CONTROLS: StringName = &"controls"
const PANEL_SETTINGS: StringName = &"settings"
const BACKDROP_COLOR: Color = Color(0.05, 0.07, 0.1, 0.78)
const CARD_COLOR: Color = Color(0.09, 0.11, 0.15, 0.96)
const CARD_MIN_SIZE: Vector2 = Vector2(680.0, 600.0)

var _is_open: bool = false
var _active_panel: StringName = PANEL_MAIN
var _main_panel: VBoxContainer
var _controls_panel: VBoxContainer
var _settings_panel: VBoxContainer
var _resume_button: Button
var _quit_button: Button
var _copy_build_button: Button
var _controls_back_button: Button
var _settings_back_button: Button
var _mouse_sensitivity_slider: HSlider
var _stick_sensitivity_slider: HSlider
var _ads_multiplier_slider: HSlider
var _fov_slider: HSlider
var _deadzone_slider: HSlider
var _master_volume_slider: HSlider
var _ui_scale_slider: HSlider
var _invert_y_check: CheckButton
var _ads_toggle_check: CheckButton
var _aim_assist_check: CheckButton
var _sprint_toggle_check: CheckButton
var _is_refreshing_settings: bool = false
var _fallback_settings: PlayerSettings = PlayerSettings.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_bind_settings_store()
	_is_open = false
	visible = false
	show_panel(PANEL_MAIN)


func open_pause() -> void:
	if _is_open:
		return
	_is_open = true
	visible = true
	get_tree().paused = true
	show_panel(PANEL_MAIN)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	pause_toggled.emit(true)


func close_pause() -> void:
	if not _is_open:
		return
	_is_open = false
	get_tree().paused = false
	visible = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	resumed.emit()
	pause_toggled.emit(false)


func toggle_pause() -> void:
	if _is_open:
		close_pause()
	else:
		open_pause()


func is_menu_open() -> bool:
	return _is_open


func show_panel(panel_name: StringName) -> void:
	if panel_name != PANEL_MAIN and panel_name != PANEL_CONTROLS and panel_name != PANEL_SETTINGS:
		return

	_active_panel = panel_name
	_main_panel.visible = panel_name == PANEL_MAIN
	_controls_panel.visible = panel_name == PANEL_CONTROLS
	_settings_panel.visible = panel_name == PANEL_SETTINGS
	if panel_name == PANEL_SETTINGS:
		_refresh_settings_ui()
	_focus_active_panel()


func get_active_panel() -> StringName:
	return _active_panel


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if not _is_open:
		return

	if event.is_action_pressed("ui_cancel"):
		if _active_panel == PANEL_MAIN:
			close_pause()
		else:
			show_panel(PANEL_MAIN)
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = BACKDROP_COLOR
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size = CARD_MIN_SIZE
	card.add_theme_stylebox_override("panel", _make_card_style())
	center.add_child(card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	_build_main_panel(content)
	_build_controls_panel(content)
	_build_settings_panel(content)


func _make_card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = CARD_COLOR
	style.set_corner_radius_all(12)
	return style


func _build_main_panel(parent: Control) -> void:
	_main_panel = _make_panel(parent, "MainPanel", "PAUSED")
	_resume_button = _make_button("Resume", _on_resume_pressed)
	_main_panel.add_child(_resume_button)
	_main_panel.add_child(_make_button("Controls", _on_controls_pressed))
	_main_panel.add_child(_make_button("Settings", _on_settings_pressed))
	_quit_button = _make_button("Quit", _on_quit_pressed)
	_quit_button.visible = not OS.has_feature("web")
	_main_panel.add_child(_quit_button)
	_copy_build_button = _make_button("Copy build details", _on_copy_build_pressed)
	_main_panel.add_child(_copy_build_button)

	var build_label: Label = Label.new()
	build_label.text = BuildInfo.get_label()
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_label.add_theme_font_size_override("font_size", 12)
	_main_panel.add_child(build_label)


func _build_controls_panel(parent: Control) -> void:
	_controls_panel = _make_panel(parent, "ControlsPanel", "Controls")

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	_controls_panel.add_child(grid)

	_add_table_cell(grid, "Action", true)
	_add_table_cell(grid, "Mouse & Keyboard", true)
	_add_table_cell(grid, "Controller", true)
	_add_control_row(grid, "Move", "W A S D", "Left Stick")
	_add_control_row(grid, "Jump", "Space", "A / Cross")
	_add_control_row(grid, "Look", "Mouse", "Right Stick")
	_add_control_row(grid, "Fire", "Left Mouse", "RT / R2")
	_add_control_row(grid, "Aim / ADS", "Right Mouse", "LT / L2")
	_add_control_row(grid, "Reload", "R", "X / Square")
	_add_control_row(grid, "Element Toggle", "V", "Hold R (Square)")
	_add_control_row(grid, "Switch Weapon", "1 / 2 / Q / Scroll", "Y / Triangle")
	_add_control_row(grid, "Sprint", "Shift", "L3")
	_add_control_row(grid, "Crouch / Slide", "C / Ctrl", "Circle (B)")
	_add_control_row(grid, "Frag Grenade", "G", "LB (L1)")
	_add_control_row(grid, "Deploy Barrier", "F", "RB (R1)")
	_add_control_row(grid, "Pause", "Esc", "Start / Menu")

	_controls_back_button = _make_button("Back", _on_back_to_main_pressed)
	_controls_panel.add_child(_controls_back_button)


func _build_settings_panel(parent: Control) -> void:
	_settings_panel = _make_panel(parent, "SettingsPanel", "Settings")

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	_settings_panel.add_child(grid)

	_mouse_sensitivity_slider = _add_slider_row(
		grid,
		"Mouse Sensitivity",
		&"mouse_sensitivity",
		PlayerSettings.MOUSE_SENSITIVITY_MIN,
		PlayerSettings.MOUSE_SENSITIVITY_MAX,
		0.0001,
	)
	_stick_sensitivity_slider = _add_slider_row(
		grid,
		"Controller Look Sensitivity",
		&"stick_look_sensitivity",
		PlayerSettings.STICK_LOOK_SENSITIVITY_MIN,
		PlayerSettings.STICK_LOOK_SENSITIVITY_MAX,
		0.05,
	)
	_ads_multiplier_slider = _add_slider_row(
		grid,
		"ADS Sensitivity Multiplier",
		&"ads_sensitivity_multiplier",
		PlayerSettings.ADS_SENSITIVITY_MULTIPLIER_MIN,
		PlayerSettings.ADS_SENSITIVITY_MULTIPLIER_MAX,
		0.05,
	)
	_fov_slider = _add_slider_row(
		grid,
		"Field of View",
		&"fov_degrees",
		PlayerSettings.FOV_DEGREES_MIN,
		PlayerSettings.FOV_DEGREES_MAX,
		1.0,
	)
	_deadzone_slider = _add_slider_row(
		grid,
		"Controller Deadzone",
		&"stick_deadzone",
		PlayerSettings.STICK_DEADZONE_MIN,
		PlayerSettings.STICK_DEADZONE_MAX,
		0.01,
	)
	_invert_y_check = _add_toggle_row(grid, "Invert Look Y", _on_invert_y_toggled)
	_ads_toggle_check = _add_toggle_row(grid, "Toggle ADS", _on_ads_toggle_toggled)
	_aim_assist_check = _add_toggle_row(grid, "Aim Assist", _on_aim_assist_toggled)
	_sprint_toggle_check = _add_toggle_row(grid, "Sprint Toggle", _on_sprint_toggle_toggled)
	_sprint_toggle_check.name = "SprintToggleCheck"
	_master_volume_slider = _add_slider_row(
		grid,
		"Master Volume",
		&"master_volume",
		PlayerSettings.MASTER_VOLUME_MIN,
		PlayerSettings.MASTER_VOLUME_MAX,
		0.01,
	)
	_ui_scale_slider = _add_slider_row(
		grid,
		"UI Scale",
		&"ui_scale",
		PlayerSettings.UI_SCALE_MIN,
		PlayerSettings.UI_SCALE_MAX,
		PlayerSettings.UI_SCALE_STEP,
	)

	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 12)
	_settings_panel.add_child(button_row)
	button_row.add_child(_make_button("Reset to Defaults", _on_reset_defaults_pressed))
	_settings_back_button = _make_button("Back", _on_back_to_main_pressed)
	button_row.add_child(_settings_back_button)


func _make_panel(parent: Control, panel_name: String, title: String) -> VBoxContainer:
	var panel: VBoxContainer = VBoxContainer.new()
	panel.name = panel_name
	panel.add_theme_constant_override("separation", 12)

	var title_label: Label = Label.new()
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 30)
	panel.add_child(title_label)

	parent.add_child(panel)
	return panel


func _make_button(text: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(0.0, 40.0)
	button.pressed.connect(callback)
	return button


func _add_table_cell(parent: GridContainer, text: String, header: bool) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18 if header else 16)
	if header:
		label.add_theme_color_override("font_color", Color(0.78, 0.85, 1.0))
	parent.add_child(label)


func _add_control_row(
	parent: GridContainer, action: String, keyboard: String, controller: String
) -> void:
	_add_table_cell(parent, action, false)
	_add_table_cell(parent, keyboard, false)
	_add_table_cell(parent, controller, false)


func _add_slider_row(
	parent: GridContainer,
	label_text: String,
	setting_name: StringName,
	min_value: float,
	max_value: float,
	step: float,
) -> HSlider:
	var label: Label = Label.new()
	label.text = label_text
	parent.add_child(label)

	var slider: HSlider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.focus_mode = Control.FOCUS_ALL
	slider.custom_minimum_size = Vector2(280.0, 24.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.set_meta(&"setting_name", setting_name)
	slider.value_changed.connect(_on_setting_slider_changed.bind(slider))
	parent.add_child(slider)
	return slider


func _add_toggle_row(parent: GridContainer, label_text: String, callback: Callable) -> CheckButton:
	var label: Label = Label.new()
	label.text = label_text
	parent.add_child(label)

	var toggle: CheckButton = CheckButton.new()
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.toggled.connect(callback)
	parent.add_child(toggle)
	return toggle


func _focus_active_panel() -> void:
	if not _is_open:
		return

	var target: Control = null
	if _active_panel == PANEL_MAIN:
		target = _resume_button
	elif _active_panel == PANEL_CONTROLS:
		target = _controls_back_button
	elif _active_panel == PANEL_SETTINGS:
		target = _mouse_sensitivity_slider

	if target != null:
		target.grab_focus()


func _get_settings_store() -> SettingsStoreNode:
	return get_node_or_null("/root/SettingsStore") as SettingsStoreNode


func _current_settings() -> PlayerSettings:
	var store: SettingsStoreNode = _get_settings_store()
	if store != null:
		return store.get_settings()
	return _fallback_settings


func _commit_settings(settings: PlayerSettings) -> void:
	var store: SettingsStoreNode = _get_settings_store()
	if store != null:
		store.update_settings(settings)
	else:
		settings.apply_audio()


func _apply_setting(setting_name: StringName, value: Variant) -> void:
	var settings: PlayerSettings = _current_settings()
	match setting_name:
		&"mouse_sensitivity":
			settings.mouse_sensitivity = float(value)
		&"stick_look_sensitivity":
			settings.stick_look_sensitivity = float(value)
		&"ads_sensitivity_multiplier":
			settings.ads_sensitivity_multiplier = float(value)
		&"fov_degrees":
			settings.fov_degrees = float(value)
		&"stick_deadzone":
			settings.stick_deadzone = float(value)
		&"master_volume":
			settings.master_volume = float(value)
		&"ui_scale":
			settings.ui_scale = float(value)
		_:
			return
	_commit_settings(settings)


func _refresh_settings_ui() -> void:
	var settings: PlayerSettings = _current_settings()
	_is_refreshing_settings = true
	_mouse_sensitivity_slider.value = settings.mouse_sensitivity
	_stick_sensitivity_slider.value = settings.stick_look_sensitivity
	_ads_multiplier_slider.value = settings.ads_sensitivity_multiplier
	_fov_slider.value = settings.fov_degrees
	_deadzone_slider.value = settings.stick_deadzone
	_invert_y_check.button_pressed = settings.invert_y
	_ads_toggle_check.button_pressed = settings.ads_toggle
	_aim_assist_check.button_pressed = settings.aim_assist_enabled
	_sprint_toggle_check.button_pressed = settings.sprint_toggle
	_master_volume_slider.value = settings.master_volume
	_ui_scale_slider.value = settings.ui_scale
	_is_refreshing_settings = false


func _bind_settings_store() -> void:
	var store: SettingsStoreNode = _get_settings_store()
	if store != null and not store.settings_changed.is_connected(_on_settings_changed):
		store.settings_changed.connect(_on_settings_changed)


func _on_settings_changed(_settings: PlayerSettings) -> void:
	if _settings_panel != null and _settings_panel.visible:
		_refresh_settings_ui()


func _on_setting_slider_changed(value: float, slider: HSlider) -> void:
	if _is_refreshing_settings:
		return
	var setting_name: StringName = slider.get_meta(&"setting_name", &"") as StringName
	_apply_setting(setting_name, value)


func _on_invert_y_toggled(pressed: bool) -> void:
	if _is_refreshing_settings:
		return
	var settings: PlayerSettings = _current_settings()
	settings.invert_y = pressed
	_commit_settings(settings)


func _on_ads_toggle_toggled(pressed: bool) -> void:
	if _is_refreshing_settings:
		return
	var settings: PlayerSettings = _current_settings()
	settings.ads_toggle = pressed
	_commit_settings(settings)


func _on_aim_assist_toggled(pressed: bool) -> void:
	if _is_refreshing_settings:
		return
	var settings: PlayerSettings = _current_settings()
	settings.aim_assist_enabled = pressed
	_commit_settings(settings)


func _on_sprint_toggle_toggled(pressed: bool) -> void:
	if _is_refreshing_settings:
		return
	var settings: PlayerSettings = _current_settings()
	settings.sprint_toggle = pressed
	_commit_settings(settings)


func _on_resume_pressed() -> void:
	close_pause()


func _on_controls_pressed() -> void:
	show_panel(PANEL_CONTROLS)


func _on_settings_pressed() -> void:
	show_panel(PANEL_SETTINGS)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_copy_build_pressed() -> void:
	DisplayServer.clipboard_set(BuildInfo.get_details_text())
	_copy_build_button.text = "Copied"


func _on_back_to_main_pressed() -> void:
	show_panel(PANEL_MAIN)


func _on_reset_defaults_pressed() -> void:
	var store: SettingsStoreNode = _get_settings_store()
	if store != null:
		store.reset_defaults()
	else:
		_fallback_settings = PlayerSettings.new()
		_fallback_settings.apply_audio()
	_refresh_settings_ui()
