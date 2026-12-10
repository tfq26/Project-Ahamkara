class_name ClipOptionInput
extends RefCounted
## Debug-only InputMap registration for the controller Option button.

const ACTION: StringName = &"dev_clip_option"
const OPTION_BUTTON: JoyButton = JOY_BUTTON_BACK


static func register(debug_build: bool = OS.is_debug_build()) -> bool:
	if not debug_build:
		unregister()
		return false
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION)
	_ensure_option_event()
	return true


static func unregister() -> void:
	if InputMap.has_action(ACTION):
		InputMap.erase_action(ACTION)


static func is_registered() -> bool:
	return InputMap.has_action(ACTION)


static func _ensure_option_event() -> void:
	for existing: InputEvent in InputMap.action_get_events(ACTION):
		if existing is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = existing as InputEventJoypadButton
			if joy_event.button_index == OPTION_BUTTON:
				return
	var option_event: InputEventJoypadButton = InputEventJoypadButton.new()
	option_event.button_index = OPTION_BUTTON
	InputMap.action_add_event(ACTION, option_event)
