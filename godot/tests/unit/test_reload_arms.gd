extends GutTest
## Issue #75: arms playback follows the weapon timer and mag-in stays state-owned.

const MAG_IN_FRACTION: float = 0.7
const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")


func test_reload_animation_duration_matches_weapon_reload_seconds() -> void:
	var controller: FpsController = _make_controller()
	var player_rig: PlayerRig = controller.player_rig
	var animation_player: AnimationPlayer = player_rig.get_animation_player()
	controller.weapon_state.ammo_in_mag = 0

	assert_true(controller.weapon_rig.reload_weapon())

	var reload_animation: Animation = _reload_animation(player_rig)
	assert_eq(
		animation_player.current_animation,
		AnimationLibraryLookup.resolve(animation_player, "Pistol_Reload")
	)
	assert_almost_eq(
		reload_animation.length / animation_player.speed_scale,
		controller.weapon_state.data.reload_seconds,
		0.0001,
		"Arms reload playback should match the weapon timer"
	)


func test_mag_in_key_does_not_refill_before_weapon_state_timer_expires() -> void:
	var controller: FpsController = _make_controller()
	var player_rig: PlayerRig = controller.player_rig
	var animation_player: AnimationPlayer = player_rig.get_animation_player()
	controller.weapon_state.ammo_in_mag = 0
	var refill_events: Array[int] = []
	var sound_cues: Array[StringName] = []
	controller.weapon_rig.ammo_changed.connect(
		func(current: int, _maximum: int, _reloading: bool) -> void:
			if current > 0:
				refill_events.append(current)
	)
	controller.weapon_rig.reload_sound_requested.connect(
		func(cue: StringName) -> void: sound_cues.append(cue)
	)
	controller.weapon_rig.reload_weapon()
	var reload_animation: Animation = _reload_animation(player_rig)
	var mag_in_track: int = _find_method_track(reload_animation, &"on_mag_inserted")
	assert_gte(mag_in_track, 0, "Pistol_Reload should include the mag-in method key")
	assert_eq(_count_method_keys(reload_animation, &"on_mag_inserted"), 1)
	assert_almost_eq(
		reload_animation.track_get_key_time(mag_in_track, 0),
		reload_animation.length * MAG_IN_FRACTION,
		0.0001
	)
	animation_player.advance(
		reload_animation.length * MAG_IN_FRACTION / animation_player.speed_scale + 0.01
	)
	assert_eq(controller.weapon_state.ammo_in_mag, 0, "The timer remains the refill source")
	assert_eq(refill_events.size(), 0, "The mag-in event must not refill a second time")
	assert_eq(sound_cues, [&"mag_out", &"mag_in"])

	controller.weapon_rig.advance(controller.weapon_state.data.reload_seconds)
	assert_eq(controller.weapon_state.ammo_in_mag, controller.weapon_state.data.mag_size)
	assert_eq(refill_events.size(), 1, "WeaponState timer should produce the single refill")


func test_first_person_magnum_remains_with_arms_during_reload() -> void:
	var controller: FpsController = _make_controller()
	var magnum: WeaponViewmodel = controller.weapon_rig.weapon_viewmodel
	var camera: Camera3D = controller.camera
	controller.weapon_state.ammo_in_mag = 0

	controller.weapon_rig.reload_weapon()

	assert_eq(magnum.get_parent(), camera)
	assert_true(controller.player_rig.get_animation_player().is_playing())
	assert_eq(
		controller.player_rig.get_animation_player().current_animation,
		AnimationLibraryLookup.resolve(
			controller.player_rig.get_animation_player(), "Pistol_Reload"
		)
	)


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	var magnum: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	magnum.name = "WeaponViewmodel"
	camera.add_child(magnum)
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)
	controller.weapon_rig.equip_weapon(
		preload("res://data/weapons/hand_cannon_proto.tres") as WeaponData
	)
	return controller


func _reload_animation(player_rig: PlayerRig) -> Animation:
	var player: AnimationPlayer = player_rig.get_animation_player()
	var animation_name: StringName = AnimationLibraryLookup.resolve(player, "Pistol_Reload")
	return player.get_animation(animation_name)


func _find_method_track(animation: Animation, method_name: StringName) -> int:
	for track_index: int in range(animation.get_track_count()):
		if animation.track_get_type(track_index) != Animation.TYPE_METHOD:
			continue
		for key_index: int in range(animation.track_get_key_count(track_index)):
			var key: Dictionary = animation.track_get_key_value(track_index, key_index)
			if key.get("method", &"") == method_name:
				return track_index
	return -1


func _count_method_keys(animation: Animation, method_name: StringName) -> int:
	var matching_keys: int = 0
	for track_index: int in range(animation.get_track_count()):
		if animation.track_get_type(track_index) != Animation.TYPE_METHOD:
			continue
		for key_index: int in range(animation.track_get_key_count(track_index)):
			var key: Dictionary = animation.track_get_key_value(track_index, key_index)
			if key.get("method", &"") == method_name:
				matching_keys += 1
	return matching_keys
