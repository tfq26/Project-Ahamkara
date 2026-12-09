extends GutTest

const TEST_MAG_SIZE: int = 2
const TEST_FIRE_RATE: float = 10.0
const TEST_RELOAD_SECONDS: float = 0.5
const VIEWMODEL_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const VIEWMODEL_DATA: ViewmodelData = preload("res://data/weapons/magnum_viewmodel.tres")


func test_magnum_viewmodel_resource_loads_and_validates() -> void:
	var data: ViewmodelData = VIEWMODEL_DATA
	assert_not_null(data)
	assert_true(data.validate().is_empty(), "Magnum viewmodel data should be valid")


func test_magnum_viewmodel_scene_has_expected_parts_and_safe_reach() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()

	assert_not_null(viewmodel.get_node_or_null("Pivot"), "Pivot should exist")
	assert_not_null(viewmodel.get_node_or_null("Pivot/Slide"), "Slide should exist")
	assert_not_null(viewmodel.get_node_or_null("Pivot/OpticHousing"), "OpticHousing should exist")
	var muzzle_point: Marker3D = viewmodel.get_node_or_null("Pivot/MuzzlePoint") as Marker3D
	assert_not_null(muzzle_point, "MuzzlePoint should exist")
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashMesh"),
		"MuzzleFlashMesh should exist"
	)
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashLight"),
		"MuzzleFlashLight should exist"
	)

	var horizontal_reach: float = (
		Vector2(muzzle_point.global_position.x, muzzle_point.global_position.z).length()
	)
	assert_lt(
		horizontal_reach, 0.39, "MuzzlePoint should stay inside the 0.40m capsule-safe envelope"
	)


func test_firing_applies_recoil_slide_and_muzzle_flash_then_recovers() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()

	viewmodel.trigger_shot()
	assert_gt(viewmodel.get_recoil_pitch_deg(), 0.0, "Shot should kick pitch up")
	assert_gt(viewmodel.get_recoil_offset_z(), 0.0, "Shot should kick the viewmodel back")
	assert_gt(viewmodel.get_slide_offset_z(), 0.0, "Shot should blow the slide back")
	assert_true(viewmodel.is_muzzle_flash_active(), "Muzzle flash should be active")

	viewmodel.step_animation(0.06)
	assert_false(
		viewmodel.is_muzzle_flash_active(), "Muzzle flash should expire after its duration"
	)

	viewmodel.step_animation(0.37)
	assert_almost_eq(viewmodel.get_recoil_pitch_deg(), 0.0, 0.1, "Recoil pitch should recover")
	assert_almost_eq(viewmodel.get_recoil_offset_z(), 0.0, 0.001, "Recoil offset should recover")
	assert_almost_eq(viewmodel.get_slide_offset_z(), 0.0, 0.001, "Slide should return to battery")


func test_reload_overrides_recoil_tilts_pivot_and_locks_slide() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var pivot: Node3D = viewmodel.get_node("Pivot") as Node3D

	viewmodel.trigger_shot()
	viewmodel.set_reloading(true)
	assert_true(viewmodel.is_reloading())

	viewmodel.step_animation(0.4)
	assert_gt(viewmodel.get_reload_blend(), 0.9, "Reload blend should approach 1.0")
	assert_almost_eq(viewmodel.get_recoil_pitch_deg(), 0.0, 0.1, "Reload should override recoil")
	assert_gt(viewmodel.get_slide_offset_z(), 0.0, "Slide should lock back in reload")
	assert_lt(
		pivot.position.y, viewmodel.data.hip_position.y - 0.02, "Reload should dip the viewmodel"
	)
	assert_gt(absf(pivot.rotation_degrees.z), 5.0, "Reload should cant the viewmodel")

	viewmodel.set_reloading(false)
	assert_false(viewmodel.is_reloading())
	assert_almost_eq(viewmodel.get_slide_offset_z(), 0.0, 0.0001, "Slide should snap forward")

	viewmodel.step_animation(0.4)
	assert_lt(viewmodel.get_reload_blend(), 0.05, "Reload blend should return to 0.0")


func test_low_ammo_turns_reticle_and_rear_status_strip_red() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var rear_status_strip: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/Slide/RearStatusStrip") as MeshInstance3D
	)
	assert_not_null(rear_status_strip, "RearStatusStrip should exist on the back of the slide")
	assert_eq(
		rear_status_strip.cast_shadow,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"RearStatusStrip should not cast shadows"
	)
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/OpticReticleDot"), "OpticReticleDot should stay in place"
	)
	assert_false(viewmodel.is_low_ammo(), "Viewmodel should start in the nominal ammo state")

	var warning_red: Color = Color(1.0, 0.2, 0.2, 1.0)
	viewmodel.set_low_ammo(true)
	assert_true(viewmodel.is_low_ammo(), "Low-ammo state should be tracked")
	assert_true(
		viewmodel.get_reticle_color().is_equal_approx(warning_red),
		"Low ammo should turn the optic reticle red"
	)
	assert_true(
		viewmodel.get_status_strip_color().is_equal_approx(warning_red),
		"Low ammo should turn the rear status strip red"
	)

	var nominal_cyan: Color = Color(0.35, 0.97, 1.0, 1.0)
	viewmodel.set_low_ammo(false)
	assert_false(viewmodel.is_low_ammo(), "Nominal ammo state should be restored")
	assert_true(
		viewmodel.get_reticle_color().is_equal_approx(nominal_cyan),
		"Nominal ammo should restore the cyan optic reticle"
	)
	assert_true(
		viewmodel.get_status_strip_color().is_equal_approx(nominal_cyan),
		"Nominal ammo should restore the cyan rear status strip"
	)


func test_controller_drives_viewmodel_and_camera_kick_with_signals_intact() -> void:
	var controller: FpsController = _make_controller_with_viewmodel(_make_weapon_data())
	var viewmodel: WeaponViewmodel = controller.weapon_viewmodel
	watch_signals(controller)

	assert_not_null(viewmodel, "Controller should resolve the viewmodel child")
	assert_true(controller.fire_weapon(), "First shot should succeed")
	assert_signal_emitted_with_parameters(controller, "shot_fired", [false])
	assert_signal_emitted_with_parameters(
		controller, "ammo_changed", [TEST_MAG_SIZE - 1, TEST_MAG_SIZE, false]
	)
	assert_gt(viewmodel.get_recoil_pitch_deg(), 0.0, "Viewmodel should receive the shot")
	assert_true(viewmodel.is_muzzle_flash_active(), "Viewmodel flash should fire")
	assert_gt(controller.get_camera_kick_deg(), 0.0, "Camera should kick on shot")

	viewmodel.step_animation(0.06)
	assert_false(viewmodel.is_muzzle_flash_active(), "Viewmodel flash should expire")

	controller._update_camera_kick(0.5)
	assert_almost_eq(controller.get_camera_kick_deg(), 0.0, 0.05, "Camera kick should recover")

	assert_true(controller.reload_weapon(), "Reload should start")
	assert_true(viewmodel.is_reloading(), "Viewmodel should enter reload")
	viewmodel.step_animation(0.4)
	assert_gt(viewmodel.get_reload_blend(), 0.9, "Viewmodel reload should blend in")
	assert_gt(viewmodel.get_slide_offset_z(), 0.0, "Viewmodel slide should lock back")

	controller.advance_weapon(TEST_RELOAD_SECONDS)
	assert_false(viewmodel.is_reloading(), "Viewmodel should leave reload")
	viewmodel.step_animation(0.4)
	assert_lt(viewmodel.get_reload_blend(), 0.05, "Viewmodel should return to hip")
	assert_almost_eq(viewmodel.get_slide_offset_z(), 0.0, 0.001, "Viewmodel slide should return")


func _make_viewmodel() -> WeaponViewmodel:
	var viewmodel: WeaponViewmodel = VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	viewmodel.set_process(false)
	return viewmodel


func _make_weapon_data() -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.weapon_id = &"test_hand_cannon"
	data.display_name = "Test Hand Cannon"
	data.damage = 40.0
	data.fire_rate_rps = TEST_FIRE_RATE
	data.mag_size = TEST_MAG_SIZE
	data.reload_seconds = TEST_RELOAD_SECONDS
	return data


func _make_controller_with_viewmodel(data: WeaponData) -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.weapon_data = data
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)

	var viewmodel: WeaponViewmodel = VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	viewmodel.name = "WeaponViewmodel"
	camera.add_child(viewmodel)
	controller.add_child(pivot)

	add_child_autofree(controller)
	viewmodel.set_process(false)
	return controller
