extends GutTest
## Issue #53: sniper data, three-element cycling, viewmodel, and ADS integration.

const SNIPER_DATA: WeaponData = preload("res://data/weapons/sniper_proto.tres")
const SNIPER_VIEWMODEL_DATA: ViewmodelData = preload("res://data/weapons/sniper_viewmodel.tres")
const SNIPER_SCENE: PackedScene = preload("res://scenes/weapons/sniper_viewmodel.tscn")
const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")
const HAND_CANNON_DATA: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")


func test_sniper_resources_load_and_validate() -> void:
	assert_not_null(SNIPER_DATA, "sniper_proto.tres should load as WeaponData")
	assert_true(SNIPER_DATA.validate().is_empty(), ", ".join(SNIPER_DATA.validate()))
	assert_false(SNIPER_DATA.is_automatic, "Sniper must be semi-automatic")
	assert_true(SNIPER_DATA.supports_element_toggle, "Sniper must support energy cycling")

	assert_not_null(SNIPER_VIEWMODEL_DATA, "sniper_viewmodel.tres should load")
	assert_true(
		SNIPER_VIEWMODEL_DATA.validate().is_empty(),
		", ".join(SNIPER_VIEWMODEL_DATA.validate()),
	)
	assert_almost_eq(
		SNIPER_VIEWMODEL_DATA.ads_fov_zoom_factor,
		1.0,
		0.0001,
		"Sniper ADS must start at true 1x before the zoom helper is applied",
	)


func test_energy_cycle_visits_photon_mech_doppler_and_wraps() -> void:
	var state: WeaponState = WeaponState.new(SNIPER_DATA)

	assert_eq(state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.MECH)
	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_eq(state.active_element_slot, 0, "Cycle must wrap to the first slot")


func test_auto_rifle_keeps_its_two_element_cycle() -> void:
	var state: WeaponState = WeaponState.new(AUTO_RIFLE_DATA)

	assert_eq(state.get_active_damage_type(), DamageType.Type.PHOTON)
	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.DOPPLER)
	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.PHOTON)


func test_sniper_uses_shared_damage_rules() -> void:
	var state: WeaponState = WeaponState.new(SNIPER_DATA)

	assert_true(state.toggle_element())
	assert_eq(state.get_active_damage_type(), DamageType.Type.MECH)
	assert_almost_eq(
		state.get_effective_damage(),
		SNIPER_DATA.damage * SNIPER_DATA.alt_damage_scale,
		0.0001,
		"Non-primary elements must use the shared alt damage modifier",
	)
	assert_almost_eq(
		DamageType.multiplier_for(DamageType.Type.MECH, DamageType.Type.PHOTON, true),
		1.0,
		0.0001,
		"Mech must stay neutral against shielded targets",
	)


func test_sniper_viewmodel_scene_has_scope_and_required_nodes() -> void:
	var viewmodel: WeaponViewmodel = SNIPER_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)

	assert_not_null(viewmodel.get_node_or_null("Pivot"), "Pivot should exist")
	assert_not_null(viewmodel.get_node_or_null("Pivot/Slide"), "Bolt slide should exist")
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/Slide/RearStatusStrip"),
		"Status strip should exist on the bolt",
	)
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/OpticReticleDot"),
		"Scope reticle should exist",
	)
	assert_not_null(viewmodel.get_node_or_null("Pivot/MuzzlePoint"), "Muzzle point should exist")
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/ElementVisuals"), "Element visuals should exist"
	)
	assert_not_null(viewmodel.first_person_arms, "Sniper should include first-person arms")
	assert_eq(viewmodel.data, SNIPER_VIEWMODEL_DATA, "Scene should bind its own viewmodel data")


func test_sniper_ads_zoom_drives_camera_and_sensitivity() -> void:
	var controller: FpsController = _make_sniper_controller()
	assert_true(controller.switch_weapon(1), "Sniper must be slot 1 for this test")
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)

	controller.set_aiming(true)
	controller.advance_ads(1.0)
	assert_true(controller.is_aiming())

	controller.weapon_rig.get_zoom_access().set_zoom(1.0)
	controller.advance_ads(1.0)
	var sensitivity_at_1x: float = controller.get_effective_look_multiplier()
	assert_almost_eq(controller.camera.fov, 90.0, 0.05, "1x ADS should keep base FOV")

	controller.weapon_rig.get_zoom_access().set_zoom(8.0)
	controller.advance_ads(1.0)
	var sensitivity_at_8x: float = controller.get_effective_look_multiplier()
	assert_almost_eq(controller.camera.fov, 90.0 / 8.0, 0.05, "8x ADS should narrow FOV")
	assert_lt(sensitivity_at_8x, sensitivity_at_1x, "8x sensitivity must be lower than 1x")


func test_zoom_input_routes_through_weapon_rig() -> void:
	var controller: FpsController = _make_sniper_controller()
	assert_true(controller.switch_weapon(1))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	controller.set_aiming(true)
	controller.advance_ads(1.0)

	assert_true(
		controller.weapon_rig.get_zoom_access().handle_wheel(1),
		"Wheel up should be consumed while aiming"
	)
	assert_gt(controller.get_zoom_level(), 1.0, "Wheel input should zoom the sniper")
	assert_true(controller.weapon_rig.get_zoom_access().update_stick(-1.0, 0.25))
	assert_gt(controller.get_zoom_level(), 1.0, "Stick input should keep zooming")


func _make_sniper_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = HAND_CANNON_DATA
	controller.secondary_weapon_data = SNIPER_DATA
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	var viewmodel: WeaponViewmodel = SNIPER_SCENE.instantiate() as WeaponViewmodel
	viewmodel.name = "AutoRifleViewmodel"
	camera.add_child(viewmodel)
	controller.add_child(pivot)

	add_child_autofree(controller)
	viewmodel.set_process(false)
	return controller
