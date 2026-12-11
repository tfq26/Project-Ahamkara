extends GutTest
## Issue #64: the default weapon cycle includes the playable sniper slot.

const HAND_CANNON_DATA: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")
const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")
const SNIPER_DATA: WeaponData = preload("res://data/weapons/sniper_proto.tres")


func test_default_loadout_cycles_to_sniper_after_existing_weapons() -> void:
	var rig: WeaponRig = WeaponRig.new()
	add_child_autofree(rig)
	var camera: Camera3D = Camera3D.new()
	rig.add_child(camera)
	(
		rig
		. setup(
			[HAND_CANNON_DATA, AUTO_RIFLE_DATA, SNIPER_DATA],
			MovementState.new(),
			null,
			camera,
			null,
			null,
			90.0,
		)
	)

	assert_eq(rig.loadout.get_slot_count(), 3, "Default loadout should have three weapons")
	assert_eq(rig.loadout.get_slot_state(0).data, HAND_CANNON_DATA)
	assert_eq(rig.loadout.get_slot_state(1).data, AUTO_RIFLE_DATA)
	assert_true(rig.cycle_weapon())
	rig.advance(WeaponLoadout.SWAP_SECONDS)
	assert_eq(rig.loadout.get_active_index(), 1)
	assert_eq(rig.weapon_state.data, AUTO_RIFLE_DATA)

	assert_true(rig.cycle_weapon())
	rig.advance(WeaponLoadout.SWAP_SECONDS)
	assert_eq(rig.loadout.get_active_index(), 2)
	assert_eq(rig.weapon_state.data, SNIPER_DATA)
	assert_eq(rig.weapon_viewmodel, rig.sniper_viewmodel)
	assert_eq(rig.get_zoom_access().max_zoom, 8.0)
	assert_eq(rig.weapon_state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_true(rig.weapon_state.toggle_element())
	assert_eq(rig.weapon_state.get_active_damage_type(), DamageType.Type.MECH)
	assert_true(rig.weapon_state.toggle_element())
	assert_eq(rig.weapon_state.get_active_damage_type(), DamageType.Type.DOPPLER)


func test_custom_primary_data_keeps_sniper_slot_in_loadout() -> void:
	var custom_primary: WeaponData = HAND_CANNON_DATA.duplicate() as WeaponData
	var custom_secondary: WeaponData = AUTO_RIFLE_DATA.duplicate() as WeaponData
	var rig: WeaponRig = WeaponRig.new()
	add_child_autofree(rig)
	var camera: Camera3D = Camera3D.new()
	rig.add_child(camera)
	(
		rig
		. setup(
			[custom_primary, custom_secondary, SNIPER_DATA],
			MovementState.new(),
			null,
			camera,
			null,
			null,
			90.0,
		)
	)

	assert_eq(rig.loadout.get_slot_count(), 3, "Custom primary should keep three weapons")
	assert_eq(rig.loadout.get_slot_state(0).data, custom_primary)
	assert_eq(rig.loadout.get_slot_state(1).data, custom_secondary)
	assert_eq(rig.loadout.get_slot_state(2).data, SNIPER_DATA)
