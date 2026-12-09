class_name SettingsStoreNode
extends Node
## Autoload that owns the active PlayerSettings and persists updates.

signal settings_changed(settings: PlayerSettings)

var _current: PlayerSettings = PlayerSettings.new()


func _ready() -> void:
	_ensure_controller_ui_bindings()
	_current = PlayerSettings.load_from_path()
	_current.apply_audio()


func _ensure_controller_ui_bindings() -> void:
	_ensure_joypad_button_binding(&"ui_accept", JOY_BUTTON_A)
	_ensure_joypad_button_binding(&"ui_cancel", JOY_BUTTON_B)


func _ensure_joypad_button_binding(action: StringName, button_index: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing: InputEvent in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = existing as InputEventJoypadButton
			if joy_event.button_index == button_index:
				return
	var event := InputEventJoypadButton.new()
	event.button_index = button_index
	InputMap.action_add_event(action, event)


func get_settings() -> PlayerSettings:
	return _current


func update_settings(new_settings: PlayerSettings, persist: bool = true) -> void:
	if new_settings == null:
		return
	new_settings.clamp_values()
	_current = new_settings
	_current.apply_audio()
	if persist:
		_current.save_to_path()
	settings_changed.emit(_current)


func reset_defaults(persist: bool = true) -> void:
	_current = PlayerSettings.new()
	_current.apply_audio()
	if persist:
		_current.save_to_path()
	settings_changed.emit(_current)
