extends GutTest
## Issue #22 / 2.1f-b: Doppler shield charge-and-pop knockback plus the
## strafing shield-shell tracking regression.

const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const EPSILON: float = 0.001


class SpyCombatAudio:
	extends CombatAudio

	var aoc_pulse_calls: int = 0
	var shield_break_calls: int = 0

	func play_aoc_pulse() -> void:
		aoc_pulse_calls += 1

	func play_shield_break() -> void:
		shield_break_calls += 1

	func play_hit(_is_crit: bool, _killed: bool = false) -> void:
		pass


func after_each() -> void:
	for node: Node in get_tree().root.find_children("*", "DamageNumber3D", true, false):
		node.free()


func test_aoc_impulse_full_inside_full_radius() -> void:
	var impulse: Vector3 = AocImpulse.compute_impulse(Vector3(3.0, 1.0, 0.0), Vector3.ZERO)
	assert_almost_eq(impulse.length(), AocImpulse.FULL_IMPULSE_MPS, EPSILON)
	assert_almost_eq(impulse.x, AocImpulse.FULL_IMPULSE_MPS, EPSILON)
	assert_almost_eq(impulse.y, 0.0, EPSILON)
	assert_almost_eq(impulse.z, 0.0, EPSILON)


func test_aoc_impulse_linear_falloff_between_radii() -> void:
	var impulse: Vector3 = AocImpulse.compute_impulse(Vector3(4.5, 0.0, 0.0), Vector3.ZERO)
	assert_almost_eq(impulse.length(), AocImpulse.FULL_IMPULSE_MPS * 0.5, EPSILON)

	var edge: Vector3 = AocImpulse.compute_impulse(Vector3(4.0, 0.0, 0.0), Vector3.ZERO)
	assert_almost_eq(edge.length(), AocImpulse.FULL_IMPULSE_MPS, EPSILON)


func test_aoc_impulse_zero_at_and_past_cutoff() -> void:
	var at_cutoff: Vector3 = AocImpulse.compute_impulse(Vector3(5.0, 0.0, 0.0), Vector3.ZERO)
	assert_almost_eq(at_cutoff.length(), 0.0, EPSILON)
	var past_cutoff: Vector3 = AocImpulse.compute_impulse(Vector3(6.0, 0.0, 0.0), Vector3.ZERO)
	assert_eq(past_cutoff, Vector3.ZERO)


func test_aoc_impulse_points_away_from_origin() -> void:
	var impulse: Vector3 = AocImpulse.compute_impulse(Vector3(-2.0, 0.0, -1.0), Vector3.ZERO)
	assert_lt(impulse.x, 0.0)
	assert_lt(impulse.z, 0.0)
	assert_almost_eq(impulse.y, 0.0, EPSILON)


func test_aoc_impulse_coincident_positions_are_guarded() -> void:
	assert_eq(AocImpulse.compute_impulse(Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	assert_eq(AocImpulse.compute_impulse(Vector3(0.0, 3.0, 0.0), Vector3.ZERO), Vector3.ZERO)


func test_matching_doppler_hit_within_radius_nudges_player() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	var hit: Dictionary = _aoc_hit(
		DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, false, Vector3(0.0, 0.0, 2.0)
	)
	controller._handle_target_hit(hit)
	assert_almost_eq(controller.velocity.z, AocImpulse.CHARGE_NUDGE_MPS, EPSILON)
	assert_almost_eq(controller.velocity.x, 0.0, EPSILON)
	assert_almost_eq(controller.get_camera_kick_deg(), 0.0, EPSILON)


func test_non_matching_and_non_doppler_hits_do_not_nudge() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.DOPPLER, DamageType.Type.PHOTON, false, Vector3(0.0, 0.0, 2.0))
	)
	assert_eq(controller.velocity, Vector3.ZERO)

	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.PHOTON, DamageType.Type.DOPPLER, false, Vector3(0.0, 0.0, 2.0))
	)
	assert_eq(controller.velocity, Vector3.ZERO)

	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.MECH, DamageType.Type.DOPPLER, false, Vector3(0.0, 0.0, 2.0))
	)
	assert_eq(controller.velocity, Vector3.ZERO)


func test_charge_hit_beyond_cutoff_does_not_nudge() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 7.0))
	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, false, Vector3.ZERO)
	)
	assert_eq(controller.velocity, Vector3.ZERO)


func test_unaccepted_and_dead_player_hits_do_not_nudge() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	var hit: Dictionary = _aoc_hit(
		DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, false, Vector3(0.0, 0.0, 2.0)
	)
	hit["accepted"] = false
	controller._handle_target_hit(hit)
	assert_eq(controller.velocity, Vector3.ZERO)

	hit["accepted"] = true
	controller.player_vitals.component.current_health = 0.0
	controller._handle_target_hit(hit)
	assert_eq(controller.velocity, Vector3.ZERO)


func test_doppler_break_applies_full_pop_and_camera_kick() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	var hit: Dictionary = _aoc_hit(
		DamageType.Type.DOPPLER, DamageType.Type.PHOTON, true, Vector3(0.0, 0.0, 1.0)
	)
	controller._handle_target_hit(hit)
	assert_almost_eq(controller.velocity.z, AocImpulse.FULL_IMPULSE_MPS, EPSILON)
	assert_gt(controller.get_camera_kick_deg(), 0.0)


func test_doppler_break_falls_off_and_stays_zero_outside_cutoff() -> void:
	var mid: FpsController = _make_controller(Vector3(0.0, 0.0, 4.5))
	mid._handle_target_hit(
		_aoc_hit(DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, true, Vector3.ZERO)
	)
	assert_almost_eq(mid.velocity.length(), AocImpulse.FULL_IMPULSE_MPS * 0.5, EPSILON)

	var far: FpsController = _make_controller(Vector3(0.0, 0.0, 8.0))
	far._handle_target_hit(
		_aoc_hit(DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, true, Vector3.ZERO)
	)
	assert_eq(far.velocity, Vector3.ZERO)
	assert_almost_eq(far.get_camera_kick_deg(), 0.0, EPSILON)


func test_photon_shield_break_does_not_shove() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 3.0))
	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.PHOTON, DamageType.Type.DOPPLER, true, Vector3.ZERO)
	)
	assert_eq(controller.velocity, Vector3.ZERO)
	assert_almost_eq(controller.get_camera_kick_deg(), 0.0, EPSILON)


func test_doppler_break_audio_plays_for_any_attack_element() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 3.0))
	var spy: SpyCombatAudio = SpyCombatAudio.new()
	add_child_autofree(spy)
	controller.combat_audio = spy

	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.DOPPLER, DamageType.Type.PHOTON, true, Vector3.ZERO)
	)
	assert_eq(spy.aoc_pulse_calls, 1)
	assert_eq(spy.shield_break_calls, 1)

	controller._handle_target_hit(
		_aoc_hit(DamageType.Type.PHOTON, DamageType.Type.DOPPLER, true, Vector3.ZERO)
	)
	assert_eq(spy.aoc_pulse_calls, 1, "Photon shield break must not play the AoC cue")


func test_shield_shell_tracks_strafing_visual_root() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.DOPPLER, 60.0, Vector3.ZERO)
	target.strafe_distance_override = 2.0
	target.strafe_speed_override = 2.0
	var visual_root: Node3D = target.get_node("VisualRoot") as Node3D
	var shell: Node3D = target.find_child("ShieldShellVisual", true, false) as Node3D
	assert_not_null(shell)

	target.step_target(0.25)
	assert_gt(absf(visual_root.position.x), 0.001)
	assert_true(shell.global_position.is_equal_approx(visual_root.global_position))

	target.step_target(0.25)
	assert_true(shell.global_position.is_equal_approx(visual_root.global_position))
	assert_gt(absf(shell.global_position.x), 0.001)


func test_grenade_break_of_doppler_shield_shoves_player() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	var target: CombatTarget = _make_shielded_target(
		DamageType.Type.DOPPLER, 40.0, Vector3(0.0, 0.0, 2.0)
	)
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	var config: Dictionary = {"damage_type": DamageType.Type.PHOTON}
	grenade.launch(Vector3.ZERO, Vector3.ZERO, 120.0, 5.5, 1.25, 0.45, 1, false, [], config)
	grenade.detonated.connect(controller._on_grenade_detonated)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	grenade._detonate(body.get_aim_point())

	assert_true(target.shield_component.current_shield <= 0.0, "Grenade should break shield")
	assert_almost_eq(controller.velocity.z, AocImpulse.FULL_IMPULSE_MPS, EPSILON)
	assert_gt(controller.get_camera_kick_deg(), 0.0)


func test_respawn_clears_knockback_velocity_and_camera_kick() -> void:
	var controller: FpsController = _make_controller(Vector3(0.0, 0.0, 4.0))
	controller.velocity = Vector3(0.0, 0.0, 7.0)
	controller._camera_kick_rad = deg_to_rad(3.0)
	controller.respawn_to_spawn()
	assert_eq(controller.velocity, Vector3.ZERO)
	assert_almost_eq(controller.get_camera_kick_deg(), 0.0, EPSILON)


func _aoc_hit(
	shield_type: int, attack_type: int, shield_broken: bool, hit_position: Vector3
) -> Dictionary:
	return {
		"target_hit": true,
		"accepted": true,
		"hit_position": hit_position,
		"damage": 10.0,
		"is_crit": false,
		"killed": false,
		"shield_broken": shield_broken,
		"shield_type": shield_type,
		"attack_type": attack_type,
	}


func _make_controller(spawn_position: Vector3) -> FpsController:
	var controller: FpsController = FpsController.new()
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


func _make_shielded_target(
	shield_type: int, shield_max: float, target_position: Vector3
) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.has_shield = true
	target.shield_type = shield_type
	target.max_shield = shield_max
	target.position = target_position
	add_child_autofree(target)
	target.set_process(false)
	return target
