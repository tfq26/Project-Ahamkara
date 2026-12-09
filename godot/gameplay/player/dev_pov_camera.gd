class_name DevPovCamera
extends Node3D
## Debug-only third-person over-shoulder camera and player-rig visibility.
## F5 / DPad-up is registered at runtime only in debug builds, so release
## exports neither show the placeholder body nor carry a live dev toggle.

signal third_person_changed(enabled: bool)

const TOGGLE_ACTION: StringName = &"dev_toggle_pov"
const TOGGLE_KEY: int = KEY_F5
const TOGGLE_JOYPAD_BUTTON: JoyButton = JOY_BUTTON_DPAD_UP
const SHOULDER_OFFSET: Vector3 = Vector3(0.55, 0.25, 0.0)
const BOOM_LENGTH_METERS: float = 3.0
const COLLISION_MARGIN_METERS: float = 0.18
const DEFAULT_FOLLOW_SPEED: float = 18.0

@export var boom_collision_mask: int = 0xFFFFFFFF
@export var follow_speed: float = DEFAULT_FOLLOW_SPEED

var _player: CharacterBody3D = null
var _pivot: Node3D = null
var _camera: Camera3D = null
var _rig: PlayerRig = null
var _is_third_person: bool = false
var _input_registered: bool = false
var _base_camera_position: Vector3 = Vector3.ZERO
var _smoothed_position: Vector3 = Vector3.ZERO
var _has_smoothed_position: bool = false


func _ready() -> void:
	_input_registered = register_toggle_input(OS.is_debug_build())


func _unhandled_input(event: InputEvent) -> void:
	if not _input_registered or not InputMap.has_action(TOGGLE_ACTION):
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event.is_action_pressed(TOGGLE_ACTION):
		toggle()
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func setup(
	player: CharacterBody3D,
	pivot: Node3D,
	camera: Camera3D,
	rig: PlayerRig,
) -> void:
	_player = player
	_pivot = pivot
	_camera = camera
	_rig = rig
	if _camera != null:
		_base_camera_position = _camera.position
	if _rig != null:
		_rig.set_dev_visible(_is_third_person)


func is_third_person() -> bool:
	return _is_third_person


func toggle() -> void:
	set_third_person(not _is_third_person)


func set_third_person(enabled: bool) -> void:
	if _is_third_person == enabled:
		return
	_is_third_person = enabled
	if _rig != null:
		_rig.set_dev_visible(enabled)
	if _camera == null:
		third_person_changed.emit(enabled)
		return
	if enabled:
		_smoothed_position = _desired_camera_position()
		_has_smoothed_position = true
		_apply_camera_position(_smoothed_position)
	else:
		_has_smoothed_position = false
		_camera.position = _base_camera_position
	third_person_changed.emit(enabled)


func update_camera(delta: float) -> void:
	if not _is_third_person or _camera == null or _pivot == null or _player == null:
		return
	var desired: Vector3 = _desired_camera_position()
	if not _has_smoothed_position:
		_smoothed_position = desired
		_has_smoothed_position = true
	else:
		var weight: float = 1.0 - exp(-follow_speed * maxf(delta, 0.0))
		_smoothed_position = _smoothed_position.lerp(desired, clampf(weight, 0.0, 1.0))
	var safe_position: Vector3 = _resolve_boom_collision(_smoothed_position)
	_smoothed_position = safe_position
	_apply_camera_position(safe_position)


func step(
	delta: float,
	velocity: Vector3,
	is_grounded: bool,
	is_sprinting: bool,
	walk_speed: float,
) -> void:
	if _rig != null:
		_rig.update_locomotion(velocity, is_grounded, is_sprinting, walk_speed)
	update_camera(delta)


func get_boom_position() -> Vector3:
	return _smoothed_position


func get_desired_camera_position() -> Vector3:
	return _desired_camera_position()


static func is_available(debug_build: bool = OS.is_debug_build()) -> bool:
	return debug_build


static func register_toggle_input(debug_build: bool = OS.is_debug_build()) -> bool:
	if not debug_build:
		unregister_toggle_input()
		return false
	if not InputMap.has_action(TOGGLE_ACTION):
		InputMap.add_action(TOGGLE_ACTION)
	_ensure_toggle_events()
	return true


static func unregister_toggle_input() -> void:
	if InputMap.has_action(TOGGLE_ACTION):
		InputMap.erase_action(TOGGLE_ACTION)


static func _ensure_toggle_events() -> void:
	var has_key: bool = false
	var has_dpad: bool = false
	for existing: InputEvent in InputMap.action_get_events(TOGGLE_ACTION):
		if existing is InputEventKey:
			var key_event: InputEventKey = existing as InputEventKey
			if key_event.keycode == TOGGLE_KEY or key_event.physical_keycode == TOGGLE_KEY:
				has_key = true
		elif existing is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = existing as InputEventJoypadButton
			if joy_event.button_index == TOGGLE_JOYPAD_BUTTON:
				has_dpad = true
	if not has_key:
		var new_key: InputEventKey = InputEventKey.new()
		new_key.keycode = TOGGLE_KEY
		new_key.physical_keycode = TOGGLE_KEY
		InputMap.action_add_event(TOGGLE_ACTION, new_key)
	if not has_dpad:
		var new_dpad: InputEventJoypadButton = InputEventJoypadButton.new()
		new_dpad.button_index = TOGGLE_JOYPAD_BUTTON
		InputMap.action_add_event(TOGGLE_ACTION, new_dpad)


func _desired_camera_position() -> Vector3:
	if _pivot == null:
		return _base_camera_position
	var yaw_basis: Basis = Basis.IDENTITY
	if _player != null:
		yaw_basis = Basis(Vector3.UP, _player.global_rotation.y)
	var offset: Vector3 = SHOULDER_OFFSET + Vector3(0.0, 0.0, BOOM_LENGTH_METERS)
	return _pivot.global_position + yaw_basis * offset


func _resolve_boom_collision(desired: Vector3) -> Vector3:
	if _player == null or not _player.is_inside_tree():
		return desired
	var world: World3D = _player.get_world_3d()
	if world == null:
		return desired
	var origin: Vector3 = _pivot.global_position if _pivot != null else _player.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, desired, boom_collision_mask
	)
	query.exclude = [_player.get_rid()]
	query.hit_from_inside = true
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return desired
	var hit_position: Vector3 = hit.get("position", desired) as Vector3
	var hit_normal: Vector3 = hit.get("normal", Vector3.ZERO) as Vector3
	if hit_normal.is_zero_approx():
		hit_normal = (origin - desired).normalized()
	var safe_position: Vector3 = hit_position + hit_normal * COLLISION_MARGIN_METERS
	if origin.distance_to(safe_position) > origin.distance_to(desired):
		return desired
	return safe_position


func _apply_camera_position(world_position: Vector3) -> void:
	if _camera != null:
		_camera.global_position = world_position
