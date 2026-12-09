class_name FpsController
extends CharacterBody3D
## First-person movement and look controller for the Combat Gym vertical slice.

signal ammo_changed(current: int, max_ammo: int, is_reloading: bool)
signal shot_fired(hit: bool)

const FIRE_RANGE_METERS: float = 120.0
const PITCH_LIMIT_DEGREES: float = 85.0
const DEFAULT_CAMERA_KICK_RECOVERY_SPEED: float = 14.0
const MAX_CAMERA_KICK_DEGREES: float = 8.0

@export var walk_speed: float = 7.0
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0022
@export var stick_look_sensitivity: float = 2.4
@export var stick_deadzone: float = 0.12
@export var invert_y: bool = false
@export var ads_sensitivity_multiplier: float = 0.6
@export var ads_toggle: bool = false
@export var weapon_data: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")

var weapon_state: WeaponState
var _last_ammo: int = -1
var _last_is_reloading: bool = false
var _camera_kick_rad: float = 0.0
var _look_delta_accum: Vector2 = Vector2.ZERO
var _suppress_fire_until_release: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var weapon_viewmodel: WeaponViewmodel = (
	get_node_or_null("CameraPivot/Camera3D/WeaponViewmodel") as WeaponViewmodel
)


func _ready() -> void:
	if weapon_state == null:
		weapon_state = WeaponState.new(weapon_data)
	_sync_ammo(true)
	var settings_store: SettingsStoreNode = (
		get_node_or_null("/root/SettingsStore") as SettingsStoreNode
	)
	if settings_store != null:
		if not settings_store.settings_changed.is_connected(_on_settings_changed):
			settings_store.settings_changed.connect(_on_settings_changed)
		apply_settings(settings_store.get_settings())
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func apply_settings(settings: PlayerSettings) -> void:
	if settings == null:
		return
	mouse_sensitivity = settings.mouse_sensitivity
	stick_look_sensitivity = settings.stick_look_sensitivity
	stick_deadzone = settings.stick_deadzone
	invert_y = settings.invert_y
	ads_sensitivity_multiplier = settings.ads_sensitivity_multiplier
	ads_toggle = settings.ads_toggle
	if camera != null:
		camera.fov = settings.fov_degrees


func on_resumed_from_pause() -> void:
	_suppress_fire_until_release = true


func is_fire_suppressed() -> bool:
	return _suppress_fire_until_release


func _on_settings_changed(settings: PlayerSettings) -> void:
	apply_settings(settings)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_apply_look(-motion.relative.x * mouse_sensitivity, -motion.relative.y * mouse_sensitivity)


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
	_update_camera_kick(delta)
	_update_viewmodel_motion()


func equip_weapon(data: WeaponData) -> void:
	weapon_data = data
	weapon_state = WeaponState.new(data)
	_sync_ammo(true)


func fire_weapon() -> bool:
	if _suppress_fire_until_release:
		return false
	if weapon_state == null or not weapon_state.try_fire():
		return false

	var shot: Dictionary = _trace_shot()
	var hit: bool = bool(shot.get("hit", false))
	var end_point: Vector3 = shot.get("end_point", Vector3.INF) as Vector3
	shot_fired.emit(hit)
	if weapon_viewmodel != null:
		weapon_viewmodel.trigger_shot(end_point)
		_apply_camera_kick()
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
	var look: Vector2 = LookMath.apply_stick_curve(raw_look, stick_deadzone)
	if look == Vector2.ZERO:
		return

	_apply_look(-look.x * stick_look_sensitivity * delta, -look.y * stick_look_sensitivity * delta)


func _apply_look(yaw_delta: float, pitch_delta: float) -> void:
	if invert_y:
		pitch_delta = -pitch_delta
	rotate_y(yaw_delta)
	camera_pivot.rotate_x(pitch_delta)
	camera_pivot.rotation.x = clampf(
		camera_pivot.rotation.x, deg_to_rad(-PITCH_LIMIT_DEGREES), deg_to_rad(PITCH_LIMIT_DEGREES)
	)
	_look_delta_accum += Vector2(rad_to_deg(yaw_delta), rad_to_deg(pitch_delta))


func _update_weapon(delta: float) -> void:
	advance_weapon(delta)
	if Input.is_action_just_pressed("reload"):
		reload_weapon()
	if _suppress_fire_until_release:
		if not Input.is_action_pressed("fire"):
			_suppress_fire_until_release = false
		return
	if Input.is_action_pressed("fire"):
		fire_weapon()


func _trace_shot() -> Dictionary:
	var result: Dictionary = {
		"hit": false,
		"end_point": Vector3.INF,
	}
	if camera == null or not camera.is_inside_tree() or not Engine.is_in_physics_frame():
		return result

	var world: World3D = camera.get_world_3d()
	if world == null:
		return result

	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var ray_end: Vector3 = origin + forward * FIRE_RANGE_METERS
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, ray_end)
	query.exclude = [get_rid()]
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		result["end_point"] = ray_end
		return result

	result["hit"] = true
	var hit_position: Variant = hit.get("position", ray_end)
	if hit_position is Vector3:
		result["end_point"] = hit_position
	else:
		result["end_point"] = ray_end
	return result


func _apply_camera_kick() -> void:
	if weapon_viewmodel == null or weapon_viewmodel.data == null:
		return

	_camera_kick_rad = minf(
		_camera_kick_rad + deg_to_rad(weapon_viewmodel.data.camera_kick_deg),
		deg_to_rad(MAX_CAMERA_KICK_DEGREES)
	)


func _update_camera_kick(delta: float) -> void:
	var recovery_speed: float = DEFAULT_CAMERA_KICK_RECOVERY_SPEED
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		recovery_speed = weapon_viewmodel.data.camera_kick_recovery_speed

	_camera_kick_rad *= exp(-recovery_speed * delta)
	if absf(_camera_kick_rad) < 0.00001:
		_camera_kick_rad = 0.0
	if camera != null:
		camera.rotation.x = _camera_kick_rad


func _update_viewmodel_motion() -> void:
	if weapon_viewmodel != null:
		var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
		var speed_ratio: float = clampf(horizontal_speed / maxf(walk_speed, 0.001), 0.0, 1.0)
		weapon_viewmodel.set_motion_input(_look_delta_accum, speed_ratio, is_on_floor())
	_look_delta_accum = Vector2.ZERO


func get_camera_kick_deg() -> float:
	return rad_to_deg(_camera_kick_rad)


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
	if weapon_viewmodel != null:
		weapon_viewmodel.set_reloading(reloading)
