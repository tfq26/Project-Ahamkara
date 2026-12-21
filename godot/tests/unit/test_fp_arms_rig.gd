extends GutTest
## Issue #86: standalone camera-anchored first-person arms rig.

const RIG_SCENE: PackedScene = preload("res://scenes/player/fp_arms_rig.tscn")


func test_rig_instances_under_camera_visible_with_viewmodel_layer() -> void:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	var rig: FpArmsRig = RIG_SCENE.instantiate() as FpArmsRig
	camera.add_child(rig)

	assert_not_null(rig, "FpArmsRig scene must instantiate")
	assert_true(rig.is_visible_in_tree(), "Arms rig must be visible under the camera")
	assert_eq(rig.position, FpArmsRig.CAMERA_ANCHOR, "Rig must use its fixed camera anchor")

	var meshes: Array[Node] = rig.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0, "Arms rig must contain the arms mesh")
	for mesh_node: Node in meshes:
		var mesh: MeshInstance3D = mesh_node as MeshInstance3D
		assert_not_null(mesh, "Rig mesh child must be a MeshInstance3D")
		assert_true(
			mesh.get_layer_mask_value(PlayerRig.VIEWMODEL_RENDER_LAYER),
			"Every arms mesh must render on the viewmodel layer"
		)


func test_set_arms_visible_hides_and_shows_rig() -> void:
	var rig: FpArmsRig = _make_rig()

	rig.set_arms_visible(false)
	assert_false(rig.visible, "set_arms_visible(false) must hide the rig")
	assert_false(rig.is_visible_in_tree(), "Hidden rig must not render")

	rig.set_arms_visible(true)
	assert_true(rig.visible, "set_arms_visible(true) must show the rig")
	assert_true(rig.is_visible_in_tree(), "Shown rig must render")


func test_anchor_is_constant_and_ignores_weapon_changes() -> void:
	var controller: FpsController = _make_controller()
	var rig: FpArmsRig = controller.fp_arms_rig

	assert_not_null(rig, "FpsController must create the arms rig")
	assert_eq(rig.get_parent(), controller.camera, "Arms rig must be parented to the camera")
	assert_eq(rig.position, FpArmsRig.CAMERA_ANCHOR)

	controller.equip_weapon(controller.secondary_weapon_data)

	assert_eq(
		rig.position,
		FpArmsRig.CAMERA_ANCHOR,
		"Weapon changes must not move the fixed camera anchor"
	)


func _make_rig() -> FpArmsRig:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	var rig: FpArmsRig = RIG_SCENE.instantiate() as FpArmsRig
	camera.add_child(rig)
	return rig


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)
	return controller
