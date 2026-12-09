extends GutTest
## Issue #24 / 2.2b: DeployableBarrier module + TeamId/MatchPhase contracts.

const BARRIER_MECH: BarrierData = preload("res://data/abilities/barrier_mech.tres")
const BARRIER_PHOTON: BarrierData = preload("res://data/abilities/barrier_photon.tres")
const BARRIER_DOPPLER: BarrierData = preload("res://data/abilities/barrier_doppler.tres")

const EPSILON: float = 0.001

# ----- TeamId + MatchPhase contracts -----------------------------------------


class TestContracts:
	extends GutTest

	func test_team_id_enums_resolve_correctly() -> void:
		assert_eq(TeamId.Team.NEUTRAL, 0)
		assert_eq(TeamId.Team.GOVERNMENT, 1)
		assert_eq(TeamId.Team.EMPIRE, 2)

	func test_team_id_is_valid() -> void:
		assert_true(TeamId.is_valid(TeamId.Team.NEUTRAL))
		assert_true(TeamId.is_valid(TeamId.Team.GOVERNMENT))
		assert_true(TeamId.is_valid(TeamId.Team.EMPIRE))
		assert_false(TeamId.is_valid(-1))
		assert_false(TeamId.is_valid(99))

	func test_team_id_label_for() -> void:
		assert_eq(TeamId.label_for(TeamId.Team.NEUTRAL), "NEUTRAL")
		assert_eq(TeamId.label_for(TeamId.Team.GOVERNMENT), "GOVERNMENT")
		assert_eq(TeamId.label_for(TeamId.Team.EMPIRE), "EMPIRE")
		assert_eq(TeamId.label_for(999), "UNKNOWN")

	func test_team_id_is_hostile() -> void:
		assert_false(TeamId.is_hostile(TeamId.Team.NEUTRAL, TeamId.Team.GOVERNMENT))
		assert_false(TeamId.is_hostile(TeamId.Team.GOVERNMENT, TeamId.Team.NEUTRAL))
		assert_false(TeamId.is_hostile(TeamId.Team.NEUTRAL, TeamId.Team.NEUTRAL))
		assert_true(TeamId.is_hostile(TeamId.Team.GOVERNMENT, TeamId.Team.EMPIRE))
		assert_true(TeamId.is_hostile(TeamId.Team.EMPIRE, TeamId.Team.GOVERNMENT))
		assert_false(TeamId.is_hostile(TeamId.Team.GOVERNMENT, TeamId.Team.GOVERNMENT))

	func test_match_phase_enums_resolve_correctly() -> void:
		assert_eq(MatchPhase.Phase.GATHER, 0)
		assert_eq(MatchPhase.Phase.BOSS, 1)
		assert_eq(MatchPhase.Phase.EVAC, 2)

	func test_match_phase_default_is_gather() -> void:
		var mp: MatchPhase = MatchPhase.new()
		assert_eq(mp.current, MatchPhase.Phase.GATHER)
		var mp2: MatchPhase = MatchPhase.new(MatchPhase.Phase.BOSS)
		assert_eq(mp2.current, MatchPhase.Phase.BOSS)

	func test_match_phase_transition_cleanly() -> void:
		var mp: MatchPhase = MatchPhase.new()
		assert_true(mp.transition_to(MatchPhase.Phase.BOSS))
		assert_eq(mp.current, MatchPhase.Phase.BOSS)
		assert_true(mp.transition_to(MatchPhase.Phase.EVAC))
		assert_eq(mp.current, MatchPhase.Phase.EVAC)
		assert_true(mp.transition_to(MatchPhase.Phase.EVAC))
		assert_eq(mp.current, MatchPhase.Phase.EVAC)

	func test_match_phase_rejects_invalid_transition() -> void:
		var mp: MatchPhase = MatchPhase.new()
		assert_false(mp.transition_to(-1))
		assert_eq(mp.current, MatchPhase.Phase.GATHER)

	func test_match_phase_is_active() -> void:
		var mp: MatchPhase = MatchPhase.new()
		assert_true(mp.is_active(MatchPhase.Phase.GATHER))
		assert_false(mp.is_active(MatchPhase.Phase.BOSS))
		mp.transition_to(MatchPhase.Phase.BOSS)
		assert_true(mp.is_active(MatchPhase.Phase.BOSS))

	func test_match_phase_label_for() -> void:
		assert_eq(MatchPhase.label_for(MatchPhase.Phase.GATHER), "GATHER")
		assert_eq(MatchPhase.label_for(MatchPhase.Phase.BOSS), "BOSS")
		assert_eq(MatchPhase.label_for(MatchPhase.Phase.EVAC), "EVAC")
		assert_eq(MatchPhase.label_for(999), "UNKNOWN")

	func test_match_phase_ctor_clamps_invalid() -> void:
		var mp: MatchPhase = MatchPhase.new(999)
		assert_eq(mp.current, MatchPhase.Phase.GATHER)


# ----- BarrierData validation ------------------------------------------------


class TestBarrierData:
	extends GutTest

	func test_barrier_data_all_tres_validate() -> void:
		var paths: PackedStringArray = _collect_barrier_tres_files()
		assert_gt(paths.size(), 0, "Expected barrier .tres files under res://data/abilities")
		for res_path: String in paths:
			var res: Resource = load(res_path)
			assert_not_null(res, "Failed to load: %s" % res_path)
			if res != null and res.has_method("validate"):
				var errs: PackedStringArray = res.call("validate")
				assert_eq(errs.size(), 0, "%s failed: %s" % [res_path, ", ".join(errs)])

	func test_barrier_data_invalid_element_type_rejected() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.element_type = -1
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "element_type"))

	func test_barrier_data_zero_max_health_rejected() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.max_health = 0.0
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "max_health"))

	func test_barrier_data_zero_deploy_seconds_rejected() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.deploy_seconds = 0.0
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "deploy_seconds"))

	func test_barrier_data_zero_barrier_size_rejected() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.barrier_size = Vector3.ZERO
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "barrier_size"))

	func test_barrier_data_photon_needs_blind_radius() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.element_type = DamageType.Type.PHOTON
		bd.blind_radius = 0.0
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "PHOTON"))

	func test_barrier_data_doppler_needs_knockback_radius() -> void:
		var bd: BarrierData = BarrierData.new()
		bd.element_type = DamageType.Type.DOPPLER
		bd.knockback_radius = 0.0
		var errors: PackedStringArray = bd.validate()
		assert_gt(errors.size(), 0)
		assert_true(_array_contains(errors, "DOPPLER"))

	func _collect_barrier_tres_files() -> PackedStringArray:
		var found: PackedStringArray = []
		var dir: DirAccess = DirAccess.open("res://data/abilities")
		if dir == null:
			return found
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while entry != "":
			if entry.begins_with("barrier_") and entry.ends_with(".tres"):
				found.append("res://data/abilities/%s" % entry)
			entry = dir.get_next()
		dir.list_dir_end()
		return found

	func _array_contains(arr: PackedStringArray, substring: String) -> bool:
		for item: String in arr:
			if item.contains(substring):
				return true
		return false


# ----- DeployableBarrier: deploy timings -------------------------------------


class TestDeployTimings:
	extends GutTest

	func test_mech_barrier_deploys_in_1_second() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		assert_true(barrier.is_deploying())
		assert_false(barrier.blocks_bullets)
		barrier.step_barrier(1.0)
		assert_false(barrier.is_deploying())
		assert_true(barrier.blocks_bullets)
		assert_almost_eq(barrier.get_deploy_progress(), 1.0, EPSILON)

	func test_photon_barrier_deploys_fastest() -> void:
		var photon: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		var doppler: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		var mech: DeployableBarrier = _make_barrier(BARRIER_MECH)
		photon.step_barrier(0.45)
		doppler.step_barrier(0.45)
		mech.step_barrier(0.45)
		assert_true(photon.get_deploy_progress() >= 1.0)
		assert_lt(doppler.get_deploy_progress(), 1.0)
		assert_lt(mech.get_deploy_progress(), 1.0)

	func test_doppler_barrier_deploys_slowest() -> void:
		var doppler: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		doppler.step_barrier(1.0)
		assert_lt(doppler.get_deploy_progress(), 1.0)
		doppler.step_barrier(0.6)
		assert_almost_eq(doppler.get_deploy_progress(), 1.0, EPSILON)
		assert_true(doppler.blocks_bullets)

	func test_movement_blocked_during_and_after_deploy() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		assert_false(barrier.blocks_bullets)
		assert_not_null(barrier._collision_shape)
		barrier.step_barrier(1.0)
		assert_true(barrier.blocks_bullets)

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- DeployableBarrier: damage matrix + destroy ----------------------------


class TestDamageMatrix:
	extends GutTest

	func test_damage_matrix_vs_barrier_matching_element() -> void:
		var mech: DeployableBarrier = _make_barrier(BARRIER_MECH)
		mech.step_barrier(1.0)
		var result: Dictionary = mech.take_damage(10.0, DamageType.Type.PHOTON)
		assert_eq(result["damage_dealt"], 10.0, "Photon vs Mech barrier = 1.0x neutral")

		var photon: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		photon.step_barrier(1.0)
		result = photon.take_damage(10.0, DamageType.Type.PHOTON)
		assert_almost_eq(result["damage_dealt"], 20.0, EPSILON)

		var dop: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		dop.step_barrier(BARRIER_DOPPLER.deploy_seconds + EPSILON)
		result = dop.take_damage(10.0, DamageType.Type.DOPPLER)
		assert_almost_eq(result["damage_dealt"], 20.0, EPSILON)

	func test_damage_matrix_vs_barrier_mismatch_element() -> void:
		var photon: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		photon.step_barrier(1.0)
		var result: Dictionary = photon.take_damage(10.0, DamageType.Type.DOPPLER)
		assert_almost_eq(result["damage_dealt"], 8.0, EPSILON)

		var dop: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		dop.step_barrier(BARRIER_DOPPLER.deploy_seconds + EPSILON)
		result = dop.take_damage(10.0, DamageType.Type.PHOTON)
		assert_almost_eq(result["damage_dealt"], 8.0, EPSILON)

	func test_barrier_destruction_emits_destroyed() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		assert_eq(barrier.data.max_health, 160.0)
		barrier.step_barrier(1.0)
		watch_signals(barrier)
		barrier.take_damage(100.0, DamageType.Type.PHOTON)
		assert_signal_emitted(barrier, "destroyed")
		assert_true(barrier.is_destroyed())

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- Mech ricochet ---------------------------------------------------------


class TestMechRicochet:
	extends GutTest

	func test_mech_barrier_ricochets_mech_bullets_no_damage() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		barrier.step_barrier(1.0)
		watch_signals(barrier)
		var hit_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
		var result: Dictionary = barrier.take_hit(50.0, Vector3.ZERO, DamageType.Type.MECH, hit_dir)
		assert_true(result["accepted"])
		assert_true(result["ricochet"])
		assert_eq(result["damage_dealt"], 0.0)
		assert_almost_eq(barrier.current_health, 400.0, EPSILON)
		assert_signal_emitted(barrier, "ricochet_occurred")

	func test_mech_barrier_ricochet_direction_is_reflected() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		barrier.step_barrier(1.0)
		var hit_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
		var result: Dictionary = barrier.take_hit(50.0, Vector3.ZERO, DamageType.Type.MECH, hit_dir)
		var deflected: Vector3 = result["ricochet_direction"] as Vector3
		assert_gt(deflected.length(), 0.1)
		assert_gt(deflected.z, 0.0, "Deflected direction should point back (+Z)")

	func test_non_mech_barrier_does_not_ricochet() -> void:
		var photon: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		photon.step_barrier(1.0)
		var result: Dictionary = photon.take_hit(
			10.0, Vector3.ZERO, DamageType.Type.MECH, Vector3(0.0, 0.0, -1.0)
		)
		assert_false(result["ricochet"])
		assert_gt(result["damage_dealt"], 0.0)

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- Doppler deploy pulse (AocImpulse math) --------------------------------


class TestDopplerPulse:
	extends GutTest

	func test_doppler_deploy_complete_emits_pulse_with_correct_params() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		watch_signals(barrier)
		barrier.step_barrier(1.6)
		assert_signal_emitted(barrier, "deploy_complete")
		assert_signal_emitted(barrier, "doppler_pulse_triggered")

	func test_doppler_pulse_impulse_uses_aoc_impulse_math() -> void:
		var data: BarrierData = BARRIER_DOPPLER
		var impulse: Vector3 = (
			AocImpulse
			. compute_impulse(
				Vector3(2.0, 0.0, 0.0),
				Vector3.ZERO,
				data.knockback_impulse_mps,
				data.knockback_full_radius,
				data.knockback_radius,
			)
		)
		assert_almost_eq(impulse.length(), data.knockback_impulse_mps, EPSILON)

		impulse = (
			AocImpulse
			. compute_impulse(
				Vector3(5.0, 0.0, 0.0),
				Vector3.ZERO,
				data.knockback_impulse_mps,
				data.knockback_full_radius,
				data.knockback_radius,
			)
		)
		assert_almost_eq(impulse.length(), 0.0, EPSILON)

	func test_mech_and_photon_barrier_do_not_emit_deploy_pulse() -> void:
		var mech: DeployableBarrier = _make_barrier(BARRIER_MECH)
		watch_signals(mech)
		mech.step_barrier(1.0)
		assert_signal_not_emitted(mech, "doppler_pulse_triggered")

		var photon: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		watch_signals(photon)
		photon.step_barrier(0.45)
		assert_signal_not_emitted(photon, "doppler_pulse_triggered")

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- Doppler charge counter ------------------------------------------------


class TestDopplerCharge:
	extends GutTest

	func test_doppler_charge_counter_re_pulses_at_threshold() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		barrier.step_barrier(1.6)
		watch_signals(barrier)
		for _i: int in range(7):
			barrier.take_damage(1.0, DamageType.Type.DOPPLER)
		assert_eq(get_signal_emit_count(barrier, "doppler_pulse_triggered"), 0)
		barrier.take_damage(1.0, DamageType.Type.DOPPLER)
		assert_eq(get_signal_emit_count(barrier, "doppler_pulse_triggered"), 1)

	func test_doppler_charge_counter_resets_after_re_pulse() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		barrier.step_barrier(1.6)
		for _i: int in range(8):
			barrier.take_damage(1.0, DamageType.Type.DOPPLER)
		watch_signals(barrier)
		for _i: int in range(7):
			barrier.take_damage(1.0, DamageType.Type.DOPPLER)
		assert_signal_not_emitted(barrier, "doppler_pulse_triggered")
		barrier.take_damage(1.0, DamageType.Type.DOPPLER)
		assert_signal_emitted(barrier, "doppler_pulse_triggered")

	func test_non_doppler_hits_do_not_count_toward_charge() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		barrier.step_barrier(1.6)
		for _i: int in range(7):
			barrier.take_damage(1.0, DamageType.Type.PHOTON)
		assert_eq(barrier._doppler_charge_hits, 0)

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- Photon blind on destroy -----------------------------------------------


class TestPhotonBlind:
	extends GutTest

	func test_photon_destroy_emits_blinded_with_correct_radius() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		assert_eq(barrier.data.blind_radius, 5.0)
		barrier.step_barrier(1.0)
		watch_signals(barrier)
		barrier.take_damage(100.0, DamageType.Type.PHOTON)
		assert_signal_emitted(barrier, "blinded")
		assert_signal_emitted(barrier, "destroyed")

	func test_mech_and_doppler_destroy_do_not_emit_blinded() -> void:
		var mech: DeployableBarrier = _make_barrier(BARRIER_MECH)
		mech.step_barrier(1.0)
		watch_signals(mech)
		mech.take_damage(500.0, DamageType.Type.PHOTON)
		assert_signal_not_emitted(mech, "blinded")

		var dop: DeployableBarrier = _make_barrier(BARRIER_DOPPLER)
		dop.step_barrier(1.6)
		watch_signals(dop)
		dop.take_damage(500.0, DamageType.Type.PHOTON)
		assert_signal_not_emitted(dop, "blinded")

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier


# ----- Edge cases ------------------------------------------------------------


class TestEdgeCases:
	extends GutTest

	func test_barrier_rejects_damage_before_deploy_complete() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		assert_false(barrier.blocks_bullets)
		var result: Dictionary = barrier.take_damage(50.0, DamageType.Type.PHOTON)
		assert_false(result["accepted"])
		assert_eq(result["damage_dealt"], 0.0)

	func test_barrier_rejects_damage_when_destroyed() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
		barrier.step_barrier(1.0)
		barrier.take_damage(500.0, DamageType.Type.PHOTON)
		assert_true(barrier.is_destroyed())
		var result: Dictionary = barrier.take_damage(10.0, DamageType.Type.PHOTON)
		assert_false(result["accepted"])

	func test_barrier_rejects_zero_or_negative_damage() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		barrier.step_barrier(1.0)
		var result: Dictionary = barrier.take_damage(0.0, DamageType.Type.PHOTON)
		assert_false(result["accepted"])
		result = barrier.take_damage(-5.0, DamageType.Type.PHOTON)
		assert_false(result["accepted"])

	func test_barrier_step_with_zero_delta_does_nothing() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		var progress_before: float = barrier.get_deploy_progress()
		barrier.step_barrier(0.0)
		assert_almost_eq(barrier.get_deploy_progress(), progress_before, EPSILON)

	func test_damaged_signal_carries_correct_ratio() -> void:
		var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
		barrier.step_barrier(1.0)
		watch_signals(barrier)
		barrier.take_damage(100.0, DamageType.Type.PHOTON)
		assert_signal_emitted(barrier, "damaged")
		assert_almost_eq(barrier.current_health / barrier.data.max_health, 0.75, EPSILON)

	func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
		var barrier: DeployableBarrier = DeployableBarrier.new()
		barrier.configure(p_data, TeamId.Team.GOVERNMENT)
		add_child_autofree(barrier)
		return barrier
