extends GutTest
## Issue #25 / 2.2c: Wave 2 barrier integration — controls, deployment, hitscan, pulses, HUD.

const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const TEST_DAMAGE: float = 48.0
const TEST_FIRE_RATE: float = 10.0
const TEST_RELOAD_SECONDS: float = 0.5
const EPSILON: float = 0.001

# ----- Controls ---------------------------------------------------------------


func test_deploy_barrier_action_binds_keyboard_and_gamepad() -> void:
	assert_true(InputMap.has_action(&"deploy_barrier"))
	var found_key: bool = false
	var found_pad: bool = false
	for event: InputEvent in InputMap.action_get_events(&"deploy_barrier"):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			found_key = found_key or key.keycode == KEY_F
		elif event is InputEventJoypadButton:
			var button: InputEventJoypadButton = event as InputEventJoypadButton
			found_pad = found_pad or button.button_index == JOY_BUTTON_RIGHT_SHOULDER
	assert_true(found_key, "deploy_barrier must be bound to F")
	assert_true(found_pad, "deploy_barrier must be bound to joypad RB")


func test_pause_menu_lists_deploy_barrier_control() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)

	var found_action: bool = false
	var found_keyboard: bool = false
	var found_controller: bool = false
	for node: Node in menu.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label == null:
			continue
		found_action = found_action or label.text == "Deploy Barrier"
		found_keyboard = found_keyboard or label.text == "F"
		found_controller = found_controller or label.text == "RB (R1)"
	assert_true(found_action, "Pause controls must list the Deploy Barrier action")
	assert_true(found_keyboard, "Pause controls must list the F binding")
	assert_true(found_controller, "Pause controls must list the RB (R1) binding")


# ----- Deployment -------------------------------------------------------------


func test_deploy_uses_ar_stance_element_and_spawns_ahead() -> void:
	var controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	assert_true(controller.deploy_barrier())

	var barrier: DeployableBarrier = _last_barrier(controller)
	assert_not_null(barrier)
	assert_eq(barrier.data.element_type, DamageType.Type.PHOTON)
	assert_almost_eq(barrier.global_position.y, 1.0, EPSILON)
	assert_almost_eq(
		controller.global_position.distance_to(barrier.global_position),
		FpsController.BARRIER_DEPLOY_FORWARD_METERS,
		EPSILON,
	)
	var expected_position: Vector3 = (
		controller.global_position
		- controller.global_transform.basis.z * FpsController.BARRIER_DEPLOY_FORWARD_METERS
	)
	assert_true(
		barrier.global_position.distance_to(expected_position) < EPSILON,
		"Barrier should deploy 1.1 m along the camera forward on the ground plane",
	)


func test_magnum_deploys_mech_barrier() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data(12), Vector3(0.0, 1.0, 0.0))
	assert_true(controller.deploy_barrier())

	var barrier: DeployableBarrier = _last_barrier(controller)
	assert_not_null(barrier)
	assert_eq(barrier.data.element_type, DamageType.Type.MECH)
	assert_almost_eq(barrier.current_health, 400.0, EPSILON)


# ----- Cooldown and respawn ---------------------------------------------------


func test_cooldown_gates_redeploy_and_respawn_resets_without_clearing_barriers() -> void:
	var controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	assert_true(controller.deploy_barrier())
	var first_barrier: DeployableBarrier = _last_barrier(controller)
	assert_gt(controller.ability_runner.get_barrier_cooldown_remaining(), 0.0)
	assert_false(controller.deploy_barrier(), "Cooldown must reject a second deploy")
	assert_eq(controller.ability_runner.active_barriers.size(), 1)

	controller.respawn_to_spawn()
	assert_almost_eq(controller.ability_runner.get_barrier_cooldown_remaining(), 0.0, EPSILON)
	assert_true(controller.deploy_barrier(), "Respawn must restore barrier readiness")
	var second_barrier: DeployableBarrier = _last_barrier(controller)
	assert_not_null(second_barrier)
	assert_ne(second_barrier, first_barrier)
	assert_eq(controller.ability_runner.active_barriers.size(), 2)
	assert_true(is_instance_valid(first_barrier))
	assert_true(controller.ability_runner.active_barriers.has(first_barrier))
	assert_false(first_barrier.is_destroyed())


# ----- Hitscan ----------------------------------------------------------------


func test_shot_hits_barrier_instead_of_target_with_matrix_damage() -> void:
	var controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	var target: CombatTarget = _make_aim_target(Vector3(0.0, 0.0, -6.0))
	assert_true(controller.deploy_barrier())
	var barrier: DeployableBarrier = _last_barrier(controller)
	_deploy_fully(barrier)
	assert_false(barrier.is_deploying())
	assert_true(barrier.blocks_bullets)
	await get_tree().physics_frame

	var shot: Dictionary = controller._trace_shot()
	assert_true(bool(shot.get("is_barrier", false)), "Barrier must intercept the shot")
	assert_false(bool(shot.get("target_hit", false)))
	assert_almost_eq(target.get_current_health(), 150.0, EPSILON)
	assert_almost_eq(float(shot.get("damage", 0.0)), TEST_DAMAGE * 2.0, EPSILON)
	assert_almost_eq(barrier.current_health, 160.0 - TEST_DAMAGE * 2.0, EPSILON)


func test_mech_barrier_ricochets_mech_shot_for_no_damage() -> void:
	var controller: FpsController = _make_controller(_make_weapon_data(12), Vector3(0.0, 1.0, 0.0))
	var target: CombatTarget = _make_aim_target(Vector3(0.0, 0.0, -6.0))
	assert_true(controller.deploy_barrier())
	var barrier: DeployableBarrier = _last_barrier(controller)
	_deploy_fully(barrier)
	watch_signals(barrier)
	await get_tree().physics_frame

	var shot: Dictionary = controller._trace_shot()
	assert_true(bool(shot.get("is_barrier", false)))
	assert_almost_eq(float(shot.get("damage", -1.0)), 0.0, EPSILON)
	assert_almost_eq(barrier.current_health, 400.0, EPSILON)
	assert_signal_emitted(barrier, "ricochet_occurred")
	assert_almost_eq(target.get_current_health(), 150.0, EPSILON)


# ----- Element pulses ---------------------------------------------------------


func test_doppler_deploy_complete_shoves_player_away() -> void:
	var controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	assert_true(controller.toggle_element())
	assert_eq(controller.weapon_state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_true(controller.deploy_barrier())
	var barrier: DeployableBarrier = _last_barrier(controller)
	_deploy_fully(barrier)

	var flat_velocity: Vector2 = Vector2(controller.velocity.x, controller.velocity.z)
	assert_almost_eq(flat_velocity.length(), 14.0, 0.01)
	assert_gt(controller.velocity.z, 0.0, "Shove must point away from the barrier")
	assert_almost_eq(controller.velocity.y, 0.0, EPSILON)


func test_photon_destroy_blinds_near_player_but_not_far_player() -> void:
	var near_controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	assert_true(near_controller.deploy_barrier())
	var near_barrier: DeployableBarrier = _last_barrier(near_controller)
	_deploy_fully(near_barrier)
	watch_signals(near_controller)
	near_barrier.take_damage(1000.0, DamageType.Type.PHOTON)
	assert_signal_emitted(near_controller, "barrier_blind_triggered")
	var blind_params: Array = get_signal_parameters(near_controller, "barrier_blind_triggered")
	assert_almost_eq(float(blind_params[0]), FpsController.BARRIER_BLIND_FLASH_SECONDS, EPSILON)

	var far_controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	assert_true(far_controller.deploy_barrier())
	var far_barrier: DeployableBarrier = _last_barrier(far_controller)
	_deploy_fully(far_barrier)
	far_controller.global_position = Vector3(0.0, 1.0, 20.0)
	watch_signals(far_controller)
	far_barrier.take_damage(1000.0, DamageType.Type.PHOTON)
	assert_signal_not_emitted(far_controller, "barrier_blind_triggered")


# ----- HUD --------------------------------------------------------------------


func test_stacked_hud_shows_both_abilities_and_follows_stance_element() -> void:
	var controller: FpsController = _make_controller(
		_make_element_rifle_data(), Vector3(0.0, 1.0, 0.0)
	)
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	controller.element_changed.connect(hud.on_element_changed)
	controller.barrier_changed.connect(hud.on_barrier_changed)

	var stack: AbilityStackWidget = hud.get_ability_widget() as AbilityStackWidget
	assert_not_null(stack)
	assert_true(stack.get_title_text().contains("FRAG"))
	assert_true(stack.get_barrier_title_text().contains("BARRIER"))
	assert_true(stack.get_barrier_title_text().contains("F / RB"))

	hud.on_element_changed(controller.weapon_state.get_active_damage_type(), true)
	assert_eq(stack.get_barrier_element_type(), DamageType.Type.PHOTON)
	assert_true(stack.get_barrier_tint().is_equal_approx(AbilityStackWidget.BARRIER_PHOTON_COLOR))

	assert_true(controller.toggle_element())
	assert_eq(stack.get_barrier_element_type(), DamageType.Type.DOPPLER)
	assert_true(stack.get_barrier_tint().is_equal_approx(AbilityStackWidget.BARRIER_DOPPLER_COLOR))

	assert_true(controller.deploy_barrier())
	assert_not_null(_last_barrier(controller))
	assert_eq(stack.get_barrier_status_text(), "25.0s")
	assert_false(stack.is_barrier_ready_visual())


# ----- Helpers ----------------------------------------------------------------


func _make_element_rifle_data() -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.weapon_id = &"test_element_rifle"
	data.display_name = "Test Element Rifle"
	data.damage = TEST_DAMAGE
	data.fire_rate_rps = TEST_FIRE_RATE
	data.mag_size = 30
	data.reload_seconds = TEST_RELOAD_SECONDS
	data.damage_type = DamageType.Type.PHOTON
	data.supports_element_toggle = true
	data.alt_damage_type = DamageType.Type.DOPPLER
	return data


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
	pivot.position = Vector3(0.0, 0.65, 0.0)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	add_child_autofree(controller)
	return controller


func _make_aim_target(target_position: Vector3) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.position = target_position
	add_child_autofree(target)
	target.set_process(false)
	return target


func _last_barrier(controller: FpsController) -> DeployableBarrier:
	if controller.ability_runner.active_barriers.is_empty():
		return null
	for barrier: DeployableBarrier in controller.ability_runner.active_barriers:
		autofree(barrier)
	return controller.ability_runner.active_barriers.back()


func _deploy_fully(barrier: DeployableBarrier) -> void:
	var guard: int = 0
	while barrier.is_deploying() and guard < 100:
		barrier.step_barrier(0.1)
		guard += 1
