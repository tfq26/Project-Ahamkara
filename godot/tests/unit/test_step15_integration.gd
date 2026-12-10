extends GutTest
## Issue #15 Wave 2 integration coverage: input/settings, movement cancels,
## grenade ability flow, and live HUD wiring.

const VIEWMODEL_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")


func test_wave2_input_actions_are_bound_for_keyboard_and_controller() -> void:
	assert_true(InputMap.has_action(&"sprint"), "sprint action should exist")
	assert_true(InputMap.has_action(&"crouch"), "crouch action should exist")
	assert_true(InputMap.has_action(&"grenade"), "grenade action should exist")

	assert_true(_action_has_key(&"sprint", KEY_SHIFT))
	assert_true(_action_has_joypad_button(&"sprint", 7), "Sprint should also bind L3")
	assert_true(_action_has_key(&"crouch", KEY_C))
	assert_true(_action_has_key(&"crouch", KEY_CTRL))
	assert_true(_action_has_joypad_button(&"crouch", 1), "Crouch should also bind Circle/B")
	assert_true(_action_has_key(&"grenade", KEY_G))
	assert_true(_action_has_joypad_button(&"grenade", 9), "Grenade should also bind LB/L1")


func test_sprint_toggle_settings_round_trip() -> void:
	var settings: PlayerSettings = PlayerSettings.new()
	assert_false(settings.sprint_toggle)
	settings.sprint_toggle = true

	var loaded: PlayerSettings = PlayerSettings.from_config_file(settings.to_config_file())
	assert_true(loaded.sprint_toggle, "sprint_toggle should survive config round-trip")

	loaded.sprint_toggle = false
	loaded.reset_to_defaults()
	assert_false(loaded.sprint_toggle)


func test_pause_menu_lists_wave2_controls_and_sprint_toggle() -> void:
	var menu: PauseMenu = PauseMenu.new()
	add_child_autofree(menu)
	menu.show_panel(PauseMenu.PANEL_CONTROLS)

	assert_true(_has_label_text(menu, "Sprint"))
	assert_true(_has_label_text(menu, "Shift"))
	assert_true(_has_label_text(menu, "Crouch / Slide"))
	assert_true(_has_label_text(menu, "C / Ctrl"))
	assert_true(_has_label_text(menu, "Frag Grenade"))
	assert_true(_has_label_text(menu, "G"))
	assert_true(_has_label_text(menu, "LB (L1)"))

	menu.show_panel(PauseMenu.PANEL_SETTINGS)
	assert_not_null(menu._sprint_toggle_check, "Settings should expose Sprint Toggle")
	assert_eq(menu._sprint_toggle_check.name, "SprintToggleCheck")


func test_combat_hud_builds_dynamic_reticle_and_ability_widget() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	var reticle: DynamicReticle = hud.get_dynamic_reticle()
	var ability_widget: AbilityHudWidget = hud.get_ability_widget()
	assert_not_null(reticle, "CombatHud should build the DynamicReticle")
	assert_not_null(ability_widget, "CombatHud should build the AbilityHudWidget")

	hud.on_reticle_updated(1, true, false, false, 8.0)
	assert_eq(reticle.get_weapon_style(), DynamicReticle.WeaponStyle.STYLE_CARBINE)
	assert_true(reticle.is_target_hovered())
	assert_true(reticle.get_current_color().is_equal_approx(DynamicReticle.TARGET_HOSTILE_COLOR))

	hud.on_ability_changed("FRAG", "G / LB", 4.0, 8.0)
	assert_almost_eq(ability_widget.get_fill_ratio(), 0.5, 0.001)
	assert_false(ability_widget.is_ready_visual())

	hud.on_shot_bloom_added(5.0)
	reticle.step_reticle(0.016)
	assert_gt(reticle.get_current_gap(), DynamicReticle.BASE_RADIUS_CARBINE)


func test_combat_hud_applies_pending_state_when_ready() -> void:
	var hud: CombatHud = CombatHud.new()
	hud.on_ability_changed("FRAG", "G / LB", 2.0, 8.0)
	hud.on_reticle_updated(1, false, true, false, 6.0)
	hud.on_ads_changed(0.5, false)
	add_child_autofree(hud)

	assert_almost_eq(hud.get_ability_widget().get_fill_ratio(), 0.75, 0.001)
	assert_false(hud.get_ability_widget().is_ready_visual())
	assert_eq(
		hud.get_dynamic_reticle().get_weapon_style(),
		DynamicReticle.WeaponStyle.STYLE_CARBINE,
	)
	assert_almost_eq(hud.get_crosshair_alpha(), 0.5 * DynamicReticle.SPRINT_OR_RELOAD_ALPHA, 0.001)

	hud.on_ads_changed(1.0, true)
	assert_almost_eq(hud.get_crosshair_alpha(), 0.0, 0.001)


func test_fire_and_reload_cancel_sprint_and_emit_weapon_bloom() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)

	controller.movement_state.is_sprinting = true
	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon())
	assert_false(controller.movement_state.is_sprinting, "Firing must cancel sprint")
	assert_signal_emitted_with_parameters(controller, "shot_bloom_added", [8.0])

	controller.movement_state.is_sprinting = true
	assert_true(controller.reload_weapon())
	assert_false(controller.movement_state.is_sprinting, "Reload must cancel sprint")


func test_auto_rifle_uses_automatic_bloom_and_audio_path() -> void:
	var controller: FpsController = _make_controller()
	controller.equip_weapon(AUTO_RIFLE_DATA)
	controller.weapon_state.cooldown_remaining = 0.0
	watch_signals(controller)

	assert_true(controller.fire_weapon())
	assert_signal_emitted_with_parameters(controller, "shot_bloom_added", [5.0])
	assert_not_null(controller.combat_audio)
	assert_not_null(controller.combat_audio.get_cached_stream(CombatAudio.CUE_AR_SHOT))


func test_ads_transition_cancels_sprint_but_slide_may_continue() -> void:
	var controller: FpsController = _make_controller()
	controller.movement_state.is_sprinting = true
	Input.action_press("aim")
	controller._update_aim_input()
	Input.action_release("aim")

	assert_false(controller.movement_state.is_sprinting, "Entering ADS must cancel sprint")

	controller.movement_state.is_sliding = true
	controller.movement_state.slide_remaining = MovementState.SLIDE_DURATION_SECONDS
	controller.set_aiming(true)
	assert_true(controller.is_aiming(), "ADS should remain available during a slide")
	controller.set_aiming(false)


func test_grenade_throw_spawns_projectile_and_arms_cooldown() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)

	assert_true(controller.ability_state.is_ready())
	assert_true(controller.throw_grenade())
	assert_false(controller.ability_state.is_ready())
	assert_signal_emitted(controller, "ability_changed")
	assert_false(controller.throw_grenade(), "Cooldown should reject a second grenade")

	var grenade: GrenadeProjectile = _find_grenade(get_tree().root)
	assert_not_null(grenade, "Throw should spawn a GrenadeProjectile into the world")
	if grenade != null:
		grenade.free()


func test_grenade_detonation_forwards_hits_and_spawns_damage_numbers() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)
	var hit_position: Vector3 = Vector3(1.0, 2.0, 3.0)
	var hits: Array[Dictionary] = [
		{
			"hit_position": hit_position,
			"damage": 55.0,
			"is_crit": false,
			"killed": false,
		},
	]

	controller._on_grenade_detonated(hit_position, hits)
	assert_signal_emitted_with_parameters(
		controller,
		"hit_landed",
		[hit_position, 55.0, false, false],
	)

	var number: DamageNumber3D = _find_damage_number(get_tree().root)
	assert_not_null(number, "Splash hit should spawn a DamageNumber3D")
	if number != null:
		assert_true(
			number.global_position.is_equal_approx(hit_position + DamageNumber3D.SPAWN_OFFSET)
		)
		number.free()


func test_viewmodel_sprint_pose_is_smoothed_and_suppressed_by_ads() -> void:
	var viewmodel: WeaponViewmodel = VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	viewmodel.set_process(false)
	var pivot: Node3D = viewmodel.get_node("Pivot") as Node3D

	viewmodel.set_sprinting(true)
	viewmodel.step_animation(1.0)
	assert_lt(pivot.position.y, viewmodel.data.hip_position.y, "Sprint should dip the viewmodel")
	assert_true(absf(pivot.rotation.y) > 0.01, "Sprint should yaw the viewmodel")

	viewmodel.set_aiming(true)
	viewmodel.step_animation(1.0)
	assert_almost_eq(pivot.position.y, viewmodel.data.ads_position.y, 0.003)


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


func _action_has_key(action: StringName, keycode: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if int(key_event.keycode) == keycode:
				return true
	return false


func _action_has_joypad_button(action: StringName, button_index: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = event as InputEventJoypadButton
			if int(joy_event.button_index) == button_index:
				return true
	return false


func _has_label_text(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label != null and label.text == text:
			return true
	return false


func _find_grenade(root: Node) -> GrenadeProjectile:
	for node: Node in root.find_children("*", "", true, false):
		if node is GrenadeProjectile:
			return node as GrenadeProjectile
	return null


func _find_damage_number(root: Node) -> DamageNumber3D:
	for node: Node in root.find_children("*", "", true, false):
		if node is DamageNumber3D:
			return node as DamageNumber3D
	return null
