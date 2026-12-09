extends GutTest
## Unit tests for 2.1a: DamageType matrix, HealthShieldComponent, PlayerVitals,
## WeaponState element toggle, and data resource validation.

const HAND_CANNON_PATH: String = "res://data/weapons/hand_cannon_proto.tres"
const AUTO_RIFLE_PATH: String = "res://data/weapons/auto_rifle_proto.tres"
const FRAG_GRENADE_PATH: String = "res://data/abilities/frag_grenade.tres"

var _magnum_data: WeaponData
var _ar_data: WeaponData
var _grenade_data: AbilityData


func before_all() -> void:
	_magnum_data = load(HAND_CANNON_PATH) as WeaponData
	_ar_data = load(AUTO_RIFLE_PATH) as WeaponData
	_grenade_data = load(FRAG_GRENADE_PATH) as AbilityData


# ----- DamageType ---------------------------------------------------------


func test_damage_type_valid_label_color() -> void:
	assert_true(DamageType.is_valid(DamageType.Type.MECH))
	assert_true(DamageType.is_valid(DamageType.Type.PHOTON))
	assert_true(DamageType.is_valid(DamageType.Type.DOPPLER))
	assert_false(DamageType.is_valid(-1))
	assert_false(DamageType.is_valid(99))

	assert_eq(DamageType.label_for(DamageType.Type.MECH), "MECH")
	assert_eq(DamageType.label_for(DamageType.Type.PHOTON), "PHOTON")
	assert_eq(DamageType.label_for(DamageType.Type.DOPPLER), "DOPPLER")

	var col: Color = DamageType.color_for(DamageType.Type.MECH)
	assert_eq(col, Color(0.35, 0.92, 1.0))


func test_multiplier_match_and_mismatch() -> void:
	# Match on shield: 2.0x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.PHOTON, DamageType.Type.PHOTON, true),
		2.0,
		0.0001,
	)
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.DOPPLER, DamageType.Type.DOPPLER, true),
		2.0,
		0.0001,
	)
	# Mismatch on shield: 0.8x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.PHOTON, DamageType.Type.DOPPLER, true),
		0.8,
		0.0001,
	)
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.DOPPLER, DamageType.Type.PHOTON, true),
		0.8,
		0.0001,
	)


func test_multiplier_mech_and_flesh() -> void:
	# Mech vs unshielded = 1.05x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.MECH, DamageType.Type.MECH, false),
		DamageType.MECH_FLESH_MULTIPLIER,
		0.0001,
	)
	# Photon/Doppler vs unshielded = 1.0x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.PHOTON, DamageType.Type.PHOTON, false),
		1.0,
		0.0001,
	)
	# Mech vs any active shield = 1.0x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.MECH, DamageType.Type.PHOTON, true),
		1.0,
		0.0001,
	)
	# Non-Mech vs Mech shield = 1.0x
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.PHOTON, DamageType.Type.MECH, true),
		1.0,
		0.0001,
	)


# ----- HealthShieldComponent: setup & edge cases ---------------------------


func test_hsc_configure_reset_and_lifecycle() -> void:
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	assert_eq(hsc.max_health, 150.0)
	assert_true(hsc.is_alive())
	assert_false(hsc.has_shield())

	hsc.configure(200.0, 100.0, DamageType.Type.PHOTON, 3.0, 50.0, true)
	assert_eq(hsc.max_health, 200.0)
	assert_eq(hsc.max_shield, 100.0)
	assert_eq(hsc.shield_type, DamageType.Type.PHOTON)
	assert_true(hsc.allow_shield_bleedthrough)
	assert_true(hsc.has_shield())

	hsc.current_health = 10.0
	hsc.current_shield = 0.0
	hsc.is_immune = true
	hsc.reset()
	assert_eq(hsc.current_health, 200.0)
	assert_eq(hsc.current_shield, 100.0)
	assert_false(hsc.is_immune)


# ----- HealthShieldComponent: shield absorption & bleedthrough --------------


func test_hsc_shield_absorption_and_bleedthrough() -> void:
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	hsc.configure(100.0, 50.0, DamageType.Type.PHOTON)

	# Photon vs Photon = 2.0x: 20 * 2.0 = 40 shield damage
	var result: Dictionary = hsc.apply_damage(20.0, DamageType.Type.PHOTON)
	assert_true(result["accepted"])
	assert_eq(result["shield_damage"], 40.0)
	assert_eq(result["health_damage"], 0.0)
	assert_eq(hsc.current_shield, 10.0)

	# Next hit pops shield cleanly (no bleedthrough)
	result = hsc.apply_damage(15.0, DamageType.Type.PHOTON)
	assert_true(result["shield_broken"])
	assert_eq(hsc.current_shield, 0.0)
	assert_eq(hsc.current_health, 100.0)

	# --- Bleedthrough variant ---
	var hsc2: HealthShieldComponent = HealthShieldComponent.new()
	hsc2.configure(100.0, 10.0, DamageType.Type.PHOTON, 2.5, 40.0, true)
	# 15 * 2.0 = 30 effective -> 10 absorbed, 20 overflows
	result = hsc2.apply_damage(15.0, DamageType.Type.PHOTON)
	assert_true(result["shield_broken"])
	assert_eq(result["shield_damage"], 10.0)
	assert_gt(result["health_damage"], 0.0)
	assert_lt(hsc2.current_health, 100.0)


# ----- HealthShieldComponent: ricochet & crits ------------------------------


func test_hsc_ricochet_and_crits() -> void:
	# Ricochet: Mech attack vs Mech shield
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	hsc.configure(100.0, 80.0, DamageType.Type.MECH)
	var result: Dictionary = hsc.apply_damage(10.0, DamageType.Type.MECH)
	assert_true(result["ricochet_hint"])

	# No ricochet on mismatch
	hsc.configure(100.0, 80.0, DamageType.Type.PHOTON)
	result = hsc.apply_damage(10.0, DamageType.Type.MECH)
	assert_false(result["ricochet_hint"])

	# No ricochet when shield pops
	hsc.configure(100.0, 5.0, DamageType.Type.MECH)
	result = hsc.apply_damage(20.0, DamageType.Type.MECH)
	assert_true(result["shield_broken"])
	assert_false(result["ricochet_hint"])

	# Critical hit on health
	hsc.configure(100.0, 0.0)
	result = hsc.apply_damage(20.0, DamageType.Type.MECH, true, 2.0)
	assert_true(result["is_crit"])
	assert_almost_eq(result["health_damage"], 20.0 * 1.05 * 2.0, 0.001)


# ----- HealthShieldComponent: immunity & dead target -----------------------


func test_hsc_immune_and_dead_reject() -> void:
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	hsc.is_immune = true
	var result: Dictionary = hsc.apply_damage(50.0)
	assert_false(result["accepted"])
	assert_true(result["immune"])

	hsc.is_immune = false
	hsc.current_health = 0.0
	result = hsc.apply_damage(50.0)
	assert_false(result["accepted"])
	assert_false(result["immune"])

	result = hsc.apply_damage(-10.0)
	assert_false(result["accepted"])


# ----- HealthShieldComponent: recharge --------------------------------------


func test_hsc_recharge_and_shave() -> void:
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	hsc.configure(100.0, 50.0, DamageType.Type.MECH, 2.0, 25.0)
	hsc.apply_damage(5.0, DamageType.Type.MECH)
	assert_eq(hsc.current_shield, 45.0)
	assert_eq(hsc.recharge_delay_remaining, 2.0)

	# Still in delay after 1s
	hsc.step(1.0)
	assert_eq(hsc.current_shield, 45.0)
	assert_almost_eq(hsc.recharge_delay_remaining, 1.0, 0.001)

	# After another 1s, delay expires and recharge kicks in
	hsc.step(1.0)
	assert_almost_eq(hsc.current_shield, 50.0, 0.001)
	assert_false(hsc.is_recharging())

	# Shave test
	hsc.apply_damage(5.0, DamageType.Type.MECH)
	assert_eq(hsc.recharge_delay_remaining, 2.0)
	hsc.shave_recharge_delay(0.4)
	assert_almost_eq(hsc.recharge_delay_remaining, 1.6, 0.001)
	hsc.shave_recharge_delay(9.0)
	assert_eq(hsc.recharge_delay_remaining, 0.0)


# ----- HealthShieldComponent: heal ------------------------------------------


func test_hsc_heal() -> void:
	var hsc: HealthShieldComponent = HealthShieldComponent.new()
	hsc.configure(100.0, 0.0)
	hsc.current_health = 50.0
	var healed: float = hsc.heal_health(30.0)
	assert_eq(healed, 30.0)
	assert_eq(hsc.current_health, 80.0)
	var over_healed: float = hsc.heal_health(999.0)
	assert_eq(over_healed, 20.0)
	assert_eq(hsc.current_health, 100.0)

	# Dead target rejects heal
	hsc.current_health = 0.0
	assert_eq(hsc.heal_health(50.0), 0.0)


# ----- PlayerVitals --------------------------------------------------------


func test_vitals_defaults_and_shield_recharge() -> void:
	var vitals: PlayerVitals = PlayerVitals.new()
	assert_eq(vitals.get_max_health(), 100.0)
	assert_eq(vitals.get_max_shield(), 80.0)
	assert_eq(vitals.get_shield_type(), DamageType.Type.MECH)
	assert_true(vitals.is_alive())
	assert_false(vitals.is_recharging())

	# Shield recharges after delay
	vitals.take_damage(5.0, DamageType.Type.MECH)  # 5 dmg at 1.0x
	assert_almost_eq(vitals.get_shield(), 75.0, 0.001)
	vitals.step(2.0)
	assert_eq(vitals.get_shield(), 75.0, "No regen during delay")
	vitals.step(1.0)
	assert_gt(vitals.get_shield(), 75.0)

	# No passive HP regen
	vitals.component.current_health = 50.0
	vitals.step(10.0)
	assert_eq(vitals.get_health(), 50.0)


func test_vitals_active_vent_siphon() -> void:
	var vitals: PlayerVitals = PlayerVitals.new()
	vitals.take_damage(10.0, DamageType.Type.MECH)
	assert_almost_eq(vitals.component.recharge_delay_remaining, 2.5, 0.001)

	# Hit shave
	vitals.on_enemy_hit(false, false)
	assert_almost_eq(vitals.component.recharge_delay_remaining, 2.1, 0.001)

	# Break shave (1.2s)
	vitals.on_enemy_hit(true, false)
	assert_almost_eq(vitals.component.recharge_delay_remaining, 0.9, 0.001)

	# Kill heals 25 HP + shaves break (1.2s)
	vitals.component.current_health = 40.0
	vitals.on_enemy_hit(false, true)
	assert_almost_eq(vitals.get_health(), 65.0, 0.001)
	# Kill also applies break shave (1.2s on top of whatever delay is left)
	# After previous shaves, delay was ~0.9; on kill break shave floors at 0.
	assert_almost_eq(vitals.component.recharge_delay_remaining, 0.0, 0.001)


func test_vitals_reset() -> void:
	var vitals: PlayerVitals = PlayerVitals.new()
	vitals.component.current_health = 10.0
	vitals.component.current_shield = 5.0
	vitals.reset()
	assert_eq(vitals.get_health(), 100.0)
	assert_eq(vitals.get_shield(), 80.0)


# ----- WeaponState: element toggle -----------------------------------------


func test_magnum_rejects_element_toggle() -> void:
	var state: WeaponState = WeaponState.new(_magnum_data)
	assert_false(_magnum_data.supports_element_toggle, "Magnum must not support toggle")
	assert_false(state.toggle_element(), "Toggle must fail on Magnum")
	assert_false(state.is_alt_element_active())
	assert_eq(state.active_element_slot, 0)
	assert_eq(state.get_active_damage_type(), DamageType.Type.MECH)


func test_ar_toggle_damage_type_and_rates() -> void:
	var state: WeaponState = WeaponState.new(_ar_data)
	assert_true(_ar_data.supports_element_toggle)

	# Default: Photon (primary)
	assert_eq(state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_almost_eq(state.get_effective_fire_rate_rps(), 10.0, 0.001)
	assert_almost_eq(state.get_effective_damage(), 20.0, 0.001)
	assert_almost_eq(state.get_effective_spread_scale(), 1.0, 0.001)
	assert_almost_eq(state.get_effective_crit_multiplier(), 1.45, 0.001)

	# Toggle to alt = Doppler
	assert_true(state.toggle_element())
	assert_true(state.is_alt_element_active())
	assert_eq(state.active_element_slot, 1)
	assert_eq(state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_almost_eq(state.get_effective_fire_rate_rps(), 7.5, 0.001)
	assert_almost_eq(state.get_effective_damage(), 20.0 * 1.25, 0.001)
	assert_almost_eq(state.get_effective_spread_scale(), 1.35, 0.001)

	# Toggle back
	assert_true(state.toggle_element())
	assert_false(state.is_alt_element_active())
	assert_eq(state.active_element_slot, 0)


func test_element_toggle_affects_fire_cadence() -> void:
	var data: WeaponData = WeaponData.new()
	data.mag_size = 10
	data.fire_rate_rps = 10.0
	data.supports_element_toggle = true
	data.alt_fire_rate_rps = 2.0
	data.alt_damage_scale = 1.0
	data.alt_spread_scale = 1.0
	var state: WeaponState = WeaponState.new(data)

	state.try_fire()
	assert_almost_eq(state.cooldown_remaining, 0.1, 0.001, "1/10.0 = 0.1s")
	state.tick(0.1)

	state.toggle_element()
	state.try_fire()
	assert_almost_eq(state.cooldown_remaining, 0.5, 0.001, "1/2.0 = 0.5s")


# ----- Data resource validation ---------------------------------------------


func test_tres_resources_pass_validation() -> void:
	var errors: PackedStringArray = _magnum_data.validate()
	assert_eq(errors.size(), 0, "Hand cannon fails: " + ", ".join(errors))

	errors = _ar_data.validate()
	assert_eq(errors.size(), 0, "Auto rifle fails: " + ", ".join(errors))

	errors = _grenade_data.validate()
	assert_eq(errors.size(), 0, "Frag grenade fails: " + ", ".join(errors))


func test_weapon_data_rejects_invalid_fields() -> void:
	var data: WeaponData = WeaponData.new()
	data.damage_type = 99
	var errors: PackedStringArray = data.validate()
	assert_gt(errors.size(), 0, "Must reject invalid damage_type")

	data = WeaponData.new()
	data.supports_element_toggle = true
	data.alt_damage_type = 42
	data.alt_fire_rate_rps = -1.0
	data.alt_damage_scale = -1.0
	data.alt_spread_scale = -1.0
	errors = data.validate()
	assert_gt(errors.size(), 0, "Must reject invalid alt fields")


func test_ability_data_rejects_invalid_fields() -> void:
	var data: AbilityData = AbilityData.new()
	data.damage_type = 42
	var errors: PackedStringArray = data.validate()
	assert_gt(errors.size(), 0, "Must reject invalid damage_type")

	data = AbilityData.new()
	data.self_damage_scale = -0.1
	errors = data.validate()
	assert_gt(errors.size(), 0, "Must reject negative self_damage_scale")
