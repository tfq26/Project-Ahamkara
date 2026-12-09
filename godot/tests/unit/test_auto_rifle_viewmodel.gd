extends GutTest
## Scene and behavior coverage for the Milestone 1.4b auto rifle viewmodel.

const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const EXPECTED_RETICLE_POSITION: Vector3 = Vector3(0.0, 0.078, -0.04)
const EXPECTED_ADS_POSITION: Vector3 = Vector3(0.0, -0.078, -0.19)
const NOMINAL_CYAN: Color = Color(0.35, 0.97, 1.0, 1.0)
const WARNING_RED: Color = Color(1.0, 0.2, 0.2, 1.0)


func test_scene_has_required_nodes_and_carbine_silhouette() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()

	assert_not_null(viewmodel.get_node_or_null("Pivot"), "Pivot should exist")
	assert_not_null(viewmodel.get_node_or_null("Pivot/Slide"), "Slide should exist")
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/OpticReticleDot"),
		"OpticReticleDot should exist",
	)
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/Slide/RearStatusStrip"),
		"RearStatusStrip should exist on the bolt",
	)
	assert_not_null(
		viewmodel.get_node_or_null("Pivot/MuzzlePoint"),
		"MuzzlePoint should exist at the barrel tip",
	)

	for part_name: String in [
		"Receiver",
		"Handguard",
		"Barrel",
		"Foregrip",
		"MagazineWell",
		"Magazine",
		"Stock",
		"Grip",
	]:
		var part: MeshInstance3D = (
			viewmodel.get_node_or_null("Pivot/%s" % part_name) as MeshInstance3D
		)
		assert_not_null(part, "Auto rifle should include %s" % part_name)

	var optic_housing: Node3D = viewmodel.get_node_or_null("Pivot/OpticHousing") as Node3D
	assert_not_null(optic_housing, "OpticHousing should exist")
	assert_false(optic_housing is MeshInstance3D, "OpticHousing should be a hollow frame")
	for part_name: String in ["Base", "TopBar", "LeftWall", "RightWall"]:
		assert_not_null(
			optic_housing.get_node_or_null(part_name),
			"OpticHousing should contain %s" % part_name,
		)

	assert_not_null(viewmodel.get_node_or_null("Pivot/OpticLens"), "OpticLens should exist")
	var reticle: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
	)
	assert_true(reticle.position.is_equal_approx(EXPECTED_RETICLE_POSITION))


func test_all_viewmodel_meshes_disable_shadows_and_muzzle_flash_starts_hidden() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()

	assert_gt(
		_assert_meshes_have_shadows_disabled(viewmodel),
		0,
		"The viewmodel should contain meshes",
	)
	var flash_mesh: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashMesh") as MeshInstance3D
	)
	var flash_light: OmniLight3D = (
		viewmodel.get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashLight") as OmniLight3D
	)
	assert_not_null(flash_mesh, "MuzzleFlashMesh should exist")
	assert_not_null(flash_light, "MuzzleFlashLight should exist")
	assert_false(flash_mesh.visible, "Muzzle flash mesh should start hidden")
	assert_false(flash_light.visible, "Muzzle flash light should start hidden")


func test_trigger_shot_drives_recoil_bolt_and_muzzle_flash() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var slide: Node3D = viewmodel.get_node_or_null("Pivot/Slide") as Node3D
	var slide_rest_z: float = slide.position.z

	viewmodel.trigger_shot()
	assert_gt(viewmodel.get_recoil_pitch_deg(), 0.0, "A shot should kick pitch up")
	assert_gt(viewmodel.get_recoil_offset_z(), 0.0, "A shot should move the viewmodel back")
	assert_gt(viewmodel.get_slide_offset_z(), 0.0, "A shot should blow the bolt back")
	assert_almost_eq(
		slide.position.z,
		slide_rest_z + viewmodel.get_slide_offset_z(),
		0.0001,
		"The Slide node should follow the bolt blowback offset",
	)
	assert_true(viewmodel.is_muzzle_flash_active(), "A shot should activate the muzzle flash")

	viewmodel.step_animation(0.06)
	assert_false(viewmodel.is_muzzle_flash_active(), "The muzzle flash should expire")


func test_aiming_aligns_reticle_with_screen_center() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var pivot: Node3D = viewmodel.get_node_or_null("Pivot") as Node3D
	var reticle: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
	)

	viewmodel.set_aiming(true)
	assert_true(viewmodel.is_aiming(), "Aiming state should be tracked")
	viewmodel.step_animation(1.0)

	assert_almost_eq(viewmodel.get_ads_blend(), 1.0, 0.0001)
	assert_true(pivot.position.is_equal_approx(EXPECTED_ADS_POSITION))
	var reticle_center: Vector3 = pivot.position + reticle.position
	assert_almost_eq(reticle_center.x, 0.0, 0.0001, "Reticle should be centered horizontally")
	assert_almost_eq(reticle_center.y, 0.0, 0.0001, "Reticle should be centered vertically")

	viewmodel.set_aiming(false)
	assert_false(viewmodel.is_aiming(), "Aiming state should clear")


func test_reloading_dips_weapon_and_locks_bolt_back() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var pivot: Node3D = viewmodel.get_node_or_null("Pivot") as Node3D

	viewmodel.set_reloading(true)
	assert_true(viewmodel.is_reloading(), "Reload state should be tracked")
	viewmodel.step_animation(1.0)

	assert_gt(viewmodel.get_reload_blend(), 0.99, "Reload pose should blend in")
	assert_gt(viewmodel.get_slide_offset_z(), 0.0, "Reload should hold the bolt back")
	assert_lt(
		pivot.position.y,
		viewmodel.data.hip_position.y - 0.02,
		"Reload should dip the weapon below its hip position",
	)

	viewmodel.set_reloading(false)
	assert_false(viewmodel.is_reloading(), "Reload state should clear")
	assert_almost_eq(viewmodel.get_slide_offset_z(), 0.0, 0.0001)


func test_low_ammo_switches_reticle_and_status_strip_between_cyan_and_red() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var reticle: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
	)
	var status_strip: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/Slide/RearStatusStrip") as MeshInstance3D
	)
	var reticle_material: StandardMaterial3D = reticle.material_override as StandardMaterial3D
	var status_material: StandardMaterial3D = status_strip.material_override as StandardMaterial3D
	assert_not_null(reticle_material, "Reticle should use a StandardMaterial3D")
	assert_not_null(status_material, "Status strip should use a StandardMaterial3D")

	viewmodel.set_low_ammo(false)
	assert_false(viewmodel.is_low_ammo(), "Viewmodel should start at nominal ammo")
	assert_true(viewmodel.get_reticle_color().is_equal_approx(NOMINAL_CYAN))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(NOMINAL_CYAN))
	assert_true(
		reticle_material.emission.is_equal_approx(NOMINAL_CYAN),
		"Reticle emission should be cyan, got %s" % reticle_material.emission,
	)
	assert_true(
		status_material.emission.is_equal_approx(NOMINAL_CYAN),
		"Status emission should be cyan, got %s" % status_material.emission,
	)

	viewmodel.set_low_ammo(true)
	assert_true(viewmodel.is_low_ammo(), "Low-ammo state should be tracked")
	assert_true(viewmodel.get_reticle_color().is_equal_approx(WARNING_RED))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(WARNING_RED))
	assert_true(
		reticle_material.emission.is_equal_approx(WARNING_RED),
		"Reticle emission should be red, got %s" % reticle_material.emission,
	)
	assert_true(
		status_material.emission.is_equal_approx(WARNING_RED),
		"Status emission should be red, got %s" % status_material.emission,
	)

	viewmodel.set_low_ammo(false)
	assert_false(viewmodel.is_low_ammo(), "Nominal ammo state should be restored")
	assert_true(viewmodel.get_reticle_color().is_equal_approx(NOMINAL_CYAN))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(NOMINAL_CYAN))
	assert_true(
		reticle_material.emission.is_equal_approx(NOMINAL_CYAN),
		"Reticle emission should be cyan, got %s" % reticle_material.emission,
	)
	assert_true(
		status_material.emission.is_equal_approx(NOMINAL_CYAN),
		"Status emission should be cyan, got %s" % status_material.emission,
	)


func _make_viewmodel() -> WeaponViewmodel:
	var viewmodel: WeaponViewmodel = AUTO_RIFLE_SCENE.instantiate() as WeaponViewmodel
	var data: ViewmodelData = ViewmodelData.new()
	data.hip_position = Vector3(0.15, -0.14, -0.28)
	data.ads_position = EXPECTED_ADS_POSITION
	data.idle_breath_amplitude = 0.0
	viewmodel.data = data
	add_child_autofree(viewmodel)
	viewmodel.set_process(false)
	return viewmodel


func _assert_meshes_have_shadows_disabled(node: Node) -> int:
	var mesh_count: int = 0
	var mesh_instance: MeshInstance3D = node as MeshInstance3D
	if mesh_instance != null:
		assert_eq(
			mesh_instance.cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s should not cast shadows" % mesh_instance.name,
		)
		mesh_count += 1

	for child: Node in node.get_children():
		mesh_count += _assert_meshes_have_shadows_disabled(child)
	return mesh_count
