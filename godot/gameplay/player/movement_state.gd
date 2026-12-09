class_name MovementState
extends RefCounted
## Pure simulation state machine for sprint, crouch, and Destiny-style sliding.

const WALK_MULTIPLIER: float = 1.0
const SPRINT_MULTIPLIER: float = 1.45
const CROUCH_MULTIPLIER: float = 0.55
const SLIDE_INITIAL_MULTIPLIER: float = 1.9
const SLIDE_END_MULTIPLIER: float = 0.75
const SLIDE_DURATION_SECONDS: float = 0.55
const SLIDE_COOLDOWN_SECONDS: float = 0.25
const STANDING_EYE_HEIGHT: float = 1.6
const CROUCH_EYE_HEIGHT: float = 0.95
const EYE_BLEND_SPEED: float = 14.0

var is_sprinting: bool = false
var is_crouching: bool = false
var is_sliding: bool = false
var slide_remaining: float = 0.0
var slide_cooldown: float = 0.0
var current_eye_height: float = STANDING_EYE_HEIGHT
var slide_direction: Vector3 = Vector3.ZERO

var _toggled_sprint: bool = false


func cancel_sprint() -> void:
	is_sprinting = false
	_toggled_sprint = false


func reset() -> void:
	is_sprinting = false
	is_crouching = false
	is_sliding = false
	slide_remaining = 0.0
	slide_cooldown = 0.0
	current_eye_height = STANDING_EYE_HEIGHT
	slide_direction = Vector3.ZERO
	_toggled_sprint = false


func step(
	delta: float,
	sprint_held: bool,
	sprint_toggle_pressed: bool,
	crouch_held: bool,
	crouch_just_pressed: bool,
	move_dir: Vector3,
	is_moving_forward: bool,
	is_grounded: bool,
	sprint_toggle_mode: bool = false
) -> void:
	slide_cooldown = maxf(0.0, slide_cooldown - delta)
	var was_sprinting: bool = is_sprinting

	if is_sliding:
		slide_remaining -= delta
		if slide_remaining <= 0.0 or not is_grounded:
			is_sliding = false
			slide_cooldown = SLIDE_COOLDOWN_SECONDS
			is_crouching = crouch_held and is_grounded
	else:
		_update_sprint(
			sprint_held, sprint_toggle_pressed, crouch_held, is_moving_forward, sprint_toggle_mode
		)
		if _can_start_slide(crouch_just_pressed, was_sprinting, is_grounded, move_dir):
			_start_slide(move_dir)
		else:
			is_crouching = crouch_held and is_grounded

	var target_height: float = get_target_eye_height()
	current_eye_height = lerpf(
		current_eye_height, target_height, clampf(EYE_BLEND_SPEED * delta, 0.0, 1.0)
	)


func get_speed_multiplier() -> float:
	if is_sliding:
		var slide_ratio: float = clampf(slide_remaining / SLIDE_DURATION_SECONDS, 0.0, 1.0)
		return lerpf(SLIDE_END_MULTIPLIER, SLIDE_INITIAL_MULTIPLIER, slide_ratio)
	if is_crouching:
		return CROUCH_MULTIPLIER
	if is_sprinting:
		return SPRINT_MULTIPLIER
	return WALK_MULTIPLIER


func apply_horizontal_velocity(
	current_velocity: Vector3, direction: Vector3, walk_speed: float
) -> Vector3:
	var result: Vector3 = current_velocity
	var speed_multiplier: float = get_speed_multiplier()
	if is_sliding:
		var slide_velocity: Vector3 = slide_direction * walk_speed * speed_multiplier
		result.x = slide_velocity.x
		result.z = slide_velocity.z
	elif direction != Vector3.ZERO:
		result.x = direction.x * walk_speed * speed_multiplier
		result.z = direction.z * walk_speed * speed_multiplier
	else:
		result.x = move_toward(result.x, 0.0, walk_speed)
		result.z = move_toward(result.z, 0.0, walk_speed)
	return result


func get_target_eye_height() -> float:
	if is_sliding or is_crouching:
		return CROUCH_EYE_HEIGHT
	return STANDING_EYE_HEIGHT


func _update_sprint(
	sprint_held: bool,
	sprint_toggle_pressed: bool,
	crouch_held: bool,
	is_moving_forward: bool,
	sprint_toggle_mode: bool
) -> void:
	if sprint_toggle_pressed:
		_toggled_sprint = not _toggled_sprint
	if not is_moving_forward or crouch_held:
		_toggled_sprint = false
	var hold_active: bool = sprint_held and not sprint_toggle_mode
	is_sprinting = is_moving_forward and not crouch_held and (hold_active or _toggled_sprint)


func _can_start_slide(
	crouch_just_pressed: bool, was_sprinting: bool, is_grounded: bool, move_dir: Vector3
) -> bool:
	return (
		crouch_just_pressed
		and was_sprinting
		and is_grounded
		and slide_cooldown <= 0.0
		and move_dir.length_squared() > 0.01
	)


func _start_slide(move_dir: Vector3) -> void:
	is_sliding = true
	is_sprinting = false
	_toggled_sprint = false
	is_crouching = true
	slide_remaining = SLIDE_DURATION_SECONDS
	slide_direction = move_dir.normalized()
