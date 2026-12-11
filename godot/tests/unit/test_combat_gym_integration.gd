extends GutTest

const GYM_SCENE: PackedScene = preload("res://scenes/qa/combat_gym.tscn")
const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const VIEWMODEL_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const TEST_DAMAGE: float = 48.0
const TEST_RELOAD_SECONDS: float = 0.5
const TEST_FIRE_RATE: float = 10.0


func test_combat_gym_loads_targets_audio_and_fall_catch() -> void:
	var gym: Node3D = GYM_SCENE.instantiate() as Node3D
	add_child_autofree(gym)

	var targets: Array[CombatTarget] = _find_targets(gym)
	assert_eq(targets.size(), 4, "Combat gym should place four CombatTargets")
	for target_name: String in ["TargetClose", "TargetMid", "TargetLong", "TargetStrafe"]:
		assert_not_null(gym.get_node_or_null(target_name), "Missing %s" % target_name)

	var strafe: CombatTarget = gym.get_node("TargetStrafe") as CombatTarget
	assert_almost_eq(strafe.strafe_distance_override, 3.5, 0.0001)
	assert_almost_eq(strafe.strafe_speed_override, 1.8, 0.0001)

	var player: FpsController = gym.get_node("Player") as FpsController
	assert_not_null(player)
	assert_not_null(
		player.get_node_or_null("CombatAudio") as CombatAudio,
		"Player should own a CombatAudio child",
	)

	var fall_catch: FallCatchZone = gym.get_node_or_null("FallCatchPlane") as FallCatchZone
	assert_not_null(fall_catch, "Combat gym should include the FallCatchPlane")
	assert_almost_eq(fall_catch.global_position.y, -4.0, 0.0001)
	var shape_node: CollisionShape3D = (
		fall_catch.get_node_or_null("CollisionShape3D") as CollisionShape3D
	)
	assert_not_null(shape_node)
	var box: BoxShape3D = shape_node.shape as BoxShape3D
	assert_not_null(box)
	assert_eq(box.size, Vector3(140.0, 1.0, 140.0))


func test_low_ammo_sync_drives_viewmodel_and_clears_on_reload() -> void:
	const MAG_SIZE: int = 10
	var controller: FpsController = _make_controller_with_viewmodel(_make_weapon_data(MAG_SIZE))
	var viewmodel: WeaponViewmodel = controller.weapon_viewmodel
	assert_not_null(viewmodel, "Controller should resolve the viewmodel child")
	assert_false(viewmodel.is_low_ammo())

	for shot_index: int in range(8):
		controller.weapon_state.cooldown_remaining = 0.0
		assert_true(controller.fire_weapon(), "Shot %d should fire" % shot_index)

	assert_eq(controller.weapon_state.ammo_in_mag, 2)
	assert_true(controller.weapon_state.is_low_ammo())
	assert_true(viewmodel.is_low_ammo(), "Viewmodel should mirror <=20% ammo")

	assert_true(controller.reload_weapon())
	controller.advance_weapon(TEST_RELOAD_SECONDS)
	assert_false(controller.weapon_state.is_reloading)
	assert_eq(controller.weapon_state.ammo_in_mag, MAG_SIZE)
	assert_false(viewmodel.is_low_ammo(), "Reload should restore nominal ammo state")


func test_auto_reload_triggers_after_empty_delay() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data(1))

	assert_true(controller.fire_weapon())
	assert_eq(controller.weapon_state.ammo_in_mag, 0)
	assert_true(controller.weapon_state.auto_reload_pending)
	assert_false(controller.weapon_state.is_reloading)

	controller.advance_weapon(WeaponState.AUTO_RELOAD_DELAY_SECONDS - 0.01)
	assert_false(controller.weapon_state.is_reloading)
	assert_true(controller.weapon_state.auto_reload_pending)

	controller.advance_weapon(0.02)
	assert_true(controller.weapon_state.is_reloading)
	assert_false(controller.weapon_state.auto_reload_pending)

	controller.advance_weapon(TEST_RELOAD_SECONDS)
	assert_false(controller.weapon_state.is_reloading)
	assert_eq(controller.weapon_state.ammo_in_mag, 1)


func test_hitbox_take_hit_reports_damage_crit_and_kill() -> void:
	var target: CombatTarget = _make_target()
	var head: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone

	var first: Dictionary = head.take_hit(TEST_DAMAGE)
	assert_true(bool(first["accepted"]))
	assert_true(bool(first["is_crit"]))
	assert_eq(float(first["damage"]), 72.0)
	assert_false(bool(first["killed"]))

	var second: Dictionary = head.take_hit(TEST_DAMAGE)
	assert_false(bool(second["killed"]))
	var third: Dictionary = head.take_hit(TEST_DAMAGE)
	assert_true(bool(third["killed"]))
	assert_false(target.is_alive())


func test_target_death_hides_visual_root_and_respawn_restores_it() -> void:
	var target: CombatTarget = _make_target()
	var visual_root: Node3D = target.get_node("VisualRoot") as Node3D
	assert_true(visual_root.visible)

	target.apply_hit(500.0, false, 1.0)
	assert_false(target.is_alive())
	assert_false(visual_root.visible, "Eliminated target should hide its visual root")

	target.step_target(2.0)
	assert_true(target.is_alive())
	assert_true(visual_root.visible, "Respawned target should show its visual root")


func test_combat_hud_hit_landed_styles_body_crit_and_kill() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_hit_landed(Vector3.ZERO, 48.0, false, false)
	assert_true(hud.is_hitmarker_visible())
	assert_true(hud.get_hitmarker_color().is_equal_approx(CombatHud.HITMARKER_BODY_COLOR))
	assert_eq(hud.get_hitmarker_font_size(), CombatHud.HITMARKER_BODY_FONT_SIZE)

	hud.on_hit_landed(Vector3.ZERO, 72.0, true, false)
	assert_true(hud.get_hitmarker_color().is_equal_approx(CombatHud.HITMARKER_CRIT_COLOR))
	assert_eq(hud.get_hitmarker_font_size(), CombatHud.HITMARKER_CRIT_FONT_SIZE)

	hud.on_hit_landed(Vector3.ZERO, 72.0, true, true)
	assert_true(hud.get_hitmarker_color().is_equal_approx(CombatHud.HITMARKER_KILL_COLOR))
	assert_eq(hud.get_hitmarker_font_size(), CombatHud.HITMARKER_KILL_FONT_SIZE)


func test_combat_hud_tints_low_ammo_red_unless_reloading() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_ammo_changed(2, 12, false)
	assert_true(hud.get_ammo_color().is_equal_approx(CombatHud.LOW_AMMO_TINT))
	hud.on_ammo_changed(3, 12, false)
	assert_true(hud.get_ammo_color().is_equal_approx(Color.WHITE))
	hud.on_ammo_changed(0, 12, true)
	assert_true(hud.get_ammo_color().is_equal_approx(Color.WHITE))


func test_damage_number_setup_motion_fade_and_cleanup() -> void:
	var number: DamageNumber3D = DamageNumber3D.new()
	add_child(number)
	number.setup(48.0, false)

	var label: Label3D = number.get_label()
	assert_not_null(label)
	assert_eq(label.text, "48")
	assert_true(label.modulate.is_equal_approx(DamageNumber3D.BODY_COLOR))
	assert_eq(label.font_size, DamageNumber3D.BODY_FONT_SIZE)
	assert_eq(label.billboard, BaseMaterial3D.BILLBOARD_ENABLED)
	assert_true(label.no_depth_test)
	assert_false(label.fixed_size)
	assert_almost_eq(label.pixel_size, 0.005, 0.00001)

	number.setup(72.0, true)
	assert_eq(label.text, "72")
	assert_true(label.modulate.is_equal_approx(DamageNumber3D.CRIT_COLOR))
	assert_eq(label.font_size, DamageNumber3D.CRIT_FONT_SIZE)
	assert_true(number.is_crit())

	number.setup(48.0, false)
	var start_y: float = number.position.y
	number.step_visual(0.1)
	assert_almost_eq(
		number.position.y - start_y,
		DamageNumber3D.RISE_SPEED_MPS * 0.1,
		0.0001,
		"Damage number should drift upward",
	)
	# Alpha stays opaque during the hold region (0.0 .. HOLD_END_SECONDS).
	assert_eq(label.modulate.a, 1.0, "Alpha stays 1.0 during hold region")

	# Step past hold region into fade.
	number.step_visual(0.15)
	assert_lt(label.modulate.a, 1.0, "Damage number should fade after hold region")

	# Finish the remaining lifetime.
	var remaining: float = DamageNumber3D.LIFETIME_SECONDS - 0.25
	if remaining > 0.0:
		number.step_visual(remaining)
	assert_true(number.is_queued_for_deletion(), "Expired damage number should queue_free")
	number.free()


func test_controller_spawns_damage_number_at_hit_offset() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data(12), Vector3(0.0, 1.0, 6.0))
	controller._spawn_damage_number(Vector3(1.0, 2.0, 3.0), 48.0, false)

	var number: DamageNumber3D = _find_damage_number(get_tree().root)
	assert_not_null(number, "Controller should spawn a DamageNumber3D into the world")
	if number != null:
		assert_true(
			number.global_position.is_equal_approx(Vector3(1.0, 2.15, 3.0)),
			"Damage number should spawn at hit_position + 0.15m",
		)
		number.free()


func test_respawn_to_spawn_resets_transform_and_velocity() -> void:
	var spawn_position: Vector3 = Vector3(0.0, 1.0, 6.0)
	var controller: FpsController = _make_controller(_make_weapon_data(12), spawn_position)
	var spawn_transform: Transform3D = controller.global_transform

	controller.global_position = Vector3(5.0, 10.0, -3.0)
	controller.velocity = Vector3(3.0, -4.0, 2.0)
	controller._camera_kick_rad = 0.2
	controller.respawn_to_spawn()

	assert_true(controller.global_transform.is_equal_approx(spawn_transform))
	assert_eq(controller.velocity, Vector3.ZERO)
	assert_almost_eq(controller._camera_kick_rad, 0.0, 0.0001)


func test_falling_below_failsafe_y_respawns_player() -> void:
	var spawn_position: Vector3 = Vector3(0.0, 1.0, 6.0)
	var controller: FpsController = _make_controller(_make_weapon_data(12), spawn_position)

	controller.global_position = Vector3(0.0, FpsController.FALL_RESPAWN_Y - 1.0, 0.0)
	controller.velocity = Vector3(1.0, -5.0, 0.0)
	controller._physics_process(0.016)

	assert_true(
		controller.global_position.is_equal_approx(spawn_position),
		"Falling below FALL_RESPAWN_Y should reset the player to spawn",
	)
	assert_eq(controller.velocity, Vector3.ZERO)


func test_fall_catch_zone_respawns_entering_player() -> void:
	var spawn_position: Vector3 = Vector3(0.0, 1.0, 6.0)
	var controller: FpsController = _make_controller(_make_weapon_data(12), spawn_position)
	controller.global_position = Vector3(20.0, -3.0, 20.0)

	var zone: FallCatchZone = FallCatchZone.new()
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(10.0, 1.0, 10.0)
	shape_node.shape = box
	zone.add_child(shape_node)
	add_child_autofree(zone)
	watch_signals(zone)

	zone.body_entered.emit(controller)

	assert_signal_emitted(zone, "player_fell")
	assert_true(controller.global_position.is_equal_approx(spawn_position))
	assert_eq(controller.velocity, Vector3.ZERO)


func test_three_slot_weapon_switching_preserves_ammo_and_gates_fire() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data(12))
	assert_not_null(controller.loadout)
	assert_eq(controller.loadout.get_slot_count(), 3)
	assert_eq(controller.weapon_data.weapon_id, &"test_hand_cannon")

	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon())
	assert_eq(controller.weapon_state.ammo_in_mag, 11)

	assert_true(controller.switch_weapon(1))
	assert_true(controller.loadout.is_swapping_weapons())
	assert_false(controller.fire_weapon(), "Swap must gate firing")
	assert_eq(controller.weapon_data.weapon_id, &"auto_rifle_proto")
	assert_eq(controller.weapon_state.ammo_in_mag, 32)
	assert_eq(controller.loadout.get_slot_state(0).ammo_in_mag, 11)

	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_false(controller.loadout.is_swapping_weapons())
	assert_true(controller.switch_weapon(0))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_eq(controller.weapon_state.ammo_in_mag, 11, "Hand cannon ammo must survive holstering")
	assert_true(controller.cycle_weapon())
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_eq(controller.loadout.get_active_index(), 1)
	assert_true(controller.cycle_weapon())
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_eq(controller.loadout.get_active_index(), 2)
	assert_true(controller.cycle_weapon())
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_eq(controller.loadout.get_active_index(), 0)


func test_hitbox_aim_points_use_collision_shape_centers() -> void:
	var target: CombatTarget = _make_target()
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	var head: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone

	assert_true(body.is_in_group("combat_hitbox"))
	assert_true(head.is_in_group("combat_hitbox"))
	assert_true(body.is_active())
	assert_true(head.is_active())
	assert_almost_eq(body.get_aim_point().y, 0.7, 0.0001)
	assert_almost_eq(head.get_aim_point().y, 1.69, 0.05, "Crit zone sits on the visible head")


func test_bullet_magnetism_hits_nearby_target_and_respects_walls_and_toggle() -> void:
	var controller: FpsController = _make_controller(
		_make_weapon_data(12),
		Vector3(0.0, 1.0, 0.0),
	)
	var target: CombatTarget = _make_aim_target(Vector3(0.3, 0.0, -20.0))
	await get_tree().physics_frame

	var shot: Dictionary = controller._trace_shot()
	assert_true(bool(shot.get("target_hit", false)), "Magnetism should redirect the shot")
	assert_lt(target.get_current_health(), 150.0)

	var wall_controller: FpsController = _make_controller(
		_make_weapon_data(12),
		Vector3(0.0, 1.0, 0.0),
	)
	var wall_target: CombatTarget = _make_aim_target(Vector3(0.5, 0.0, -20.0))
	_make_wall(Vector3(0.0, 1.0, -5.0))
	await get_tree().physics_frame

	var wall_shot: Dictionary = wall_controller._trace_shot()
	assert_false(bool(wall_shot.get("target_hit", false)), "Walls must block magnetism")
	assert_eq(wall_target.get_current_health(), 150.0)

	var disabled_controller: FpsController = _make_controller(
		_make_weapon_data(12),
		Vector3(0.0, 1.0, 0.0),
	)
	disabled_controller.aim_assist_enabled = false
	var disabled_target: CombatTarget = _make_aim_target(Vector3(0.5, 0.0, -20.0))
	await get_tree().physics_frame

	var disabled_shot: Dictionary = disabled_controller._trace_shot()
	assert_false(
		bool(disabled_shot.get("target_hit", false)),
		"Disabled aim assist must not redirect shots",
	)
	assert_eq(disabled_target.get_current_health(), 150.0)


func test_combat_hud_loadout_text_shows_active_and_holstered() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_loadout_changed(1, "Prototype Auto Rifle", "Prototype Hand Cannon", 12, 12)
	assert_eq(hud.get_active_weapon_text(), "Prototype Auto Rifle")
	assert_eq(hud.get_holstered_text(), "Prototype Hand Cannon  12 / 12")
	assert_eq(hud.get_holstered_ammo_text(), "12 / 12")


func _make_target() -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	add_child_autofree(target)
	target.set_process(false)
	return target


func _make_aim_target(target_position: Vector3) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.position = target_position
	add_child_autofree(target)
	target.set_process(false)
	return target


func _make_wall(wall_position: Vector3) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.position = wall_position
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 1.0)
	shape_node.shape = box
	wall.add_child(shape_node)
	add_child_autofree(wall)


func _find_targets(root: Node) -> Array[CombatTarget]:
	var targets: Array[CombatTarget] = []
	for node: Node in root.find_children("*", "", true, false):
		if node is CombatTarget:
			targets.append(node as CombatTarget)
	return targets


func _find_damage_number(root: Node) -> DamageNumber3D:
	for node: Node in root.find_children("*", "", true, false):
		if node is DamageNumber3D:
			return node as DamageNumber3D
	return null


func _make_weapon_data(mag_size: int) -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.weapon_id = &"test_hand_cannon"
	data.display_name = "Test Hand Cannon"
	data.damage = TEST_DAMAGE
	data.fire_rate_rps = TEST_FIRE_RATE
	data.mag_size = mag_size
	data.reload_seconds = TEST_RELOAD_SECONDS
	return data


func _make_controller(data: WeaponData, spawn_position: Vector3 = Vector3.ZERO) -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = data
	controller.position = spawn_position
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	add_child_autofree(controller)
	return controller


func _make_controller_with_viewmodel(data: WeaponData) -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = data
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)

	var viewmodel: WeaponViewmodel = VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	viewmodel.name = "WeaponViewmodel"
	camera.add_child(viewmodel)
	controller.add_child(pivot)

	add_child_autofree(controller)
	viewmodel.set_process(false)
	return controller
