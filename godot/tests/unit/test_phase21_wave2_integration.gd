extends GutTest
## Issue #20 / 2.1e Wave 2 integration coverage: element toggle, shielded
## targets, player vitals loop, hazard pad, and CombatHud widget wiring.

const GYM_SCENE: PackedScene = preload("res://scenes/qa/combat_gym.tscn")
const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const MAGNUM_DATA: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")
const AR_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")


class SpyCombatAudio:
	extends CombatAudio

	var doppler_shot_calls: int = 0
	var auto_shot_calls: int = 0
	var toggle_calls: int = 0

	func play_doppler_ar_shot(_low_ammo: bool = false) -> void:
		doppler_shot_calls += 1

	func play_auto_rifle_shot(_low_ammo: bool = false) -> void:
		auto_shot_calls += 1

	func play_element_toggle(_to_doppler: bool = false) -> void:
		toggle_calls += 1


func after_each() -> void:
	Input.action_release("reload")
	Input.action_release("fire")
	Input.action_release("element_toggle")


func test_element_toggle_action_is_bound_to_v() -> void:
	assert_true(InputMap.has_action(&"element_toggle"))
	var found_v: bool = false
	for event: InputEvent in InputMap.action_get_events(&"element_toggle"):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			if key.keycode == KEY_V and key.unicode == 118:
				found_v = true
	assert_true(found_v, "element_toggle must be bound to V")


func test_hold_reload_toggles_once_and_short_tap_reloads() -> void:
	var controller: FpsController = _make_controller(AR_DATA)
	Input.action_press("reload")
	for _index: int in range(3):
		controller._update_weapon(0.1)
	assert_eq(controller.weapon_state.active_element_slot, 0)

	controller._update_weapon(0.1)
	assert_eq(controller.weapon_state.active_element_slot, 1)
	controller._update_weapon(1.0)
	assert_eq(
		controller.weapon_state.active_element_slot,
		1,
		"Holding reload must not toggle repeatedly",
	)

	controller.weapon_state.ammo_in_mag = 5
	Input.action_release("reload")
	controller._update_weapon(0.016)
	assert_false(
		controller.weapon_state.is_reloading,
		"A consumed hold must not reload on release",
	)

	Input.action_press("reload")
	controller._update_weapon(0.016)
	Input.action_release("reload")
	controller._update_weapon(0.016)
	assert_true(
		controller.weapon_state.is_reloading,
		"A short tap must still start a normal reload",
	)


func test_magnum_reload_stays_tap_to_reload_and_rejects_toggle() -> void:
	var controller: FpsController = _make_controller(MAGNUM_DATA)
	assert_false(controller.toggle_element())
	controller.weapon_state.ammo_in_mag = 5

	Input.action_press("reload")
	controller._update_weapon(0.016)
	assert_true(
		controller.weapon_state.is_reloading,
		"Magnum must keep just-pressed reload behavior",
	)
	controller._update_weapon(0.5)
	assert_eq(controller.weapon_state.active_element_slot, 0)
	Input.action_release("reload")


func test_doppler_ar_routes_audio_bloom_and_element_visuals() -> void:
	var controller: FpsController = _make_ar_controller()
	var spy: SpyCombatAudio = SpyCombatAudio.new()
	add_child_autofree(spy)
	controller.combat_audio = spy
	watch_signals(controller)

	assert_true(controller.toggle_element())
	assert_eq(controller.weapon_state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_eq(spy.toggle_calls, 1)

	controller.weapon_state.cooldown_remaining = 0.0
	assert_true(controller.fire_weapon())
	assert_eq(spy.doppler_shot_calls, 1)
	assert_eq(spy.auto_shot_calls, 0)

	var bloom_params: Array = get_signal_parameters(controller, "shot_bloom_added")
	assert_almost_eq(
		float(bloom_params[0]),
		5.0 * AR_DATA.alt_spread_scale,
		0.001,
		"Doppler AR bloom must scale by the alt spread",
	)
	var element_params: Array = get_signal_parameters(controller, "element_changed")
	assert_eq(int(element_params[0]), DamageType.Type.DOPPLER)
	assert_true(bool(element_params[1]))

	var viewmodel: WeaponViewmodel = controller.weapon_viewmodel
	assert_not_null(viewmodel)
	assert_not_null(viewmodel.element_visuals)
	assert_true(viewmodel.element_visuals.is_mode_switching())
	viewmodel.element_visuals.step_visuals(ElementViewmodelVisuals.SWITCH_DURATION_SECONDS)
	assert_eq(
		viewmodel.element_visuals.get_element_mode(),
		ElementViewmodelVisuals.MODE_DOPPLER,
	)


func test_shielded_target_damage_matrix_and_break_signal() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 1000.0)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone

	var photon: Dictionary = body.take_hit(60.0, Vector3.ZERO, DamageType.Type.PHOTON)
	assert_almost_eq(float(photon["damage"]), 120.0, 0.001)
	assert_almost_eq(target.shield_component.current_shield, 880.0, 0.001)

	var doppler: Dictionary = body.take_hit(60.0, Vector3.ZERO, DamageType.Type.DOPPLER)
	assert_almost_eq(float(doppler["damage"]), 48.0, 0.001)

	var mech: Dictionary = body.take_hit(60.0, Vector3.ZERO, DamageType.Type.MECH)
	assert_almost_eq(float(mech["damage"]), 60.0, 0.001)

	var break_target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 60.0)
	var break_body: HitboxZone = break_target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	watch_signals(break_target)
	var break_hit: Dictionary = break_body.take_hit(
		60.0, Vector3(1.0, 2.0, 3.0), DamageType.Type.PHOTON
	)
	assert_true(bool(break_hit["shield_broken"]))
	assert_signal_emitted(break_target, "shield_broken_changed")
	assert_false(bool(break_hit["killed"]), "Breaking a shield must not kill")
	assert_eq(break_target.get_current_health(), break_target.data.max_health)

	var lethal: Dictionary = break_body.take_hit(200.0, Vector3.ZERO, DamageType.Type.MECH)
	assert_true(bool(lethal["killed"]), "Health damage must kill once the shield is gone")


func test_shielded_target_respawn_resets_component() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 60.0)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone

	body.take_hit(60.0, Vector3.ZERO, DamageType.Type.PHOTON)
	var lethal: Dictionary = body.take_hit(500.0, Vector3.ZERO, DamageType.Type.PHOTON)
	assert_true(bool(lethal["killed"]))
	assert_false(target.is_alive())

	target.step_target(2.0)
	assert_true(target.is_alive())
	assert_almost_eq(
		target.shield_component.current_health,
		target.data.max_health,
		0.001,
	)
	assert_almost_eq(target.shield_component.current_shield, 60.0, 0.001)

	var next_hit: Dictionary = body.take_hit(10.0, Vector3.ZERO, DamageType.Type.MECH)
	assert_false(bool(next_hit["killed"]), "Respawned shield must absorb the next hit")
	assert_true(target.is_alive())
	assert_gt(target.get_current_health(), 0.0)


func test_mech_flesh_bonus_lives_in_shooter_path() -> void:
	var controller: FpsController = _make_controller(MAGNUM_DATA, Vector3(0.0, 0.7, 0.0))
	var target: CombatTarget = _make_target_at(Vector3(0.0, 0.0, -20.0))
	await get_tree().physics_frame

	var shot: Dictionary = controller._trace_shot()
	assert_true(bool(shot.get("target_hit", false)))
	assert_eq(int(shot.get("attack_type", -1)), DamageType.Type.MECH)
	assert_almost_eq(
		float(shot.get("damage", 0.0)),
		40.0 * DamageType.MECH_FLESH_MULTIPLIER,
		0.001,
	)
	assert_almost_eq(target.get_current_health(), 150.0 - 42.0, 0.001)

	# Direct CombatTarget math remains the exact legacy unshielded path.
	var direct: Dictionary = target.apply_hit(40.0, false, 1.0)
	assert_almost_eq(float(direct["damage"]), 40.0, 0.001)


func test_hazard_pad_ticks_only_with_body_and_drives_vitals_recharge() -> void:
	var hazard: HazardPad = HazardPad.new()
	add_child_autofree(hazard)
	watch_signals(hazard)
	var controller: FpsController = _make_controller(MAGNUM_DATA, Vector3(0.0, 1.0, 6.0))

	hazard.step_hazard(1.0)
	assert_eq(get_signal_emit_count(hazard, "hazard_tick"), 0)

	hazard.body_entered.emit(controller)
	hazard.step_hazard(1.0)
	assert_eq(get_signal_emit_count(hazard, "hazard_tick"), 1)
	assert_almost_eq(controller.player_vitals.get_shield(), 66.0, 0.001)

	hazard.step_hazard(5.0)
	assert_almost_eq(controller.player_vitals.get_shield(), 0.0, 0.001)
	assert_almost_eq(controller.player_vitals.get_health(), 96.0, 0.001)

	controller.player_vitals.step(2.0)
	assert_almost_eq(controller.player_vitals.get_shield(), 0.0, 0.001)
	controller.player_vitals.step(0.6)
	assert_gt(controller.player_vitals.get_shield(), 0.0)

	hazard.body_exited.emit(controller)
	var emit_count: int = get_signal_emit_count(hazard, "hazard_tick")
	hazard.step_hazard(1.0)
	assert_eq(get_signal_emit_count(hazard, "hazard_tick"), emit_count)


func test_hit_feedback_siphon_kill_heal_and_death_reset() -> void:
	var holder: Node3D = Node3D.new()
	add_child_autofree(holder)
	var controller: FpsController = _make_controller(MAGNUM_DATA)
	controller.reparent(holder)
	controller.player_vitals.component.current_health = 40.0
	controller.player_vitals.take_damage(10.0, DamageType.Type.MECH)

	(
		controller
		. _handle_target_hit(
			{
				"target_hit": true,
				"hit_position": Vector3.ZERO,
				"damage": 40.0,
				"is_crit": false,
				"killed": false,
				"shield_broken": false,
				"attack_type": DamageType.Type.MECH,
			}
		)
	)
	assert_almost_eq(
		controller.player_vitals.component.recharge_delay_remaining,
		2.1,
		0.001,
	)

	(
		controller
		. _handle_target_hit(
			{
				"target_hit": true,
				"hit_position": Vector3.ZERO,
				"damage": 40.0,
				"is_crit": false,
				"killed": false,
				"shield_broken": true,
				"attack_type": DamageType.Type.MECH,
			}
		)
	)
	assert_almost_eq(
		controller.player_vitals.component.recharge_delay_remaining,
		0.9,
		0.001,
	)

	(
		controller
		. _handle_target_hit(
			{
				"target_hit": true,
				"hit_position": Vector3.ZERO,
				"damage": 40.0,
				"is_crit": false,
				"killed": true,
				"shield_broken": false,
				"attack_type": DamageType.Type.MECH,
			}
		)
	)
	assert_almost_eq(controller.player_vitals.get_health(), 65.0, 0.001)

	var spawn: Vector3 = Vector3(0.0, 1.0, 6.0)
	var doomed: FpsController = _make_controller(MAGNUM_DATA, spawn)
	watch_signals(doomed)
	doomed.global_position = Vector3(5.0, 0.0, -3.0)
	doomed.player_vitals.component.current_health = 1.0
	doomed._apply_player_damage(500.0, DamageType.Type.MECH)
	assert_true(doomed.global_position.is_equal_approx(spawn))
	assert_almost_eq(doomed.player_vitals.get_health(), 100.0, 0.001)
	assert_almost_eq(doomed.player_vitals.get_shield(), 80.0, 0.001)
	assert_true(doomed.is_fire_suppressed())
	assert_signal_emitted(doomed, "vitals_changed")


func test_combat_hud_pending_state_and_live_widget_updates() -> void:
	var hud: CombatHud = CombatHud.new()
	hud.on_vitals_changed(40.0, 80.0, 60.0, 100.0, DamageType.Type.PHOTON, true)
	hud.on_element_changed(DamageType.Type.DOPPLER, true)
	add_child_autofree(hud)

	var vitals: VitalsHudWidget = hud.get_vitals_widget()
	var badge: ElementModeBadge = hud.get_element_badge()
	assert_not_null(vitals)
	assert_not_null(badge)
	assert_almost_eq(vitals.get_shield_ratio(), 0.5, 0.001)
	assert_almost_eq(vitals.get_health_ratio(), 0.6, 0.001)
	assert_true(vitals.is_recharging())
	assert_eq(vitals.get_status_text(), "SHD 40 | HP 60")
	var fill: ColorRect = (
		vitals.get_node("VitalsPanel/VitalsVBox/ShieldBarBg/ShieldBarFill") as ColorRect
	)
	assert_not_null(fill)
	assert_eq(fill.color, VitalsHudWidget.PHOTON_COLOR)
	assert_eq(badge.get_element_text(), "DOPPLER")
	assert_eq(badge.get_accent_color(), ElementModeBadge.DOPPLER_COLOR)
	assert_eq(badge.get_hint_text(), "V / Hold R")

	hud.on_vitals_changed(80.0, 80.0, 100.0, 100.0, DamageType.Type.MECH, false)
	assert_almost_eq(vitals.get_shield_ratio(), 1.0, 0.001)
	hud.on_element_changed(DamageType.Type.PHOTON, false)
	assert_eq(badge.get_element_text(), "PHOTON")
	var hint: HBoxContainer = (
		badge.get_node("ElementPanel/ElementHBox/HintContainer") as HBoxContainer
	)
	assert_not_null(hint)
	assert_false(hint.visible)


func test_combat_gym_wires_shields_hazard_and_hud() -> void:
	var gym: Node3D = GYM_SCENE.instantiate() as Node3D
	add_child_autofree(gym)

	var close: CombatTarget = gym.get_node("TargetClose") as CombatTarget
	var mid: CombatTarget = gym.get_node("TargetMid") as CombatTarget
	var long_target: CombatTarget = gym.get_node("TargetLong") as CombatTarget
	var strafe: CombatTarget = gym.get_node("TargetStrafe") as CombatTarget
	assert_false(close.has_shield)
	assert_true(mid.has_shield)
	assert_eq(mid.shield_type, DamageType.Type.PHOTON)
	assert_almost_eq(mid.max_shield, 60.0, 0.001)
	assert_true(long_target.has_shield)
	assert_eq(long_target.shield_type, DamageType.Type.DOPPLER)
	assert_almost_eq(long_target.max_shield, 60.0, 0.001)
	assert_true(strafe.has_shield)
	assert_eq(strafe.shield_type, DamageType.Type.MECH)
	assert_almost_eq(strafe.max_shield, 90.0, 0.001)

	var hazard: HazardPad = gym.get_node_or_null("HazardPad") as HazardPad
	assert_not_null(hazard)
	assert_true(hazard.is_in_group(HazardLink.GROUP))
	assert_almost_eq(hazard.damage_per_second, 14.0, 0.001)

	var player: FpsController = gym.get_node("Player") as FpsController
	var hud: CombatHud = gym.get_node("CanvasLayer/CombatHud") as CombatHud
	assert_true(
		player.vitals_changed.is_connected(Callable(hud, "on_vitals_changed")),
		"Gym must wire vitals_changed to the HUD",
	)
	assert_true(
		player.element_changed.is_connected(Callable(hud, "on_element_changed")),
		"Gym must wire element_changed to the HUD",
	)
	assert_not_null(hud.get_vitals_widget())
	assert_not_null(hud.get_element_badge())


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


func _make_ar_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = MAGNUM_DATA
	controller.secondary_weapon_data = AR_DATA
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	var magnum_viewmodel: WeaponViewmodel = (
		preload("res://scenes/weapons/magnum_viewmodel.tscn").instantiate() as WeaponViewmodel
	)
	magnum_viewmodel.name = "MagnumViewmodel"
	camera.add_child(magnum_viewmodel)
	var viewmodel: WeaponViewmodel = AUTO_RIFLE_SCENE.instantiate() as WeaponViewmodel
	viewmodel.name = "AutoRifleViewmodel"
	camera.add_child(viewmodel)
	controller.add_child(pivot)

	add_child_autofree(controller)
	magnum_viewmodel.set_process(false)
	viewmodel.set_process(false)
	assert_true(controller.switch_weapon(1), "Test setup must swap to the AR slot")
	controller.advance_weapon(1.0)
	return controller


func _make_shielded_target(shield_type: int, shield_max: float) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.has_shield = true
	target.shield_type = shield_type
	target.max_shield = shield_max
	add_child_autofree(target)
	target.set_process(false)
	return target


func _make_target_at(target_position: Vector3) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.position = target_position
	add_child_autofree(target)
	target.set_process(false)
	return target
