class_name DebugSceneSwitcher
extends Node
## Debug-only F8 scene swap between Caligo, the combat gym, and the Combat Yard.
## Registered at runtime only in debug builds, so release exports are unaffected.

const TOGGLE_ACTION: StringName = &"dev_swap_scene"
const TOGGLE_KEY: int = KEY_F8
const CALIGO_SCENE: String = "res://scenes/maps/caligo_surface.tscn"
const GYM_SCENE: String = "res://scenes/qa/combat_gym.tscn"
const YARD_SCENE: String = "res://scenes/qa/combat_yard.tscn"
const SCENE_CYCLE: Array[String] = [CALIGO_SCENE, GYM_SCENE, YARD_SCENE]

var _input_registered: bool = false


func _ready() -> void:
	_input_registered = register_swap_input(OS.is_debug_build())


func _unhandled_input(event: InputEvent) -> void:
	if not _input_registered or not InputMap.has_action(TOGGLE_ACTION):
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event.is_action_pressed(TOGGLE_ACTION):
		_perform_swap()
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _perform_swap() -> void:
	var current_path: String = get_tree().current_scene.scene_file_path
	var target: String = next_scene_path(current_path)
	if ResourceLoader.exists(target):
		get_tree().change_scene_to_file(target)


static func next_scene_path(current_path: String) -> String:
	var current_index: int = SCENE_CYCLE.find(current_path)
	var next_index: int = (current_index + 1) % SCENE_CYCLE.size()
	return SCENE_CYCLE[next_index]


static func register_swap_input(debug_build: bool = OS.is_debug_build()) -> bool:
	if not debug_build:
		return false
	if not InputMap.has_action(TOGGLE_ACTION):
		InputMap.add_action(TOGGLE_ACTION)
	var key_event: InputEventKey = InputEventKey.new()
	key_event.keycode = TOGGLE_KEY
	key_event.physical_keycode = TOGGLE_KEY
	InputMap.action_add_event(TOGGLE_ACTION, key_event)
	return true
