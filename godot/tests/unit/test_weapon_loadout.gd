extends GutTest
## Behavioral invariant tests for Issue #8 WeaponLoadout swapping and Auto Rifle data.

const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")
const AUTO_RIFLE_VIEWMODEL: ViewmodelData = preload("res://data/weapons/auto_rifle_viewmodel.tres")
const HAND_CANNON_DATA: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")


func test_auto_rifle_resources_load_and_validate() -> void:
	assert_not_null(AUTO_RIFLE_DATA, "auto_rifle_proto.tres should load as WeaponData")
	assert_true(AUTO_RIFLE_DATA.is_automatic, "Auto rifle must be flagged automatic")
	assert_true(
		AUTO_RIFLE_DATA.validate().is_empty(),
		"auto_rifle_proto.tres should validate: %s" % ", ".join(AUTO_RIFLE_DATA.validate()),
	)

	assert_not_null(AUTO_RIFLE_VIEWMODEL, "auto_rifle_viewmodel.tres should load as ViewmodelData")
	assert_true(
		AUTO_RIFLE_VIEWMODEL.validate().is_empty(),
		(
			"auto_rifle_viewmodel.tres should validate: %s"
			% ", ".join(AUTO_RIFLE_VIEWMODEL.validate())
		),
	)


func test_two_slot_loadout_initializes_states_and_active_slot() -> void:
	var loadout: WeaponLoadout = _make_loadout()

	assert_eq(loadout.get_slot_count(), 2, "Loadout should hold two slots")
	assert_eq(loadout.get_active_index(), 0, "Slot 0 should be active on init")
	assert_not_null(loadout.get_active_state())
	assert_eq(loadout.get_active_state(), loadout.get_slot_state(0))
	assert_eq(loadout.get_holstered_state(), loadout.get_slot_state(1))
	assert_false(loadout.is_swapping_weapons(), "A fresh loadout should not be swapping")
	assert_eq(loadout.get_active_state().ammo_in_mag, 32, "Auto rifle should start full")
	assert_eq(loadout.get_slot_state(1).ammo_in_mag, 12, "Hand cannon should start full")


func test_swap_gates_firing_until_swap_completes() -> void:
	var loadout: WeaponLoadout = _make_loadout()

	assert_true(loadout.can_fire(), "Active weapon should be able to fire before swapping")
	assert_true(loadout.start_swap(1), "Valid swap to slot 1 should start")
	assert_true(loadout.is_swapping_weapons())
	assert_false(loadout.can_fire(), "Firing must be gated while swapping")
	assert_eq(loadout.get_active_index(), 1, "Target slot should become active immediately")

	loadout.tick(WeaponLoadout.SWAP_SECONDS * 0.5)
	assert_true(loadout.is_swapping_weapons(), "Swap should still be in progress at half duration")
	assert_false(loadout.can_fire(), "Firing stays gated mid-swap")

	loadout.tick(WeaponLoadout.SWAP_SECONDS)
	assert_false(loadout.is_swapping_weapons(), "Swap should complete once the timer elapses")
	assert_true(loadout.can_fire(), "Firing should be allowed after the swap completes")


func test_swap_progress_tracks_timer() -> void:
	var loadout: WeaponLoadout = _make_loadout()

	assert_almost_eq(loadout.get_swap_progress(), 1.0, 0.0001, "Idle loadout reads full progress")
	assert_true(loadout.start_swap(1))
	assert_almost_eq(loadout.get_swap_progress(), 0.0, 0.0001, "Swap should start at zero progress")

	loadout.tick(WeaponLoadout.SWAP_SECONDS * 0.5)
	assert_almost_eq(loadout.get_swap_progress(), 0.5, 0.01, "Progress should track the timer")

	loadout.tick(WeaponLoadout.SWAP_SECONDS)
	assert_almost_eq(loadout.get_swap_progress(), 1.0, 0.0001, "Progress should cap at one")


func test_start_swap_rejects_invalid_and_same_slot_targets() -> void:
	var loadout: WeaponLoadout = _make_loadout()

	assert_false(loadout.start_swap(0), "Swapping to the active slot must be rejected")
	assert_false(loadout.start_swap(-1), "Negative index must be rejected")
	assert_false(loadout.start_swap(5), "Out-of-range index must be rejected")
	assert_false(loadout.is_swapping_weapons(), "Rejected swaps must not start a swap")


func test_per_slot_ammo_is_preserved_across_swaps() -> void:
	var loadout: WeaponLoadout = _make_loadout()
	var slot_zero: WeaponState = loadout.get_slot_state(0)

	assert_true(slot_zero.try_fire())
	slot_zero.tick(0.1)
	assert_true(slot_zero.try_fire())
	assert_eq(slot_zero.ammo_in_mag, 30, "Two shots should leave 30 rounds")

	assert_true(loadout.start_swap(1))
	assert_eq(loadout.get_slot_state(0).ammo_in_mag, 30, "Holstered ammo must be preserved")
	loadout.tick(WeaponLoadout.SWAP_SECONDS)

	var slot_one: WeaponState = loadout.get_slot_state(1)
	assert_true(slot_one.try_fire(), "Holstered weapon should be ready to fire once active")
	assert_eq(slot_one.ammo_in_mag, 11, "Hand cannon should have fired one round")

	assert_true(loadout.start_swap(0))
	loadout.tick(WeaponLoadout.SWAP_SECONDS)
	assert_eq(loadout.get_slot_state(0).ammo_in_mag, 30, "First slot ammo must survive holstering")
	assert_eq(loadout.get_slot_state(1).ammo_in_mag, 11, "Second slot ammo must survive holstering")


func test_swap_cancels_active_manual_reload() -> void:
	var loadout: WeaponLoadout = _make_loadout()
	var slot_zero: WeaponState = loadout.get_slot_state(0)

	assert_true(slot_zero.try_fire())
	assert_true(slot_zero.start_reload(), "Reload should start on a partially spent magazine")
	assert_true(slot_zero.is_reloading)

	assert_true(loadout.start_swap(1), "Swap should be allowed during a reload")
	assert_false(slot_zero.is_reloading, "Outgoing manual reload must be cancelled")
	assert_almost_eq(slot_zero.reload_remaining, 0.0, 0.0001, "Reload timer must be cleared")
	assert_eq(slot_zero.ammo_in_mag, 31, "Cancelled reload must not refill the magazine")


func test_swap_cancels_pending_auto_reload() -> void:
	var loadout: WeaponLoadout = _make_loadout()
	var slot_zero: WeaponState = loadout.get_slot_state(0)
	slot_zero.ammo_in_mag = 1

	assert_true(slot_zero.try_fire(), "Final round should fire and arm auto reload")
	assert_true(slot_zero.auto_reload_pending, "Emptying the mag should arm the auto-reload beat")

	assert_true(loadout.start_swap(1))
	assert_false(slot_zero.auto_reload_pending, "Outgoing auto-reload beat must be cancelled")
	assert_almost_eq(slot_zero.auto_reload_remaining, 0.0, 0.0001)


func test_cycle_weapon_advances_and_wraps_slots() -> void:
	var loadout: WeaponLoadout = _make_loadout()

	assert_true(loadout.cycle_weapon(), "Cycle should swap to the next slot")
	assert_eq(loadout.get_active_index(), 1)
	assert_false(loadout.cycle_weapon(), "Cannot cycle while a swap is already in progress")

	loadout.tick(WeaponLoadout.SWAP_SECONDS)
	assert_true(loadout.cycle_weapon(), "Cycle after a completed swap should wrap around")
	assert_eq(loadout.get_active_index(), 0, "Cycling past the last slot wraps to slot 0")


func test_single_slot_loadout_cannot_cycle_or_holster() -> void:
	var weapons: Array[WeaponData] = [HAND_CANNON_DATA]
	var loadout: WeaponLoadout = WeaponLoadout.new(weapons)

	assert_eq(loadout.get_slot_count(), 1)
	assert_null(loadout.get_holstered_state(), "A single-slot loadout has no holstered weapon")
	assert_null(loadout.get_slot_state(3), "Out-of-range slots should return null")
	assert_false(loadout.cycle_weapon(), "A single-slot loadout cannot cycle")


func _make_loadout() -> WeaponLoadout:
	var weapons: Array[WeaponData] = [AUTO_RIFLE_DATA, HAND_CANNON_DATA]
	return WeaponLoadout.new(weapons)
