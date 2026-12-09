extends GutTest
## Unit and invariant coverage for Issue #3 Magnum Smart-Link ADS.

const VIEWMODEL_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const VIEWMODEL_DATA: ViewmodelData = preload("res://data/weapons/magnum_viewmodel.tres")


func test_aim_action_is_registered_with_mouse_and_trigger() -> void:
	assert_true(InputMap.has_action(&"aim"), "InputMap should define the aim action")

	var has_right_mouse: bool = false
	var has_left_trigger: bool = false
	for event: InputEvent in InputMap.action_get_events(&"aim"):
		if event is InputEventMouseButton:
			var mouse_event: InputEventMouseButton = event as InputEventMouseButton
			if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
				has_right_mouse = true
		elif event is InputEventJoypadMotion:
			var joy_event: InputEventJoypadMotion = event as InputEventJoypadMotion
			if (
				joy_event.axis == JOY_AXIS_TRIGGER_LEFT
				and is_equal_approx(joy_event.axis_value, 1.0)
			):
				has_left_trigger = true

	assert_true(has_right_mouse, "aim should be bound to Right Mouse Button")
	assert_true(has_left_trigger, "aim should be bound to Controller Left Trigger")


func test_viewmodel_blends_hip_to_ads_and_reload_overrides() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var pivot: Node3D = viewmodel.get_node("Pivot") as Node3D
	assert_not_null(pivot)

	viewmodel.set_aiming(true)
	viewmodel.step_animation(0.5)
	assert_almost_eq(viewmodel.get_ads_blend(), 1.0, 0.001)
	assert_almost_eq(pivot.position.x, viewmodel.data.ads_position.x, 0.002)
	assert_almost_eq(pivot.position.y, viewmodel.data.ads_position.y, 0.003)
	assert_almost_eq(pivot.position.z, viewmodel.data.ads_position.z, 0.002)

	viewmodel.set_aiming(false)
	viewmodel.step_animation(0.5)
	assert_almost_eq(viewmodel.get_ads_blend(), 0.0, 0.001)
	assert_almost_eq(pivot.position.x, viewmodel.data.hip_position.x, 0.002)
	assert_almost_eq(pivot.position.y, viewmodel.data.hip_position.y, 0.003)
	assert_almost_eq(pivot.position.z, viewmodel.data.hip_position.z, 0.002)

	viewmodel.set_aiming(true)
	viewmodel.step_animation(0.5)
	assert_almost_eq(viewmodel.get_ads_blend(), 1.0, 0.001)
	viewmodel.set_reloading(true)
	viewmodel.step_animation(0.5)
	assert_almost_eq(
		viewmodel.get_ads_blend(),
		0.0,
		0.001,
		"Reload should smoothly override ADS back to hip",
	)


func test_fps_controller_ads_fov_sensitivity_reload_and_pause_reset() -> void:
	var controller: FpsController = _make_controller_with_viewmodel()
	var settings: PlayerSettings = PlayerSettings.new()
	settings.fov_degrees = 90.0
	settings.ads_sensitivity_multiplier = 0.6
	controller.apply_settings(settings)
	watch_signals(controller)

	assert_almost_eq(controller.camera.fov, 90.0, 0.001)
	controller.set_aiming(true)
	controller.advance_ads(1.0)

	var zoom_factor: float = controller.weapon_viewmodel.data.ads_fov_zoom_factor
	assert_almost_eq(controller.camera.fov, 90.0 / zoom_factor, 0.01)
	assert_almost_eq(controller.get_effective_look_multiplier(), 0.6, 0.0001)
	assert_true(controller.is_aiming())
	assert_signal_emitted(controller, "ads_changed")

	assert_true(controller.fire_weapon(), "Shot should consume ammo so reload can start")
	controller.set_aiming(true)
	controller.advance_ads(1.0)
	assert_true(controller.reload_weapon(), "Reload should start with a partial magazine")
	assert_false(controller.is_aiming(), "Starting reload should immediately drop ADS")
	controller.advance_ads(1.0)
	assert_almost_eq(controller.get_ads_blend(), 0.0, 0.001)
	assert_almost_eq(controller.camera.fov, 90.0, 0.01)

	controller.advance_weapon(1.0)
	controller.set_aiming(true)
	controller.advance_ads(1.0)
	assert_true(controller.is_aiming())
	controller.on_resumed_from_pause()
	assert_false(controller.is_aiming(), "Pause/resume should reset ADS")
	assert_almost_eq(controller.get_ads_blend(), 0.0, 0.001)
	assert_true(controller.is_jump_suppressed(), "Resume should suppress a held Cross/A jump")


func test_combat_hud_ads_fades_crosshair_but_keeps_hitmarker() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)

	hud.on_ads_changed(1.0, true)
	assert_almost_eq(hud.get_crosshair_alpha(), 0.0, 0.0001)

	hud.on_shot_fired(true)
	assert_true(hud.is_hitmarker_visible(), "Hitmarker must stay visible while aimed")

	hud.on_ads_changed(0.0, false)
	assert_almost_eq(hud.get_crosshair_alpha(), 1.0, 0.0001)


func test_magnum_ads_resource_validates_and_optic_is_hollow() -> void:
	assert_true(
		VIEWMODEL_DATA.validate().is_empty(),
		"Magnum viewmodel data should validate: %s" % ", ".join(VIEWMODEL_DATA.validate()),
	)

	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var housing: Node3D = viewmodel.get_node_or_null("Pivot/OpticHousing") as Node3D
	assert_not_null(housing, "OpticHousing should exist")
	assert_false(housing is MeshInstance3D, "OpticHousing should be a hollow Node3D frame")

	for part_name: String in ["Base", "LeftWall", "RightWall", "TopBar"]:
		var part: MeshInstance3D = housing.get_node_or_null(part_name) as MeshInstance3D
		assert_not_null(part, "OpticHousing should contain %s" % part_name)
		if part != null:
			assert_eq(
				part.cast_shadow,
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"%s should not cast shadows" % part_name,
			)

	var lens: MeshInstance3D = viewmodel.get_node_or_null("Pivot/OpticLens") as MeshInstance3D
	assert_not_null(lens, "OpticLens should exist")
	var lens_material: StandardMaterial3D = lens.material_override as StandardMaterial3D
	assert_not_null(lens_material, "OpticLens should use a StandardMaterial3D")
	assert_eq(lens_material.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert_almost_eq(lens_material.albedo_color.a, 0.14, 0.001)
	assert_eq(lens.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var reticle: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
	)
	assert_not_null(reticle, "OpticReticleDot should exist")
	assert_true(reticle.position.is_equal_approx(Vector3(0.0, 0.07, -0.025)))
	assert_eq(reticle.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _make_viewmodel() -> WeaponViewmodel:
	var viewmodel: WeaponViewmodel = VIEWMODEL_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	viewmodel.set_process(false)
	return viewmodel


func _make_controller_with_viewmodel() -> FpsController:
	var data: WeaponData = WeaponData.new()
	data.weapon_id = &"test_magnum_ads"
	data.display_name = "Test Magnum ADS"
	data.damage = 40.0
	data.fire_rate_rps = 10.0
	data.mag_size = 12
	data.reload_seconds = 0.5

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
