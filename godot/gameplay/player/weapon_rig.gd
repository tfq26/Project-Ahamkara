class_name WeaponRig
extends Node
## Owns weapon slots, firing cadence, reload, ADS, swap, element toggle, and
## viewmodel presentation for FpsController. Call Down from the controller;
## typed signals report weapon events upward.

signal ammo_changed(current: int, max_ammo: int, is_reloading: bool)
signal shot_fired(hit: bool)
signal bloom_changed(pixels: float)
signal loadout_changed(
	active_index: int,
	active_name: String,
	holstered_name: String,
	holstered_ammo: int,
	holstered_max: int,
)
signal element_changed(damage_type: int, supports_toggle: bool)
signal reload_started
signal reload_sound_requested(cue: StringName)
signal ads_changed(ads_blend: float, is_aiming: bool)
signal reticle_updated(
	weapon_style: int,
	target_hovered: bool,
	is_sprinting: bool,
	is_reloading: bool,
	movement_spread: float,
)
signal impact_resolved(shot: Dictionary)
signal shot_presented
signal weapon_refs_changed
signal weapon_hud_changed(visible: bool)
signal camera_snapshot_requested
signal camera_recording_started
signal camera_recording_stopped

const DEFAULT_ADS_BLEND_SPEED: float = 14.0
const DEFAULT_ADS_FOV_ZOOM_FACTOR: float = 1.35
const DEFAULT_ADS_RECOIL_SCALE: float = 0.6
const ELEMENT_TOGGLE_HOLD_SECONDS: float = 0.35
const RETICLE_MOVE_SPREAD_MAX: float = 8.0
const RETICLE_AIRBORNE_SPREAD: float = 6.0
const SNIPER_DATA: WeaponData = preload("res://data/weapons/sniper_proto.tres")
const SNIPER_VIEWMODEL_DATA: ViewmodelData = preload("res://data/weapons/sniper_viewmodel.tres")
const SNIPER_VIEWMODEL_SCENE: PackedScene = preload("res://scenes/weapons/sniper_viewmodel.tscn")

var loadout: WeaponLoadout
var weapon_state: WeaponState
var weapon_data: WeaponData
var secondary_weapon_data: WeaponData
var movement_state: MovementState
var combat_audio: CombatAudio
var camera: Camera3D
var weapon_viewmodel: WeaponViewmodel
var auto_rifle_viewmodel: WeaponViewmodel
var sniper_viewmodel: WeaponViewmodel
var camera_gun: CameraGun
var camera_weapon_data: WeaponData
var camera_slot_selected: bool = false
var is_aiming: bool = false
var ads_blend: float = 0.0
var base_fov_degrees: float = 90.0

var _sniper_zoom: SniperZoom = SniperZoom.new()
var _slot_viewmodels: Array[WeaponViewmodel] = []
var _last_ammo: int = -1
var _last_is_reloading: bool = false
var _reload_hold_seconds: float = 0.0
var _reload_hold_active: bool = false
var _shot_was_low_ammo: bool = false
var _shot_is_automatic: bool = false
var _shot_active_type: int = DamageType.Type.MECH
var _reported_weapon_viewmodel: WeaponViewmodel
var _impacts: BulletImpact


func _ready() -> void:
	_impacts = preload("res://scenes/effects/bullet_impact.tscn").instantiate() as BulletImpact
	add_child(_impacts)


func setup(
	p_loadout_data: Array[WeaponData],
	p_movement_state: MovementState,
	p_combat_audio: CombatAudio,
	p_camera: Camera3D,
	p_magnum_viewmodel: WeaponViewmodel,
	p_auto_rifle_viewmodel: WeaponViewmodel,
	p_base_fov_degrees: float,
	p_camera_gun_data: WeaponData = preload("res://data/weapons/camera_gun.tres"),
) -> void:
	weapon_data = p_loadout_data[0]
	secondary_weapon_data = p_loadout_data[1]
	movement_state = p_movement_state
	combat_audio = p_combat_audio
	camera = p_camera
	weapon_viewmodel = p_magnum_viewmodel
	auto_rifle_viewmodel = p_auto_rifle_viewmodel
	base_fov_degrees = p_base_fov_degrees
	camera_weapon_data = p_camera_gun_data
	loadout = WeaponLoadout.new(p_loadout_data)
	camera_gun = CameraGun.new()
	camera_gun.name = "CameraGun"
	add_child(camera_gun)
	camera_gun.snapshot_requested.connect(camera_snapshot_requested.emit)
	camera_gun.recording_started.connect(camera_recording_started.emit)
	camera_gun.recording_stopped.connect(camera_recording_stopped.emit)
	weapon_state = loadout.get_active_state()
	if weapon_state != null:
		weapon_data = weapon_state.data
	_sniper_zoom.zoom_changed.connect(_on_zoom_changed)
	_configure_sniper_zoom()
	_setup_slot_viewmodels()
	_sync_ammo(true)
	_emit_loadout_changed()
	_emit_element_changed()
	_emit_weapon_refs_changed_if_needed()


func set_base_fov(fov_degrees: float) -> void:
	base_fov_degrees = fov_degrees
	_update_ads_fov()


func reset_ads() -> void:
	is_aiming = false
	ads_blend = 0.0
	_sniper_zoom.set_aiming(false)
	_update_ads_fov()
	if weapon_viewmodel != null:
		weapon_viewmodel.set_aiming(false)
	ads_changed.emit(ads_blend, is_aiming)


func set_aiming(aiming: bool) -> void:
	if aiming and (_is_reloading() or _is_swapping()):
		return
	is_aiming = aiming
	_sniper_zoom.set_aiming(is_aiming)


func _toggle_aiming() -> void:
	if _is_reloading() or _is_swapping():
		return
	is_aiming = not is_aiming
	_sniper_zoom.set_aiming(is_aiming)


func advance_ads(delta: float) -> void:
	var was_aiming: bool = is_aiming
	var previous_blend: float = ads_blend
	if _is_reloading() or _is_swapping():
		is_aiming = false
	_sniper_zoom.set_aiming(is_aiming)

	var target_blend: float = 1.0 if is_aiming else 0.0
	ads_blend = clampf(
		_damp(ads_blend, target_blend, _ads_blend_speed(), maxf(delta, 0.0)), 0.0, 1.0
	)
	if absf(ads_blend - target_blend) < 0.0001:
		ads_blend = target_blend
	_update_ads_fov()

	if weapon_viewmodel != null:
		weapon_viewmodel.set_aiming(is_aiming and not _is_reloading() and not _is_swapping())

	if was_aiming != is_aiming or not is_equal_approx(previous_blend, ads_blend):
		ads_changed.emit(ads_blend, is_aiming)


func update_aim_input(ads_toggle: bool) -> void:
	if _is_reloading() or _is_swapping():
		set_aiming(false)
		return
	var was_aiming: bool = is_aiming
	if ads_toggle:
		if Input.is_action_just_pressed("aim"):
			_toggle_aiming()
	else:
		set_aiming(Input.is_action_pressed("aim"))
	if is_aiming and not was_aiming and movement_state != null:
		movement_state.cancel_sprint()


func advance(delta: float) -> void:
	if camera_slot_selected:
		if weapon_state != null:
			weapon_state.tick(delta)
			_sync_ammo()
		return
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


func update_input(delta: float, lockout: InputLockout) -> bool:
	_handle_slot_input()
	if is_camera_slot_active():
		if camera_gun != null:
			(
				camera_gun
				. update_input(
					Input.is_action_pressed("camera_snapshot"),
					Input.is_action_pressed("fire") or Input.is_action_pressed("camera_record"),
				)
			)
		return false
	if lockout != null:
		_update_reload_input(delta, lockout)
	if lockout != null and lockout.suppress_fire_until_release:
		lockout.tick_fire(Input.is_action_pressed("fire"))
		return false
	if _is_swapping():
		return false
	if weapon_data != null and weapon_data.is_automatic:
		return Input.is_action_pressed("fire")
	return Input.is_action_just_pressed("fire")


func is_camera_slot_active() -> bool:
	return camera_slot_selected


func _handle_slot_input() -> void:
	if Input.is_action_just_pressed("weapon_slot_1"):
		switch_weapon(0)
	elif Input.is_action_just_pressed("weapon_slot_2"):
		switch_weapon(1)
	elif Input.is_action_just_pressed("weapon_slot_3"):
		_select_loadout_slot(2)
	elif Input.is_action_just_pressed("weapon_slot_4"):
		_select_camera_slot()
	elif Input.is_action_just_pressed("weapon_swap"):
		cycle_weapon()


func _update_reload_input(delta: float, lockout: InputLockout) -> void:
	var supports_toggle: bool = (
		weapon_state != null
		and weapon_state.data != null
		and weapon_state.data.supports_element_toggle
	)
	if not supports_toggle:
		_reset_reload_hold(lockout)
		if Input.is_action_just_pressed("reload"):
			reload_weapon()
		return

	if Input.is_action_pressed("reload"):
		if not _reload_hold_active:
			_reload_hold_active = true
			_reload_hold_seconds = 0.0
			lockout.reset_element_toggle()
		if lockout.is_element_toggle_consumed():
			return
		_reload_hold_seconds += maxf(delta, 0.0)
		if _reload_hold_seconds >= ELEMENT_TOGGLE_HOLD_SECONDS:
			toggle_element()
			lockout.consume_element_toggle()
		return

	if _reload_hold_active:
		var should_reload: bool = not lockout.is_element_toggle_consumed()
		_reset_reload_hold(lockout)
		if should_reload:
			reload_weapon()


func try_begin_fire(fire_blocked: bool) -> bool:
	if fire_blocked or _is_swapping() or weapon_data == null or not weapon_data.can_fire:
		return false
	if movement_state != null:
		movement_state.cancel_sprint()
	if weapon_state == null or not weapon_state.try_fire():
		return false

	_shot_was_low_ammo = weapon_state.is_low_ammo()
	_shot_is_automatic = weapon_data != null and weapon_data.is_automatic
	_shot_active_type = weapon_state.get_active_damage_type()
	return true


func complete_fire(shot: Dictionary) -> void:
	var hit: bool = bool(shot.get("hit", false))
	var end_point: Vector3 = shot.get("end_point", Vector3.INF) as Vector3
	shot_fired.emit(hit)
	if combat_audio != null:
		if _shot_is_automatic:
			if _shot_active_type == DamageType.Type.DOPPLER:
				combat_audio.play_doppler_ar_shot(_shot_was_low_ammo)
			else:
				combat_audio.play_auto_rifle_shot(_shot_was_low_ammo)
		else:
			combat_audio.play_shot(_shot_was_low_ammo)
	var bloom_pixels: float = 5.0 if _shot_is_automatic else 8.0
	if weapon_state != null:
		bloom_pixels *= weapon_state.get_effective_spread_scale()
	bloom_changed.emit(bloom_pixels)
	if _impacts != null:
		_impacts.spawn(shot, _shot_active_type)
	impact_resolved.emit(shot)
	if weapon_viewmodel != null:
		weapon_viewmodel.trigger_shot(end_point)
		shot_presented.emit()
	_sync_ammo()


func switch_weapon(slot_index: int) -> bool:
	if slot_index == 2:
		return _select_camera_slot()
	return _select_loadout_slot(slot_index)


func _select_loadout_slot(slot_index: int) -> bool:
	if camera_slot_selected:
		return _switch_from_camera_slot(slot_index)
	if loadout == null or not loadout.start_swap(slot_index):
		return false
	_on_swap_started()
	return true


func _select_camera_slot() -> bool:
	if camera_slot_selected or camera_weapon_data == null:
		return false
	camera_slot_selected = true
	weapon_data = camera_weapon_data
	if weapon_viewmodel != null:
		weapon_viewmodel.visible = false
	weapon_viewmodel = null
	is_aiming = false
	_update_ads_fov()
	weapon_hud_changed.emit(false)
	return true


func _switch_from_camera_slot(slot_index: int) -> bool:
	camera_slot_selected = false
	if loadout != null and slot_index != loadout.get_active_index():
		if not loadout.start_swap(slot_index):
			camera_slot_selected = true
			weapon_data = camera_weapon_data
			return false
		_on_swap_started()
		return true
	weapon_data = weapon_state.data if weapon_state != null else null
	_apply_active_viewmodel()
	weapon_hud_changed.emit(weapon_data != null and weapon_data.has_weapon_hud)
	return true


func cycle_weapon() -> bool:
	if loadout == null or not loadout.cycle_weapon():
		return false
	_on_swap_started()
	return true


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
	_emit_weapon_refs_changed_if_needed()
	_sync_ammo(true)
	_emit_loadout_changed()
	_emit_element_changed()


func reload_weapon() -> bool:
	if weapon_state == null:
		return false

	var started: bool = weapon_state.start_reload()
	if started:
		if movement_state != null:
			movement_state.cancel_sprint()
		is_aiming = false
		_sync_ammo()
		reload_started.emit()
	return started


func on_mag_inserted() -> void:
	# WeaponState's reload timer owns the refill; this event only refreshes its UI.
	_sync_ammo()


func play_reload_sound(cue: StringName) -> void:
	reload_sound_requested.emit(cue)


func toggle_element() -> bool:
	if _is_reloading() or _is_swapping() or weapon_state == null:
		return false
	if not weapon_state.toggle_element():
		return false

	if movement_state != null:
		movement_state.cancel_sprint()
	var active_type: int = weapon_state.get_active_damage_type()
	if combat_audio != null:
		combat_audio.play_element_toggle(weapon_state.is_alt_element_active())
	if weapon_viewmodel != null and weapon_viewmodel.element_visuals != null:
		weapon_viewmodel.element_visuals.set_element_mode(active_type)
	_emit_element_changed()
	return true


func _is_swapping() -> bool:
	return loadout != null and loadout.is_swapping_weapons()


func _is_reloading() -> bool:
	return weapon_state != null and weapon_state.is_reloading


func update_presentation(
	look_delta: Vector2,
	horizontal_speed: float,
	walk_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	target_hovered: bool,
) -> void:
	var speed_ratio: float = clampf(horizontal_speed / maxf(walk_speed, 0.001), 0.0, 1.0)
	if weapon_viewmodel != null:
		weapon_viewmodel.set_motion_input(look_delta, speed_ratio, is_grounded)
		weapon_viewmodel.set_sprinting(is_sprinting)
	var weapon_style: int = -1 if camera_slot_selected else 0
	if not camera_slot_selected and weapon_data != null and weapon_data.is_automatic:
		weapon_style = 1
	var reference_speed: float = maxf(walk_speed * MovementState.SPRINT_MULTIPLIER, 0.001)
	var spread: float = (
		clampf(horizontal_speed / reference_speed, 0.0, 1.0) * RETICLE_MOVE_SPREAD_MAX
	)
	if not is_grounded:
		spread += RETICLE_AIRBORNE_SPREAD
	reticle_updated.emit(weapon_style, target_hovered, is_sprinting, _is_reloading(), spread)


func _setup_slot_viewmodels() -> void:
	if weapon_viewmodel != null:
		weapon_viewmodel.data = preload("res://data/weapons/magnum_viewmodel.tres")
	if auto_rifle_viewmodel != null:
		auto_rifle_viewmodel.data = preload("res://data/weapons/auto_rifle_viewmodel.tres")
	sniper_viewmodel = SNIPER_VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	sniper_viewmodel.name = "SniperViewmodel"
	sniper_viewmodel.data = SNIPER_VIEWMODEL_DATA
	if camera != null:
		camera.add_child(sniper_viewmodel)
	_slot_viewmodels = [weapon_viewmodel, auto_rifle_viewmodel, sniper_viewmodel]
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
	_configure_sniper_zoom()
	_apply_active_viewmodel()
	_emit_weapon_refs_changed_if_needed()


func _emit_weapon_refs_changed_if_needed() -> void:
	if weapon_viewmodel == _reported_weapon_viewmodel:
		return
	_reported_weapon_viewmodel = weapon_viewmodel
	weapon_refs_changed.emit()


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


func _emit_element_changed() -> void:
	if weapon_state == null:
		return
	var supports_toggle: bool = (
		weapon_state.data != null and weapon_state.data.supports_element_toggle
	)
	element_changed.emit(weapon_state.get_active_damage_type(), supports_toggle)


func _on_swap_started() -> void:
	_sync_active_weapon_refs()
	is_aiming = false
	_sniper_zoom.set_aiming(false)
	if weapon_viewmodel != null:
		weapon_viewmodel.set_swapping(true)
		weapon_viewmodel.set_aiming(false)
	_sync_ammo(true)
	_emit_loadout_changed()
	_emit_element_changed()
	weapon_hud_changed.emit(weapon_data != null and weapon_data.has_weapon_hud)


func _on_swap_finished() -> void:
	_configure_sniper_zoom()
	if weapon_viewmodel != null:
		weapon_viewmodel.set_swapping(false)
	_sync_ammo(true)
	_emit_loadout_changed()


func _reset_reload_hold(lockout: InputLockout) -> void:
	_reload_hold_seconds = 0.0
	_reload_hold_active = false
	lockout.reset_element_toggle()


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


func _ads_blend_speed() -> float:
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return maxf(weapon_viewmodel.data.ads_blend_speed, 0.001)
	return DEFAULT_ADS_BLEND_SPEED


func _ads_fov_zoom_factor() -> float:
	if _sniper_zoom.max_zoom > _sniper_zoom.min_zoom:
		return _sniper_zoom.get_zoom()
	if weapon_viewmodel != null and weapon_viewmodel.data != null:
		return maxf(weapon_viewmodel.data.ads_fov_zoom_factor, 1.0)
	return DEFAULT_ADS_FOV_ZOOM_FACTOR


func _update_ads_fov() -> void:
	if camera == null:
		return
	var zoomed_fov: float = base_fov_degrees / _ads_fov_zoom_factor()
	camera.fov = lerpf(base_fov_degrees, zoomed_fov, ads_blend)


func get_zoom_access() -> SniperZoom:
	return _sniper_zoom


func _configure_sniper_zoom() -> void:
	_sniper_zoom.configure(weapon_data)
	_sniper_zoom.set_aiming(is_aiming)
	_update_ads_fov()


func _on_zoom_changed(_level: float) -> void:
	_update_ads_fov()


static func _damp(current: float, target: float, speed: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-speed * delta))
