class_name FpsController
extends WeaponZoomAccess
## First-person movement and look coordinator for the Combat Gym vertical slice.
## Owns movement, camera, vitals, respawn, and HUD signal emission. Weapon,
## ability, and input-guard state machines live in child components.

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
signal vitals_changed(
	current_shield: float,
	max_shield: float,
	current_health: float,
	max_health: float,
	shield_type: int,
	is_recharging: bool,
)
signal element_changed(damage_type: int, supports_toggle: bool)
signal barrier_changed(
	display_name: String, key_hint: String, cooldown_remaining: float, cooldown_total: float
)
signal barrier_blind_triggered(duration_seconds: float)
signal ui_scale_changed(scale: float)
signal weapon_hud_changed(visible: bool)
signal camera_snapshot_requested
signal camera_recording_started
signal camera_recording_stopped

const FIRE_RANGE_METERS: float = 120.0
const FALL_RESPAWN_Y: float = -6.0
const PITCH_LIMIT_DEGREES: float = 85.0
const DEFAULT_CAMERA_KICK_RECOVERY_SPEED: float = 14.0
const MAX_CAMERA_KICK_DEGREES: float = 8.0
const DEFAULT_ADS_BLEND_SPEED: float = 14.0
const DEFAULT_ADS_FOV_ZOOM_FACTOR: float = 1.35
const DEFAULT_ADS_RECOIL_SCALE: float = 0.6
const ELEMENT_TOGGLE_HOLD_SECONDS: float = 0.35
const GRENADE_KEY_HINT: String = "G / LB"
const GRENADE_SPAWN_HEIGHT_METERS: float = 1.4
const BARRIER_KEY_HINT: String = "F / RB"
const BARRIER_DEPLOY_FORWARD_METERS: float = 1.1
const BARRIER_BLIND_FLASH_SECONDS: float = 0.55
const RETICLE_MOVE_SPREAD_MAX: float = 8.0
const RETICLE_AIRBORNE_SPREAD: float = 6.0
const AOC_POP_CAMERA_KICK_DEGREES: float = 2.0
# Compensate for the 1.5x canvas scale from 720p viewport units to 1080p screen pixels.
const SCREEN_RELATIVE_SENSITIVITY_SCALE: float = 0.6666667

@export var walk_speed: float = 7.0
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0022
@export var stick_look_sensitivity: float = 2.4
@export var stick_deadzone: float = 0.12
@export var invert_y: bool = false
@export var ads_sensitivity_multiplier: float = 0.6
@export var ads_toggle: bool = false
@export var weapon_data: WeaponData:
	get:
		if _components_ready and weapon_rig != null:
			return weapon_rig.weapon_data
		return _weapon_data_export
	set(value):
		_weapon_data_export = value
@export var secondary_weapon_data: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")
@export var aim_assist_enabled: bool = true
@export var ability_data: AbilityData = preload("res://data/abilities/frag_grenade.tres")
@export var sprint_toggle: bool = false

var ui_scale: float = PlayerSettings.UI_SCALE_DEFAULT
var movement_state: MovementState = MovementState.new()
var ability_state: AbilityState
var player_vitals: PlayerVitals = PlayerVitals.new()
var ability_runner: AbilityRunner
var input_lockout: InputLockout
var player_rig: PlayerRig
var dev_pov_camera: DevPovCamera
var fp_arms_rig: FpArmsRig

var loadout: WeaponLoadout:
	get:
		return weapon_rig.loadout if weapon_rig != null else null
var weapon_state: WeaponState:
	get:
		return weapon_rig.weapon_state if weapon_rig != null else null
var weapon_viewmodel: WeaponViewmodel:
	get:
		if _components_ready and weapon_rig != null:
			return weapon_rig.weapon_viewmodel
		return _magnum_viewmodel

var _weapon_data_export: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")
var _camera_kick_rad: float = 0.0
var _look_delta_accum: Vector2 = Vector2.ZERO
var _base_fov_degrees: float = 90.0
var _spawn_transform: Transform3D = Transform3D.IDENTITY
var _soft_tracking_delta: Vector2 = Vector2.ZERO
var _reticle_target: CombatTarget = null
var _last_sprint_was_joypad: bool = false
var _last_look_was_stick: bool = false
var _components_ready: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var auto_rifle_viewmodel: WeaponViewmodel = (
	get_node_or_null("CameraPivot/Camera3D/AutoRifleViewmodel") as WeaponViewmodel
)
@onready var combat_audio: CombatAudio = get_node_or_null("CombatAudio") as CombatAudio
@onready var _magnum_viewmodel: WeaponViewmodel = (
	get_node_or_null("CameraPivot/Camera3D/MagnumViewmodel") as WeaponViewmodel
)


func _ready() -> void:
	_spawn_transform = global_transform
	input_lockout = InputLockout.new()
	ability_state = AbilityState.new(ability_data)
	if _magnum_viewmodel == null:
		_magnum_viewmodel = (
			get_node_or_null("CameraPivot/Camera3D/WeaponViewmodel") as WeaponViewmodel
		)
	_create_components()
	var settings_store: SettingsStoreNode = (
		get_node_or_null("/root/SettingsStore") as SettingsStoreNode
	)
	if settings_store != null:
		if not settings_store.settings_changed.is_connected(apply_settings):
			settings_store.settings_changed.connect(apply_settings)
		apply_settings(settings_store.get_settings())
	player_vitals.vitals_changed.connect(vitals_changed.emit)
	_connect_hazard_signals()
	player_vitals.sync_snapshot(true)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_ensure_player_rig()
	var arms_scene: PackedScene = load("res://scenes/player/fp_arms_rig.tscn")
	fp_arms_rig = arms_scene.instantiate() as FpArmsRig
	camera.add_child(fp_arms_rig)
	player_rig.mag_inserted.connect(weapon_rig.on_mag_inserted)
	player_rig.reload_sound_requested.connect(weapon_rig.play_reload_sound)
	_setup_dev_pov()
	_sync_magnum_body()


func _setup_dev_pov() -> void:
	if not DevPovCamera.is_available():
		return
	dev_pov_camera = DevPovCamera.new()
	dev_pov_camera.name = "DevPovCamera"
	add_child(dev_pov_camera)
	dev_pov_camera.setup(self, camera_pivot, camera, player_rig)
	weapon_rig.shot_fired.connect(player_rig.on_weapon_shot)
	weapon_rig.reload_started.connect(player_rig.on_weapon_reload)
	var viewmodels: Array[WeaponViewmodel] = [_magnum_viewmodel, auto_rifle_viewmodel]
	for viewmodel: WeaponViewmodel in viewmodels:
		if (
			viewmodel == null
			or dev_pov_camera.third_person_changed.is_connected(viewmodel.set_third_person)
		):
			continue
		dev_pov_camera.third_person_changed.connect(viewmodel.set_third_person)
	if not dev_pov_camera.third_person_changed.is_connected(_on_third_person_changed):
		dev_pov_camera.third_person_changed.connect(_on_third_person_changed)


func _ensure_player_rig() -> void:
	if player_rig != null:
		return
	player_rig = PlayerRig.new()
	player_rig.name = "PlayerRig"
	add_child(player_rig)


func _sync_magnum_body() -> void:
	if player_rig == null or camera == null or weapon_rig == null:
		return
	if camera.get_parent() != camera_pivot:
		camera.reparent(camera_pivot, false)
	camera.set_cull_mask_value(1, true)
	camera.set_cull_mask_value(PlayerRig.VIEWMODEL_RENDER_LAYER, true)
	if dev_pov_camera != null and dev_pov_camera.is_third_person():
		return
	camera.set_cull_mask_value(PlayerRig.BODY_HIDDEN_LAYER, false)
	_set_mesh_render_layer(auto_rifle_viewmodel, PlayerRig.VIEWMODEL_RENDER_LAYER)
	var magnum_equipped: bool = (
		_magnum_viewmodel != null and weapon_rig.weapon_viewmodel == _magnum_viewmodel
	)
	if magnum_equipped:
		player_rig.set_dev_visible(true)
		_reparent_magnum_viewmodel(camera)
		_set_mesh_render_layer(_magnum_viewmodel, PlayerRig.VIEWMODEL_RENDER_LAYER)
		if _magnum_viewmodel != null and _magnum_viewmodel.first_person_arms != null:
			_magnum_viewmodel.first_person_arms.visible = true
		return
	_reparent_magnum_viewmodel(camera)
	if _magnum_viewmodel != null and _magnum_viewmodel.first_person_arms != null:
		_magnum_viewmodel.first_person_arms.visible = true
	if player_rig != null:
		player_rig.set_dev_visible(false)


func _on_third_person_changed(enabled: bool) -> void:
	fp_arms_rig.set_arms_visible(not enabled)
	if camera != null:
		camera.set_cull_mask_value(PlayerRig.BODY_HIDDEN_LAYER, enabled)
	if _magnum_viewmodel == null or player_rig == null:
		return
	if not enabled:
		_reparent_magnum_viewmodel(camera)
		return
	var hand_attachment: BoneAttachment3D = player_rig.get_right_hand_bone_attachment()
	if hand_attachment == null:
		return
	_reparent_magnum_viewmodel(hand_attachment)


func _reparent_magnum_viewmodel(new_parent: Node3D) -> void:
	if _magnum_viewmodel == null or _magnum_viewmodel.get_parent() == new_parent:
		return
	_magnum_viewmodel.reparent(new_parent, false)
	_magnum_viewmodel.position = Vector3.ZERO


func _set_mesh_render_layer(root: Node, layer: int) -> void:
	if root == null:
		return
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	for mesh_node: Node in meshes:
		var mesh: MeshInstance3D = mesh_node as MeshInstance3D
		if mesh != null:
			mesh.set_layer_mask_value(layer, true)


func _create_components() -> void:
	weapon_rig = WeaponRig.new()
	weapon_rig.name = "WeaponRig"
	add_child(weapon_rig)
	weapon_rig.ammo_changed.connect(ammo_changed.emit)
	weapon_rig.shot_fired.connect(shot_fired.emit)
	weapon_rig.bloom_changed.connect(shot_bloom_added.emit)
	weapon_rig.loadout_changed.connect(loadout_changed.emit)
	weapon_rig.element_changed.connect(element_changed.emit)
	weapon_rig.element_changed.connect(_sync_barrier_element)
	weapon_rig.ads_changed.connect(ads_changed.emit)
	weapon_rig.reticle_updated.connect(reticle_updated.emit)
	weapon_rig.impact_resolved.connect(_handle_target_hit)
	weapon_rig.shot_presented.connect(_apply_camera_kick)
	weapon_rig.weapon_hud_changed.connect(weapon_hud_changed.emit)
	weapon_rig.camera_snapshot_requested.connect(camera_snapshot_requested.emit)
	weapon_rig.camera_recording_started.connect(camera_recording_started.emit)
	weapon_rig.camera_recording_stopped.connect(camera_recording_stopped.emit)
	weapon_rig.weapon_refs_changed.connect(_sync_magnum_body)
	(
		weapon_rig
		. setup(
			[_weapon_data_export, secondary_weapon_data, WeaponRig.SNIPER_DATA],
			movement_state,
			combat_audio,
			camera,
			_magnum_viewmodel,
			auto_rifle_viewmodel,
			_base_fov_degrees,
		)
	)

	ability_runner = AbilityRunner.new()
	ability_runner.name = "AbilityRunner"
	add_child(ability_runner)
	ability_runner.setup(
		ability_state, ability_data, movement_state, combat_audio, GRENADE_KEY_HINT
	)
	ability_runner.ability_changed.connect(ability_changed.emit)
	ability_runner.detonated.connect(_on_grenade_detonated)
	ability_runner.self_damage.connect(_apply_player_damage)
	ability_runner.setup_barrier(AbilityRunner.BARRIER_MECH_DATA, BARRIER_KEY_HINT)
	ability_runner.barrier_changed.connect(barrier_changed.emit)
	ability_runner.barrier_blinded.connect(_on_barrier_blinded)
	ability_runner.barrier_doppler_pulse.connect(_on_barrier_doppler_pulse)
	_components_ready = true
	ability_runner.sync_state()


func respawn_to_spawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	_set_camera_kick(0.0)
	if ability_runner != null:
		ability_runner.reset_barrier_cooldown()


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
	ui_scale = settings.ui_scale
	_base_fov_degrees = settings.fov_degrees
	if weapon_rig != null:
		weapon_rig.set_base_fov(_base_fov_degrees)
	ui_scale_changed.emit(ui_scale)


func on_resumed_from_pause() -> void:
	if input_lockout != null:
		input_lockout.resume_from_pause()
	if weapon_rig != null:
		weapon_rig.reset_ads()


func is_fire_suppressed() -> bool:
	return input_lockout != null and input_lockout.suppress_fire_until_release


func is_jump_suppressed() -> bool:
	return input_lockout != null and input_lockout.suppress_jump_until_release


func set_aiming(aiming: bool) -> void:
	if weapon_rig != null:
		weapon_rig.set_aiming(aiming)


func is_aiming() -> bool:
	return weapon_rig != null and weapon_rig.is_aiming


func get_ads_blend() -> float:
	return weapon_rig.ads_blend if weapon_rig != null else 0.0


func get_effective_look_multiplier() -> float:
	var ads_scale: float = lerpf(1.0, ads_sensitivity_multiplier, get_ads_blend())
	if weapon_rig == null:
		return ads_scale
	var zoom_scale: float = weapon_rig.get_zoom_access().get_sensitivity_scale()
	return ads_scale * lerpf(1.0, zoom_scale, get_ads_blend())


func advance_ads(delta: float) -> void:
	if weapon_rig != null:
		weapon_rig.advance_ads(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _should_recapture_mouse(event, get_tree().paused, DisplayServer.get_name() == "headless"):
		# Web builds require a user gesture to recapture the cursor.
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if event.is_action_pressed("sprint"):
		if event is InputEventJoypadButton:
			_last_sprint_was_joypad = true
		elif event is InputEventKey:
			_last_sprint_was_joypad = false
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_apply_mouse_motion(event as InputEventMouseMotion)
	if event is InputEventMouseButton and weapon_rig != null:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP:
			if weapon_rig.get_zoom_access().handle_wheel(1):
				get_viewport().set_input_as_handled()
		elif mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if weapon_rig.get_zoom_access().handle_wheel(-1):
				get_viewport().set_input_as_handled()


func _apply_mouse_motion(motion: InputEventMouseMotion) -> void:
	_last_look_was_stick = false
	var look_multiplier: float = get_effective_look_multiplier()
	_apply_look(
		(
			-motion.screen_relative.x
			* mouse_sensitivity
			* look_multiplier
			* SCREEN_RELATIVE_SENSITIVITY_SCALE
		),
		(
			-motion.screen_relative.y
			* mouse_sensitivity
			* look_multiplier
			* SCREEN_RELATIVE_SENSITIVITY_SCALE
		),
	)


func _should_recapture_mouse(event: InputEvent, is_paused: bool, is_headless: bool) -> bool:
	if is_paused or is_headless or not event is InputEventMouseButton:
		return false
	var click: InputEventMouseButton = event as InputEventMouseButton
	return click.pressed and click.button_index == MOUSE_BUTTON_LEFT


func _physics_process(delta: float) -> void:
	_update_stick_look(delta)
	ShotTracer.update_reticle_target(self)
	if ability_runner != null:
		ability_runner.ability_state = ability_state
		ability_runner.tick(delta)
	player_vitals.step(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta

	if input_lockout != null and input_lockout.suppress_jump_until_release:
		input_lockout.tick_jump(Input.is_action_pressed("jump"))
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
	velocity = movement_state.apply_horizontal_velocity(velocity, direction, walk_speed)

	if Input.is_action_just_pressed("element_toggle"):
		toggle_element()

	if Input.is_action_just_pressed("grenade"):
		throw_grenade()

	if Input.is_action_just_pressed("deploy_barrier") and not _is_camera_slot_active():
		deploy_barrier()

	move_and_slide()
	if global_position.y < FALL_RESPAWN_Y:
		respawn_to_spawn()
	if dev_pov_camera != null:
		dev_pov_camera.step(delta, velocity, is_on_floor(), movement_state.is_sprinting, walk_speed)
	if player_rig != null:
		player_rig.set_weapon_state(weapon_state != null, weapon_rig.is_aiming)
	_update_weapon(delta)
	_update_aim_input()
	advance_ads(delta)
	_update_camera_kick(delta)
	_update_weapon_presentation()
	player_vitals.sync_snapshot()


func _update_weapon_presentation() -> void:
	if weapon_rig == null:
		return
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	(
		weapon_rig
		. update_presentation(
			_look_delta_accum,
			horizontal_speed,
			walk_speed,
			is_on_floor(),
			movement_state.is_sprinting,
			ShotTracer.is_reticle_over_target(self),
		)
	)
	_look_delta_accum = Vector2.ZERO


func equip_weapon(data: WeaponData) -> void:
	if weapon_rig == null:
		return
	weapon_rig.combat_audio = combat_audio
	weapon_rig.equip_weapon(data)


func switch_weapon(slot_index: int) -> bool:
	if weapon_rig == null:
		return false
	return weapon_rig.switch_weapon(slot_index)


func cycle_weapon() -> bool:
	if weapon_rig == null:
		return false
	return weapon_rig.cycle_weapon()


func toggle_element() -> bool:
	if weapon_rig == null:
		return false
	weapon_rig.combat_audio = combat_audio
	return weapon_rig.toggle_element()


func _apply_player_damage(damage: float, attack_type: int) -> void:
	if player_vitals == null or damage <= 0.0:
		return
	player_vitals.take_damage(damage, attack_type)
	if not player_vitals.is_alive():
		respawn_to_spawn()
		player_vitals.reset()
		if input_lockout != null:
			input_lockout.suppress_fire()
	player_vitals.sync_snapshot(true)


func _apply_hit_vitals_feedback(shield_broken: bool, killed: bool, shield_type: int) -> void:
	player_vitals.on_enemy_hit(shield_broken, killed)
	if shield_broken and combat_audio != null:
		combat_audio.play_shield_break()
		if shield_type == DamageType.Type.DOPPLER:
			combat_audio.play_aoc_pulse()
	player_vitals.sync_snapshot()


func _connect_hazard_signals() -> void:
	HazardLink.bind_tree(get_tree(), self, &"_on_hazard_node_added", &"_on_hazard_tick")


func _on_hazard_node_added(node: Node) -> void:
	HazardLink.bind_node(node, self, &"_on_hazard_tick")


func _on_hazard_tick(damage: float, attack_type: int) -> void:
	_apply_player_damage(damage, attack_type)


func fire_weapon() -> bool:
	if weapon_rig == null or input_lockout == null:
		return false
	if input_lockout.suppress_fire_until_release:
		return false
	weapon_rig.combat_audio = combat_audio
	if not weapon_rig.try_begin_fire(false):
		return false

	var shot: Dictionary = _trace_shot()
	weapon_rig.complete_fire(shot)
	return true


func _handle_target_hit(shot: Dictionary) -> void:
	if not bool(shot.get("target_hit", false)):
		return
	var hit_position: Vector3 = shot.get("hit_position", Vector3.ZERO) as Vector3
	var damage: float = float(shot.get("damage", 0.0))
	var is_crit: bool = bool(shot.get("is_crit", false))
	var killed: bool = bool(shot.get("killed", false))
	var shield_broken: bool = bool(shot.get("shield_broken", false))
	var fallback_type: int = (
		weapon_state.get_active_damage_type() if weapon_state != null else DamageType.Type.MECH
	)
	var attack_type: int = int(shot.get("attack_type", fallback_type))
	var shield_type: int = int(shot.get("shield_type", -1))
	var is_barrier_hit: bool = bool(shot.get("is_barrier", false))
	hit_landed.emit(hit_position, damage, is_crit, killed)
	if combat_audio != null:
		combat_audio.play_hit(is_crit, killed)
	if not is_barrier_hit:
		_apply_hit_vitals_feedback(shield_broken, killed, shield_type)
	if bool(shot.get("accepted", true)):
		_apply_aoc_knockback(hit_position, shield_type, attack_type, shield_broken)
	if damage > 0.0:
		_spawn_damage_number(hit_position, damage, is_crit)


func _spawn_damage_number(hit_position: Vector3, damage: float, is_crit: bool) -> void:
	DamageNumber3D.spawn_for(self, hit_position, damage, is_crit)


func reload_weapon() -> bool:
	if weapon_rig == null:
		return false
	weapon_rig.combat_audio = combat_audio
	return weapon_rig.reload_weapon()


func throw_grenade() -> bool:
	if _is_weapon_swapping() or ability_runner == null or ability_state == null:
		return false
	ability_runner.setup(
		ability_state, ability_data, movement_state, combat_audio, GRENADE_KEY_HINT
	)
	return (
		ability_runner
		. try_throw_from(
			camera,
			self,
			get_parent(),
			GRENADE_SPAWN_HEIGHT_METERS,
			[get_rid()],
			Callable(self, "get_global_position"),
		)
	)


func deploy_barrier() -> bool:
	if _is_weapon_swapping() or ability_runner == null or not player_vitals.is_alive():
		return false
	var element_type: int = DamageType.Type.MECH
	if weapon_state != null:
		element_type = weapon_state.get_active_damage_type()
	var forward: Vector3 = -global_transform.basis.z
	if camera != null:
		var flat_forward: Vector3 = -camera.global_transform.basis.z
		flat_forward.y = 0.0
		if flat_forward.length_squared() > 0.001:
			forward = flat_forward.normalized()
	var origin: Vector3 = global_position + forward * BARRIER_DEPLOY_FORWARD_METERS
	return ability_runner.try_deploy_barrier(origin, forward, get_parent(), element_type)


func _sync_barrier_element(damage_type: int, _supports_toggle: bool) -> void:
	if ability_runner != null:
		ability_runner.set_barrier_element(damage_type)


func _on_barrier_blinded(position: Vector3, radius: float) -> void:
	if not player_vitals.is_alive() or radius <= 0.0:
		return
	if global_position.distance_to(position) <= radius:
		barrier_blind_triggered.emit(BARRIER_BLIND_FLASH_SECONDS)


func _on_barrier_doppler_pulse(
	origin: Vector3, full_impulse_mps: float, full_radius_m: float, cutoff_radius_m: float
) -> void:
	if not player_vitals.is_alive():
		return
	var impulse: Vector3 = AocImpulse.compute_impulse(
		global_position, origin, full_impulse_mps, full_radius_m, cutoff_radius_m
	)
	if impulse.is_zero_approx():
		return
	velocity += impulse
	_add_camera_kick(deg_to_rad(AOC_POP_CAMERA_KICK_DEGREES))


func _on_grenade_detonated(impact_position: Vector3, hits: Array[Dictionary]) -> void:
	if combat_audio != null:
		combat_audio.play_grenade_explosion()
	for hit: Dictionary in hits:
		var hit_position: Vector3 = hit.get("hit_position", impact_position) as Vector3
		var damage: float = float(hit.get("damage", 0.0))
		var is_crit: bool = bool(hit.get("is_crit", false))
		var killed: bool = bool(hit.get("killed", false))
		var shield_broken: bool = bool(hit.get("shield_broken", false))
		var fallback_type: int = (
			ability_data.damage_type if ability_data != null else DamageType.Type.MECH
		)
		var damage_type: int = int(hit.get("damage_type", fallback_type))
		var shield_type: int = int(hit.get("shield_type", -1))
		hit_landed.emit(hit_position, damage, is_crit, killed)
		_apply_hit_vitals_feedback(shield_broken, killed, shield_type)
		_apply_aoc_knockback(hit_position, shield_type, damage_type, shield_broken)
		_spawn_damage_number(hit_position, damage, is_crit)
	_apply_barrier_splash(impact_position)


func _apply_barrier_splash(impact_position: Vector3) -> void:
	if ability_runner == null or ability_data == null:
		return
	for barrier: DeployableBarrier in ability_runner.active_barriers:
		if not is_instance_valid(barrier) or barrier.is_destroyed():
			continue
		if barrier.global_position.distance_to(impact_position) > ability_data.blast_radius:
			continue
		var barrier_hit: Dictionary = barrier.take_hit(
			ability_data.max_damage, impact_position, ability_data.damage_type, Vector3.UP
		)
		var dealt: float = float(barrier_hit.get("damage_dealt", 0.0))
		hit_landed.emit(impact_position, dealt, false, false)
		if dealt > 0.0:
			_spawn_damage_number(impact_position, dealt, false)


func _apply_aoc_knockback(
	hit_position: Vector3, shield_type: int, attack_type: int, shield_broken: bool
) -> void:
	if shield_type != DamageType.Type.DOPPLER or not player_vitals.is_alive():
		return
	var impulse: Vector3 = AocImpulse.compute_charge_nudge(
		global_position, hit_position, attack_type, shield_broken
	)
	if impulse.is_zero_approx():
		return
	velocity += impulse
	if shield_broken:
		_add_camera_kick(deg_to_rad(AOC_POP_CAMERA_KICK_DEGREES))


func advance_weapon(delta: float) -> void:
	if weapon_rig == null:
		return
	weapon_rig.combat_audio = combat_audio
	weapon_rig.advance(delta)


func _update_stick_look(delta: float) -> void:
	var raw_look: Vector2 = Vector2(
		Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"),
		Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up")
	)
	var look: Vector2 = LookMath.apply_stick_curve(raw_look, stick_deadzone)
	if weapon_rig != null:
		weapon_rig.get_zoom_access().update_stick(look.y, delta)
	if look != Vector2.ZERO:
		_last_look_was_stick = true
	var friction_scale: float = 1.0
	var tracking_delta: Vector2 = Vector2.ZERO

	if aim_assist_enabled and not _is_weapon_swapping():
		friction_scale = ShotTracer.update_aim_assist(self, delta)
		tracking_delta = _soft_tracking_delta

	if look != Vector2.ZERO:
		var look_multiplier: float = get_effective_look_multiplier() * friction_scale
		_apply_look(
			-look.x * stick_look_sensitivity * look_multiplier * delta,
			-look.y * stick_look_sensitivity * look_multiplier * delta,
		)
	if tracking_delta != Vector2.ZERO:
		var track_pitch: float = tracking_delta.y if invert_y else -tracking_delta.y
		_apply_look(tracking_delta.x, track_pitch)


func _apply_look(yaw_delta: float, pitch_delta: float) -> void:
	if invert_y:
		pitch_delta = -pitch_delta
	rotate_y(yaw_delta)
	var look_pitch: float = camera_pivot.rotation.x - _camera_kick_rad
	look_pitch = clampf(
		look_pitch + pitch_delta, deg_to_rad(-PITCH_LIMIT_DEGREES), deg_to_rad(PITCH_LIMIT_DEGREES)
	)
	camera_pivot.rotation.x = look_pitch + _camera_kick_rad
	_look_delta_accum += Vector2(rad_to_deg(yaw_delta), rad_to_deg(pitch_delta))


func _update_weapon(delta: float) -> void:
	if weapon_rig == null:
		return
	advance_weapon(delta)
	if weapon_rig.update_input(delta, input_lockout):
		fire_weapon()


func _is_camera_slot_active() -> bool:
	return weapon_rig != null and weapon_rig.is_camera_slot_active()


func _update_aim_input() -> void:
	if weapon_rig != null:
		weapon_rig.update_aim_input(ads_toggle)


func _trace_shot() -> Dictionary:
	return ShotTracer.trace(self)


func _apply_camera_kick() -> void:
	if weapon_viewmodel == null or weapon_viewmodel.data == null:
		return

	var kick_scale: float = lerpf(1.0, _ads_recoil_scale(), get_ads_blend())
	_add_camera_kick(deg_to_rad(weapon_viewmodel.data.camera_kick_deg * kick_scale))


func _add_camera_kick(amount_rad: float) -> void:
	_set_camera_kick(minf(_camera_kick_rad + amount_rad, deg_to_rad(MAX_CAMERA_KICK_DEGREES)))


func _set_camera_kick(kick_rad: float) -> void:
	var look_pitch: float = (
		camera_pivot.rotation.x - _camera_kick_rad if camera_pivot != null else 0.0
	)
	_camera_kick_rad = kick_rad
	if camera_pivot != null:
		camera_pivot.rotation.x = look_pitch + _camera_kick_rad


func _update_camera_kick(delta: float) -> void:
	var recovery_speed: float = DEFAULT_CAMERA_KICK_RECOVERY_SPEED
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		recovery_speed = weapon_viewmodel.data.camera_kick_recovery_speed

	var look_pitch: float = camera_pivot.rotation.x - _camera_kick_rad
	_camera_kick_rad *= exp(-recovery_speed * delta)
	if absf(_camera_kick_rad) < 0.00001:
		_camera_kick_rad = 0.0
	camera_pivot.rotation.x = look_pitch + _camera_kick_rad


func get_camera_kick_deg() -> float:
	return rad_to_deg(_camera_kick_rad)


func _is_weapon_swapping() -> bool:
	return loadout != null and loadout.is_swapping_weapons()


func _ads_recoil_scale() -> float:
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return clampf(weapon_viewmodel.data.ads_recoil_scale, 0.0, 1.0)
	return DEFAULT_ADS_RECOIL_SCALE
