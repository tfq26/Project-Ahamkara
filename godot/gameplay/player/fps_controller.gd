class_name FpsController
extends CharacterBody3D
## First-person movement and look controller for the Combat Gym vertical slice.

signal ammo_changed(current: int, max_ammo: int, is_reloading: bool)
signal shot_fired(hit: bool)

const FIRE_RANGE_METERS: float = 120.0
const PITCH_LIMIT_DEGREES: float = 85.0

@export var walk_speed: float = 7.0
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0022
@export var stick_look_sensitivity: float = 2.4
@export var weapon_data: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")

var weapon_state: WeaponState
var _last_ammo: int = -1
var _last_is_reloading: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D


func _ready() -> void:
	if weapon_state == null:
		weapon_state = WeaponState.new(weapon_data)
	_sync_ammo(true)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_apply_look(-motion.relative.x * mouse_sensitivity, -motion.relative.y * mouse_sensitivity)
	elif event.is_action_pressed("ui_cancel"):
		var next_mode: Input.MouseMode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)
		Input.set_mouse_mode(next_mode)


func _physics_process(delta: float) -> void:
	_update_stick_look(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_backward"
	)
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction != Vector3.ZERO:
		velocity.x = direction.x * walk_speed
		velocity.z = direction.z * walk_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)

	move_and_slide()
	_update_weapon(delta)


func equip_weapon(data: WeaponData) -> void:
	weapon_data = data
	weapon_state = WeaponState.new(data)
	_sync_ammo(true)


func fire_weapon() -> bool:
	if weapon_state == null or not weapon_state.try_fire():
		return false

	var hit: bool = _raycast_from_camera()
	shot_fired.emit(hit)
	_sync_ammo()
	return true


func reload_weapon() -> bool:
	if weapon_state == null:
		return false

	var started: bool = weapon_state.start_reload()
	if started:
		_sync_ammo()
	return started


func advance_weapon(delta: float) -> void:
	if weapon_state == null:
		return

	weapon_state.tick(delta)
	_sync_ammo()


func _update_stick_look(delta: float) -> void:
	var raw_look: Vector2 = Vector2(
		Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"),
		Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up")
	)
	var look: Vector2 = LookMath.apply_stick_curve(raw_look)
	if look == Vector2.ZERO:
		return

	_apply_look(-look.x * stick_look_sensitivity * delta, -look.y * stick_look_sensitivity * delta)


func _apply_look(yaw_delta: float, pitch_delta: float) -> void:
	rotate_y(yaw_delta)
	camera_pivot.rotate_x(pitch_delta)
	camera_pivot.rotation.x = clampf(
		camera_pivot.rotation.x, deg_to_rad(-PITCH_LIMIT_DEGREES), deg_to_rad(PITCH_LIMIT_DEGREES)
	)


func _update_weapon(delta: float) -> void:
	advance_weapon(delta)
	if Input.is_action_just_pressed("reload"):
		reload_weapon()
	if Input.is_action_pressed("fire"):
		fire_weapon()


func _raycast_from_camera() -> bool:
	if camera == null or not camera.is_inside_tree() or not Engine.is_in_physics_frame():
		return false

	var world: World3D = camera.get_world_3d()
	if world == null:
		return false

	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + forward * FIRE_RANGE_METERS
	)
	query.exclude = [get_rid()]
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var hit: Dictionary = space_state.intersect_ray(query)
	return not hit.is_empty()


func _sync_ammo(force: bool = false) -> void:
	if weapon_state == null:
		return

	var current_ammo: int = weapon_state.ammo_in_mag
	var max_ammo: int = weapon_state.data.mag_size
	var reloading: bool = weapon_state.is_reloading
	if force or current_ammo != _last_ammo or reloading != _last_is_reloading:
		_last_ammo = current_ammo
		_last_is_reloading = reloading
		ammo_changed.emit(current_ammo, max_ammo, reloading)
