extends GutTest
## Issue #23 / 2.2a: FpsController decomposition into WeaponRig, AbilityRunner & InputLockout.
## Every pre-existing test passes unmodified; this suite pins the new component wiring.

const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")


func test_controller_builds_components_at_ready() -> void:
	var controller: FpsController = _make_controller()
	assert_not_null(controller.weapon_rig)
	assert_not_null(controller.ability_runner)
	assert_not_null(controller.input_lockout)
	assert_is(controller.get_node("WeaponRig"), WeaponRig)
	assert_is(controller.get_node("AbilityRunner"), AbilityRunner)
	assert_eq(controller.weapon_state, controller.weapon_rig.weapon_state)
	assert_eq(controller.loadout, controller.weapon_rig.loadout)


func test_fire_routes_through_weapon_rig_re_emits_signals() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)

	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon())
	assert_signal_emitted(controller, "shot_fired")
	assert_signal_emitted_with_parameters(controller, "shot_bloom_added", [8.0])


func test_element_toggle_routes_through_weapon_rig() -> void:
	var controller: FpsController = _make_controller()
	controller.equip_weapon(AUTO_RIFLE_DATA)
	watch_signals(controller)

	assert_eq(controller.weapon_state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_true(controller.toggle_element())
	assert_eq(controller.weapon_rig.weapon_state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_signal_emitted_with_parameters(
		controller, "element_changed", [DamageType.Type.DOPPLER, true]
	)


func test_grenade_routes_through_ability_runner() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)

	assert_eq(controller.ability_state, controller.ability_runner.ability_state)
	assert_true(controller.ability_state.is_ready())
	assert_true(controller.throw_grenade())
	assert_false(controller.ability_state.is_ready(), "Throw must arm the cooldown")
	assert_signal_emitted(controller, "ability_changed")
	assert_false(controller.throw_grenade(), "Cooldown must reject a second grenade")

	var grenade: GrenadeProjectile = _find_grenade(get_tree().root)
	assert_not_null(grenade, "Throw should spawn a GrenadeProjectile into the world")
	if grenade != null:
		grenade.free()


func test_input_lockout_resume_guard_suppresses_fire_until_release() -> void:
	var controller: FpsController = _make_controller()
	controller.on_resumed_from_pause()
	assert_true(controller.is_fire_suppressed())
	assert_true(controller.input_lockout.suppress_fire_until_release)

	Input.action_press("fire")
	assert_false(controller.fire_weapon(), "Resume guard must block held fire")
	controller._update_weapon(0.016)
	assert_true(controller.is_fire_suppressed(), "Guard holds while fire stays pressed")

	Input.action_release("fire")
	controller._update_weapon(0.016)
	assert_false(controller.is_fire_suppressed())
	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon(), "Firing resumes after release")


func test_input_lockout_toggle_consumption_is_one_shot() -> void:
	var lockout: InputLockout = InputLockout.new()
	assert_true(lockout.consume_element_toggle())
	assert_false(lockout.consume_element_toggle())
	assert_true(lockout.is_element_toggle_consumed())
	lockout.reset_element_toggle()
	assert_false(lockout.is_element_toggle_consumed())
	assert_true(lockout.consume_element_toggle())


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	var audio: CombatAudio = CombatAudio.new()
	audio.name = "CombatAudio"
	controller.add_child(audio)

	add_child_autofree(controller)
	return controller


func _find_grenade(root: Node) -> GrenadeProjectile:
	for node: Node in root.find_children("*", "", true, false):
		if node is GrenadeProjectile:
			return node as GrenadeProjectile
	return null
