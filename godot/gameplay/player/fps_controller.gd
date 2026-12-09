class_name FpsController
extends CharacterBody3D
## First-person movement and look controller for the Combat Gym vertical slice.

signal ammo_changed(current: int, max_ammo: int, is_reloading: bool)
signal shot_fired(hit: bool)
signal hit_landed(hit_position: Vector3, damage: float, is_crit: bool, killed: bool)
signal ads_changed(ads_blend: float, is_aiming: bool)
signal loadout_changed(
	active_index: int,
	active_name: String,
	holstered_name: String,
	holstered_ammo: int,
	holstered_max: int,
)
signal ability_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
)
signal reticle_updated(
	weapon_style: int,
	target_hovered: bool,
	is_sprinting: bool,
	is_reloading: bool,
	movement_spread: float,
)
signal shot_bloom_added(pixels: float)

const FIRE_RANGE_METERS: float = 120.0
const FALL_RESPAWN_Y: float = -6.0
const PITCH_LIMIT_DEGREES: float = 85.0
const DEFAULT_CAMERA_KICK_RECOVERY_SPEED: float = 14.0
const MAX_CAMERA_KICK_DEGREES: float = 8.0
const DEFAULT_ADS_BLEND_SPEED: float = 14.0
const DEFAULT_ADS_FOV_ZOOM_FACTOR: float = 1.35
const DEFAULT_ADS_RECOIL_SCALE: float = 0.6
const GRENADE_KEY_HINT: String = "G / LB"
const GRENADE_SPAWN_HEIGHT_METERS: float = 1.4
const RETICLE_MOVE_SPREAD_MAX: float = 8.0
const RETICLE_AIRBORNE_SPREAD: float = 6.0

@export var walk_speed: float = 7.0
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0022
@export var stick_look_sensitivity: float = 2.4
@export var stick_deadzone: float = 0.12
@export var invert_y: bool = false
@export var ads_sensitivity_multiplier: float = 0.6
@export var ads_toggle: bool = false
@export var weapon_data: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")
@export var secondary_weapon_data: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")
@export var aim_assist_enabled: bool = true
@export var ability_data: AbilityData = preload("res://data/abilities/frag_grenade.tres")
@export var sprint_toggle: bool = false

var loadout: WeaponLoadout
var weapon_state: WeaponState
var movement_state: MovementState = MovementState.new()
var ability_state: AbilityState
var _last_ammo: int = -1
var _last_is_reloading: bool = false
var _camera_kick_rad: float = 0.0
var _look_delta_accum: Vector2 = Vector2.ZERO
var _suppress_fire_until_release: bool = false
var _suppress_jump_until_release: bool = false
var _base_fov_degrees: float = 90.0
var _is_aiming: bool = false
var _ads_blend: float = 0.0
var _spawn_transform: Transform3D = Transform3D.IDENTITY
var _slot_viewmodels: Array[WeaponViewmodel] = []
var _soft_tracking_delta: Vector2 = Vector2.ZERO
var _base_camera_pivot_y: float = 0.0
var _last_sprint_was_joypad: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var weapon_viewmodel: WeaponViewmodel = (
	get_node_or_null("CameraPivot/Camera3D/MagnumViewmodel") as WeaponViewmodel
)
@onready var auto_rifle_viewmodel: WeaponViewmodel = (
	get_node_or_null("CameraPivot/Camera3D/AutoRifleViewmodel") as WeaponViewmodel
)
@onready var combat_audio: CombatAudio = get_node_or_null("CombatAudio") as CombatAudio


func _ready() -> void:
	_spawn_transform = global_transform
	ability_state = AbilityState.new(ability_data)
	if weapon_viewmodel == null:
		weapon_viewmodel = (
			get_node_or_null("CameraPivot/Camera3D/WeaponViewmodel") as WeaponViewmodel
		)
	_setup_loadout()
	_setup_slot_viewmodels()
	_sync_ammo(true)
	_emit_loadout_changed()
	var settings_store: SettingsStoreNode = (
		get_node_or_null("/root/SettingsStore") as SettingsStoreNode
	)
	if settings_store != null:
		if not settings_store.settings_changed.is_connected(_on_settings_changed):
			settings_store.settings_changed.connect(_on_settings_changed)
		apply_settings(settings_store.get_settings())
	if camera_pivot != null:
		_base_camera_pivot_y = camera_pivot.position.y
	_emit_ability_changed()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _setup_loadout() -> void:
	if loadout == null:
		var weapons: Array[WeaponData] = [weapon_data, secondary_weapon_data]
		loadout = WeaponLoadout.new(weapons)
	weapon_state = loadout.get_active_state()
	if weapon_state != null:
		weapon_data = weapon_state.data


func _setup_slot_viewmodels() -> void:
	if weapon_viewmodel != null:
		weapon_viewmodel.data = preload("res://data/weapons/magnum_viewmodel.tres")
	if auto_rifle_viewmodel != null:
		auto_rifle_viewmodel.data = preload("res://data/weapons/auto_rifle_viewmodel.tres")
	_slot_viewmodels = [weapon_viewmodel, auto_rifle_viewmodel]
	_apply_active_viewmodel()


func _apply_active_viewmodel() -> void:
	var active_index: int = 0
	if loadout != null:
		active_index = loadout.get_active_index()
	for index: int in range(_slot_viewmodels.size()):
		var slot_viewmodel: WeaponViewmodel = _slot_viewmodels[index]
		if slot_viewmodel != null:
			slot_viewmodel.visible = index == active_index
	weapon_viewmodel = null
	if active_index >= 0 and active_index < _slot_viewmodels.size():
		weapon_viewmodel = _slot_viewmodels[active_index]


func _sync_active_weapon_refs() -> void:
	if loadout == null:
		return
	weapon_state = loadout.get_active_state()
	if weapon_state != null:
		weapon_data = weapon_state.data
	_apply_active_viewmodel()


func _emit_loadout_changed() -> void:
	if loadout == null:
		return
	var active: WeaponState = loadout.get_active_state()
	var holstered: WeaponState = loadout.get_holstered_state()
	var active_name: String = ""
	if active != null and active.data != null:
		active_name = active.data.display_name
	var holstered_name: String = ""
	var holstered_ammo: int = 0
	var holstered_max: int = 0
	if holstered != null and holstered.data != null:
		holstered_name = holstered.data.display_name
		holstered_ammo = holstered.ammo_in_mag
		holstered_max = holstered.data.mag_size
	(
		loadout_changed
		. emit(
			loadout.get_active_index(),
			active_name,
			holstered_name,
			holstered_ammo,
			holstered_max,
		)
	)


func _on_swap_started() -> void:
	_sync_active_weapon_refs()
	_is_aiming = false
	if weapon_viewmodel != null:
		weapon_viewmodel.set_swapping(true)
		weapon_viewmodel.set_aiming(false)
	_sync_ammo(true)
	_emit_loadout_changed()


func _on_swap_finished() -> void:
	if weapon_viewmodel != null:
		weapon_viewmodel.set_swapping(false)
	_sync_ammo(true)
	_emit_loadout_changed()


func _is_weapon_swapping() -> bool:
	return loadout != null and loadout.is_swapping_weapons()


func respawn_to_spawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	_camera_kick_rad = 0.0
	if camera != null:
		camera.rotation.x = 0.0


func apply_settings(settings: PlayerSettings) -> void:
	if settings == null:
		return
	mouse_sensitivity = settings.mouse_sensitivity
	stick_look_sensitivity = settings.stick_look_sensitivity
	stick_deadzone = settings.stick_deadzone
	invert_y = settings.invert_y
	ads_sensitivity_multiplier = settings.ads_sensitivity_multiplier
	ads_toggle = settings.ads_toggle
	aim_assist_enabled = settings.aim_assist_enabled
	sprint_toggle = settings.sprint_toggle
	_base_fov_degrees = settings.fov_degrees
	_update_ads_fov()


func on_resumed_from_pause() -> void:
	_suppress_fire_until_release = true
	_suppress_jump_until_release = true
	_is_aiming = false
	_ads_blend = 0.0
	_update_ads_fov()
	if weapon_viewmodel != null:
		weapon_viewmodel.set_aiming(false)
	ads_changed.emit(_ads_blend, _is_aiming)


func is_fire_suppressed() -> bool:
	return _suppress_fire_until_release


func is_jump_suppressed() -> bool:
	return _suppress_jump_until_release


func set_aiming(aiming: bool) -> void:
	if aiming and (_is_reloading() or _is_weapon_swapping()):
		return
	_is_aiming = aiming


func toggle_aiming() -> void:
	if _is_reloading() or _is_weapon_swapping():
		return
	_is_aiming = not _is_aiming


func is_aiming() -> bool:
	return _is_aiming


func get_ads_blend() -> float:
	return _ads_blend


func get_effective_look_multiplier() -> float:
	return lerpf(1.0, ads_sensitivity_multiplier, _ads_blend)


func advance_ads(delta: float) -> void:
	var was_aiming: bool = _is_aiming
	var previous_blend: float = _ads_blend
	if _is_reloading() or _is_weapon_swapping():
		_is_aiming = false

	var target_blend: float = 1.0 if _is_aiming else 0.0
	_ads_blend = clampf(
		_damp(_ads_blend, target_blend, _ads_blend_speed(), maxf(delta, 0.0)), 0.0, 1.0
	)
	if absf(_ads_blend - target_blend) < 0.0001:
		_ads_blend = target_blend
	_update_ads_fov()

	if weapon_viewmodel != null:
		weapon_viewmodel.set_aiming(
			_is_aiming and not _is_reloading() and not _is_weapon_swapping()
		)

	if was_aiming != _is_aiming or not is_equal_approx(previous_blend, _ads_blend):
		ads_changed.emit(_ads_blend, _is_aiming)


func _on_settings_changed(settings: PlayerSettings) -> void:
	apply_settings(settings)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sprint"):
		if event is InputEventJoypadButton:
			_last_sprint_was_joypad = true
		elif event is InputEventKey:
			_last_sprint_was_joypad = false
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var look_multiplier: float = get_effective_look_multiplier()
		_apply_look(
			-motion.relative.x * mouse_sensitivity * look_multiplier,
			-motion.relative.y * mouse_sensitivity * look_multiplier,
		)


func _physics_process(delta: float) -> void:
	_update_stick_look(delta)
	_tick_ability(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta

	if _suppress_jump_until_release:
		if not Input.is_action_pressed("jump"):
			_suppress_jump_until_release = false
	elif Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_backward"
	)
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	(
		movement_state
		. step(
			delta,
			Input.is_action_pressed("sprint"),
			Input.is_action_just_pressed("sprint"),
			Input.is_action_pressed("crouch"),
			Input.is_action_just_pressed("crouch"),
			direction,
			input_dir.y < -0.1,
			is_on_floor(),
			sprint_toggle or _last_sprint_was_joypad,
		)
	)
	var speed_multiplier: float = movement_state.get_speed_multiplier()
	if movement_state.is_sliding:
		var slide_velocity: Vector3 = movement_state.slide_direction * walk_speed * speed_multiplier
		velocity.x = slide_velocity.x
		velocity.z = slide_velocity.z
	elif direction != Vector3.ZERO:
		velocity.x = direction.x * walk_speed * speed_multiplier
		velocity.z = direction.z * walk_speed * speed_multiplier
	else:
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)

	if camera_pivot != null:
		camera_pivot.position.y = (
			_base_camera_pivot_y
			+ movement_state.current_eye_height
			- MovementState.STANDING_EYE_HEIGHT
		)

	if Input.is_action_just_pressed("grenade"):
		throw_grenade()

	move_and_slide()
	if global_position.y < FALL_RESPAWN_Y:
		respawn_to_spawn()
	_update_weapon(delta)
	_update_aim_input()
	advance_ads(delta)
	_update_camera_kick(delta)
	_update_viewmodel_motion()
	_update_sprint_and_reticle()


func _tick_ability(delta: float) -> void:
	if ability_state == null:
		return
	var previous_cooldown: float = ability_state.cooldown_remaining
	ability_state.tick(delta)
	if not is_equal_approx(previous_cooldown, ability_state.cooldown_remaining):
		_emit_ability_changed()


func _update_sprint_and_reticle() -> void:
	if weapon_viewmodel != null:
		weapon_viewmodel.set_sprinting(movement_state.is_sprinting)
	var weapon_style: int = 0
	if weapon_data != null and weapon_data.is_automatic:
		weapon_style = 1
	(
		reticle_updated
		. emit(
			weapon_style,
			_is_reticle_over_target(),
			movement_state.is_sprinting,
			_is_reloading(),
			_movement_spread_pixels(),
		)
	)


func _is_reticle_over_target() -> bool:
	if camera == null or not camera.is_inside_tree() or not is_inside_tree():
		return false
	var world: World3D = camera.get_world_3d()
	if world == null:
		return false
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	if space_state == null:
		return false
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var zones: Array = get_tree().get_nodes_in_group("combat_hitbox")
	var best: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			space_state,
			origin,
			forward,
			zones,
			[get_rid()],
			FIRE_RANGE_METERS,
			AimAssist.FRICTION_CONE_DEG * 0.6,
		)
	)
	return not best.is_empty()


func _movement_spread_pixels() -> float:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var reference_speed: float = maxf(walk_speed * MovementState.SPRINT_MULTIPLIER, 0.001)
	var spread: float = (
		clampf(horizontal_speed / reference_speed, 0.0, 1.0) * RETICLE_MOVE_SPREAD_MAX
	)
	if not is_on_floor():
		spread += RETICLE_AIRBORNE_SPREAD
	return spread


func _emit_ability_changed() -> void:
	var display_name: String = ""
	var cooldown_remaining: float = 0.0
	var cooldown_total: float = 0.0
	var data: AbilityData = ability_data
	if ability_state != null:
		cooldown_remaining = ability_state.cooldown_remaining
		if ability_state.data != null:
			data = ability_state.data
	if data != null:
		display_name = data.display_name
		cooldown_total = data.cooldown_seconds
	ability_changed.emit(display_name, GRENADE_KEY_HINT, cooldown_remaining, cooldown_total)


func equip_weapon(data: WeaponData) -> void:
	weapon_data = data
	if loadout != null:
		var active_index: int = loadout.get_active_index()
		if active_index >= 0 and active_index < loadout.slots.size():
			loadout.slots[active_index] = WeaponState.new(data)
			weapon_state = loadout.slots[active_index]
		else:
			weapon_state = WeaponState.new(data)
	else:
		weapon_state = WeaponState.new(data)
	_sync_ammo(true)
	_emit_loadout_changed()


func switch_weapon(slot_index: int) -> bool:
	if loadout == null or not loadout.start_swap(slot_index):
		return false
	_on_swap_started()
	return true


func cycle_weapon() -> bool:
	if loadout == null or not loadout.cycle_weapon():
		return false
	_on_swap_started()
	return true


func fire_weapon() -> bool:
	if _suppress_fire_until_release:
		return false
	if _is_weapon_swapping():
		return false
	movement_state.cancel_sprint()
	if weapon_state == null or not weapon_state.try_fire():
		return false

	var was_low_ammo: bool = weapon_state.is_low_ammo()
	var is_automatic: bool = weapon_data != null and weapon_data.is_automatic
	var shot: Dictionary = _trace_shot()
	var hit: bool = bool(shot.get("hit", false))
	var end_point: Vector3 = shot.get("end_point", Vector3.INF) as Vector3
	shot_fired.emit(hit)
	if combat_audio != null:
		if is_automatic:
			combat_audio.play_auto_rifle_shot(was_low_ammo)
		else:
			combat_audio.play_shot(was_low_ammo)
	shot_bloom_added.emit(5.0 if is_automatic else 8.0)
	_handle_target_hit(shot)
	if weapon_viewmodel != null:
		weapon_viewmodel.trigger_shot(end_point)
		_apply_camera_kick()
	_sync_ammo()
	return true


func _handle_target_hit(shot: Dictionary) -> void:
	if not bool(shot.get("target_hit", false)):
		return
	var hit_position: Vector3 = shot.get("hit_position", Vector3.ZERO) as Vector3
	var damage: float = float(shot.get("damage", 0.0))
	var is_crit: bool = bool(shot.get("is_crit", false))
	var killed: bool = bool(shot.get("killed", false))
	hit_landed.emit(hit_position, damage, is_crit, killed)
	if combat_audio != null:
		combat_audio.play_hit(is_crit, killed)
	_spawn_damage_number(hit_position, damage, is_crit)


func _spawn_damage_number(hit_position: Vector3, damage: float, is_crit: bool) -> void:
	if not is_inside_tree():
		return
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_parent()
	if parent == null:
		return
	var damage_number: DamageNumber3D = DamageNumber3D.new()
	parent.add_child(damage_number)
	damage_number.global_position = hit_position + DamageNumber3D.SPAWN_OFFSET
	damage_number.setup(damage, is_crit)


func reload_weapon() -> bool:
	if weapon_state == null:
		return false

	var started: bool = weapon_state.start_reload()
	if started:
		movement_state.cancel_sprint()
		_is_aiming = false
		_sync_ammo()
	return started


func throw_grenade() -> bool:
	if _is_weapon_swapping() or ability_state == null:
		return false
	if not ability_state.try_trigger():
		return false

	movement_state.cancel_sprint()
	if combat_audio != null:
		combat_audio.play_grenade_throw()

	var data: AbilityData = ability_state.data
	if data == null:
		data = ability_data
	if data == null:
		return false

	var parent: Node = null
	if is_inside_tree():
		parent = get_tree().current_scene
	if parent == null:
		parent = get_parent()
	if parent == null:
		return false

	var origin: Vector3 = global_position + Vector3.UP * GRENADE_SPAWN_HEIGHT_METERS
	var forward: Vector3 = -global_transform.basis.z
	if camera != null and camera.is_inside_tree():
		origin = camera.global_position
		forward = -camera.global_transform.basis.z
	var initial_velocity: Vector3 = forward * data.throw_speed + Vector3.UP * data.upward_boost

	var projectile: GrenadeProjectile = GrenadeProjectile.new()
	parent.add_child(projectile)
	var exclude_rids: Array[RID] = [get_rid()]
	(
		projectile
		. launch(
			origin,
			initial_velocity,
			data.max_damage,
			data.blast_radius,
			data.fuse_seconds,
			data.bounce_damping,
			data.max_bounces,
			data.detonate_on_target_hit,
			exclude_rids,
		)
	)
	projectile.detonated.connect(_on_grenade_detonated)
	_emit_ability_changed()
	return true


func _on_grenade_detonated(impact_position: Vector3, hits: Array[Dictionary]) -> void:
	if combat_audio != null:
		combat_audio.play_grenade_explosion()
	for hit: Dictionary in hits:
		var hit_position: Vector3 = hit.get("hit_position", impact_position) as Vector3
		var damage: float = float(hit.get("damage", 0.0))
		var is_crit: bool = bool(hit.get("is_crit", false))
		var killed: bool = bool(hit.get("killed", false))
		hit_landed.emit(hit_position, damage, is_crit, killed)
		_spawn_damage_number(hit_position, damage, is_crit)


func advance_weapon(delta: float) -> void:
	if loadout == null:
		if weapon_state == null:
			return
		weapon_state.tick(delta)
		_sync_ammo()
		return

	var was_swapping: bool = loadout.is_swapping_weapons()
	loadout.tick(delta)
	weapon_state = loadout.get_active_state()
	if weapon_state != null:
		weapon_data = weapon_state.data
	if was_swapping and not loadout.is_swapping_weapons():
		_on_swap_finished()
	_sync_ammo()


func _update_stick_look(delta: float) -> void:
	var raw_look: Vector2 = Vector2(
		Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"),
		Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up")
	)
	var look: Vector2 = LookMath.apply_stick_curve(raw_look, stick_deadzone)
	var friction_scale: float = 1.0
	var tracking_delta: Vector2 = Vector2.ZERO

	if aim_assist_enabled and not _is_weapon_swapping():
		friction_scale = _update_aim_assist(delta)
		tracking_delta = _consume_soft_tracking_delta()

	if look != Vector2.ZERO:
		var look_multiplier: float = get_effective_look_multiplier() * friction_scale
		_apply_look(
			-look.x * stick_look_sensitivity * look_multiplier * delta,
			-look.y * stick_look_sensitivity * look_multiplier * delta,
		)
	if tracking_delta != Vector2.ZERO:
		var track_pitch: float = tracking_delta.y if invert_y else -tracking_delta.y
		_apply_look(tracking_delta.x, track_pitch)


func _update_aim_assist(delta: float) -> float:
	_soft_tracking_delta = Vector2.ZERO
	if camera == null or not camera.is_inside_tree() or not is_inside_tree():
		return 1.0
	var world: World3D = camera.get_world_3d()
	if world == null:
		return 1.0
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var zones: Array = get_tree().get_nodes_in_group("combat_hitbox")
	var best: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			world.direct_space_state,
			origin,
			forward,
			zones,
			[get_rid()],
			FIRE_RANGE_METERS,
			AimAssist.FRICTION_CONE_DEG,
		)
	)
	if best.is_empty():
		return 1.0
	var zone: HitboxZone = best.get("zone", null) as HitboxZone
	if zone == null:
		return 1.0
	var aim_point: Vector3 = zone.get_aim_point()
	var angle_deg: float = AimAssist.compute_angle_deg(origin, forward, aim_point)
	_soft_tracking_delta = (
		AimAssist
		. compute_soft_tracking_delta(
			origin,
			forward,
			aim_point,
			delta,
		)
	)
	return AimAssist.compute_reticle_friction(angle_deg)


func _consume_soft_tracking_delta() -> Vector2:
	return _soft_tracking_delta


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
	if Input.is_action_just_pressed("weapon_slot_1"):
		switch_weapon(0)
	elif Input.is_action_just_pressed("weapon_slot_2"):
		switch_weapon(1)
	elif Input.is_action_just_pressed("weapon_swap"):
		cycle_weapon()
	if Input.is_action_just_pressed("reload"):
		reload_weapon()
	if _suppress_fire_until_release:
		if not Input.is_action_pressed("fire"):
			_suppress_fire_until_release = false
		return
	if _is_weapon_swapping():
		return
	var wants_fire: bool = false
	if weapon_data != null and weapon_data.is_automatic:
		wants_fire = Input.is_action_pressed("fire")
	else:
		wants_fire = Input.is_action_just_pressed("fire")
	if wants_fire:
		fire_weapon()


func _update_aim_input() -> void:
	if _is_reloading() or _is_weapon_swapping():
		_is_aiming = false
		return
	var was_aiming: bool = _is_aiming
	if ads_toggle:
		if Input.is_action_just_pressed("aim"):
			_is_aiming = not _is_aiming
	else:
		_is_aiming = Input.is_action_pressed("aim")
	if _is_aiming and not was_aiming:
		movement_state.cancel_sprint()


func _trace_shot() -> Dictionary:
	var result: Dictionary = {
		"hit": false,
		"end_point": Vector3.INF,
		"target_hit": false,
		"hit_position": Vector3.ZERO,
		"damage": 0.0,
		"is_crit": false,
		"killed": false,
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
	var resolved_position: Vector3 = ray_end
	if not hit.is_empty():
		result["hit"] = true
		var hit_position: Variant = hit.get("position", ray_end)
		if hit_position is Vector3:
			resolved_position = hit_position
		result["end_point"] = resolved_position

	var collider: Object = null
	if not hit.is_empty():
		collider = hit.get("collider") as Object
	if collider is HitboxZone and weapon_state != null:
		var zone: HitboxZone = collider as HitboxZone
		var hit_result: Dictionary = zone.take_hit(weapon_state.data.damage, resolved_position)
		result["target_hit"] = true
		result["hit_position"] = resolved_position
		result["damage"] = float(hit_result.get("damage", 0.0))
		result["is_crit"] = bool(hit_result.get("is_crit", false))
		result["killed"] = bool(hit_result.get("killed", false))
		return result

	if aim_assist_enabled and weapon_state != null and is_inside_tree():
		var max_distance: float = FIRE_RANGE_METERS
		if not hit.is_empty():
			max_distance = origin.distance_to(resolved_position)
		var cone_deg: float = (
			AimAssist.MAGNETISM_ADS_CONE_DEG if _is_aiming else AimAssist.MAGNETISM_HIP_CONE_DEG
		)
		var zones: Array = get_tree().get_nodes_in_group("combat_hitbox")
		var assist: Dictionary = (
			AimAssist
			. find_target_zone_in_cone(
				space_state,
				origin,
				forward,
				zones,
				[get_rid()],
				max_distance,
				cone_deg,
			)
		)
		if not assist.is_empty():
			var assist_zone: HitboxZone = assist.get("zone", null) as HitboxZone
			if assist_zone != null:
				var aim_point: Vector3 = assist_zone.get_aim_point()
				var assist_hit: Dictionary = (
					assist_zone
					. take_hit(
						weapon_state.data.damage,
						aim_point,
					)
				)
				result["hit"] = true
				result["end_point"] = aim_point
				result["target_hit"] = true
				result["hit_position"] = aim_point
				result["damage"] = float(assist_hit.get("damage", 0.0))
				result["is_crit"] = bool(assist_hit.get("is_crit", false))
				result["killed"] = bool(assist_hit.get("killed", false))
				return result

	if hit.is_empty():
		result["end_point"] = ray_end
	return result


func _apply_camera_kick() -> void:
	if weapon_viewmodel == null or weapon_viewmodel.data == null:
		return

	var kick_scale: float = lerpf(1.0, _ads_recoil_scale(), _ads_blend)
	_camera_kick_rad = minf(
		_camera_kick_rad + deg_to_rad(weapon_viewmodel.data.camera_kick_deg * kick_scale),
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


func _is_reloading() -> bool:
	return weapon_state != null and weapon_state.is_reloading


func _ads_blend_speed() -> float:
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return maxf(weapon_viewmodel.data.ads_blend_speed, 0.001)
	return DEFAULT_ADS_BLEND_SPEED


func _ads_fov_zoom_factor() -> float:
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return maxf(weapon_viewmodel.data.ads_fov_zoom_factor, 1.0)
	return DEFAULT_ADS_FOV_ZOOM_FACTOR


func _ads_recoil_scale() -> float:
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return clampf(weapon_viewmodel.data.ads_recoil_scale, 0.0, 1.0)
	return DEFAULT_ADS_RECOIL_SCALE


func _update_ads_fov() -> void:
	if camera == null:
		return
	var zoomed_fov: float = _base_fov_degrees / _ads_fov_zoom_factor()
	camera.fov = lerpf(_base_fov_degrees, zoomed_fov, _ads_blend)


static func _damp(current: float, target: float, speed: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-speed * delta))


func _sync_ammo(force: bool = false) -> void:
	if weapon_state == null:
		return

	var current_ammo: int = weapon_state.ammo_in_mag
	var max_ammo: int = weapon_state.data.mag_size
	var reloading: bool = weapon_state.is_reloading
	var was_reloading: bool = _last_is_reloading
	if force or current_ammo != _last_ammo or reloading != _last_is_reloading:
		_last_ammo = current_ammo
		_last_is_reloading = reloading
		ammo_changed.emit(current_ammo, max_ammo, reloading)
	if reloading and not was_reloading and combat_audio != null:
		combat_audio.play_reload()
	if weapon_viewmodel != null:
		weapon_viewmodel.set_reloading(reloading)
		weapon_viewmodel.set_low_ammo(weapon_state.is_low_ammo())
