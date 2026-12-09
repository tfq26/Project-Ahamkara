class_name InputLockout
extends RefCounted
## Pure input suppression state machine for pause/resume, fire release guards,
## and one-shot element-toggle consumption. No scene tree dependencies.

var suppress_fire_until_release: bool = false
var suppress_jump_until_release: bool = false
var element_toggle_consumed: bool = false


func resume_from_pause() -> void:
	suppress_fire_until_release = true
	suppress_jump_until_release = true


func tick_fire(fire_pressed: bool) -> bool:
	if suppress_fire_until_release and not fire_pressed:
		suppress_fire_until_release = false
	return suppress_fire_until_release


func tick_jump(jump_pressed: bool) -> bool:
	if suppress_jump_until_release and not jump_pressed:
		suppress_jump_until_release = false
	return suppress_jump_until_release


func suppress_fire() -> void:
	suppress_fire_until_release = true


func consume_element_toggle() -> bool:
	if element_toggle_consumed:
		return false
	element_toggle_consumed = true
	return true


func reset_element_toggle() -> void:
	element_toggle_consumed = false


func is_element_toggle_consumed() -> bool:
	return element_toggle_consumed
