extends GutTest
## Issue #76: the eye is at head height and the first-person view hides the body.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const MEASURED_HEAD_HEIGHT: float = 1.492


func test_first_person_layout_uses_head_height_camera_and_hides_body() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = MEASURED_HEAD_HEIGHT
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	var magnum: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	magnum.name = "MagnumViewmodel"
	camera.add_child(magnum)
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	var rig: PlayerRig = controller.get_node("PlayerRig") as PlayerRig
	var hand_attachment: BoneAttachment3D = rig.get_right_hand_bone_attachment()

	assert_eq(camera.get_parent(), pivot)
	assert_almost_eq(camera.global_position.y, MEASURED_HEAD_HEIGHT, 0.01)
	assert_almost_eq(pivot.position.y, MEASURED_HEAD_HEIGHT, 0.01)
	camera.cull_mask = 1 << 2
	controller._sync_magnum_body()
	assert_true(camera.get_cull_mask_value(1), "World must be visible")
	assert_true(camera.get_cull_mask_value(2), "Viewmodel must be visible")
	assert_false(camera.get_cull_mask_value(3), "Body must be hidden")
	var meshes: Array[Node] = rig.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0)
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		assert_true(mesh.get_layer_mask_value(3))
		assert_false(mesh.get_layer_mask_value(1))
	controller.dev_pov_camera.set_third_person(true)
	assert_true(camera.get_cull_mask_value(3))
	controller._sync_magnum_body()
	assert_true(camera.get_cull_mask_value(3))
	assert_true(rig.is_visible_in_tree())
	controller.dev_pov_camera.set_third_person(false)
	assert_false(camera.get_cull_mask_value(3))
	assert_ne(magnum.get_parent(), hand_attachment)
	assert_true(magnum.get_parent() is Camera3D)
	assert_eq(camera.position, Vector3.ZERO)
	assert_eq(camera.rotation, Vector3.ZERO)
	assert_not_null(magnum.first_person_arms)
	assert_true(magnum.first_person_arms.is_visible_in_tree())

	var mouse_motion: InputEventMouseMotion = InputEventMouseMotion.new()
	mouse_motion.relative = Vector2(0.0, 100.0)
	var previous_mouse_mode: Input.MouseMode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	controller._unhandled_input(mouse_motion)
	Input.set_mouse_mode(previous_mouse_mode)
	assert_eq(camera.global_rotation.x, pivot.global_rotation.x)
	assert_eq(camera.rotation, Vector3.ZERO)
	controller._apply_camera_kick()
	assert_gt(controller.get_camera_kick_deg(), 0.0)
	assert_eq(camera.global_rotation.x, pivot.global_rotation.x)
	assert_eq(camera.rotation, Vector3.ZERO)

	var ancestor: Node = camera.get_parent()
	while ancestor != null:
		assert_false(ancestor is BoneAttachment3D)
		ancestor = ancestor.get_parent()

	controller.equip_weapon(controller.secondary_weapon_data)
	assert_eq(camera.get_parent(), pivot)
	assert_eq(camera.position, Vector3.ZERO)
	assert_eq(camera.rotation, Vector3.ZERO)


func test_screen_relative_mouse_motion_drives_expected_yaw_and_pitch() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	var previous_mouse_mode: Input.MouseMode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(12.0, -8.0)
	motion.relative = Vector2(900.0, 700.0)
	controller._apply_mouse_motion(motion)
	Input.set_mouse_mode(previous_mouse_mode)

	var expected_yaw: float = -12.0 * controller.mouse_sensitivity * 0.6666667
	var expected_pitch: float = 8.0 * controller.mouse_sensitivity * 0.6666667
	assert_almost_eq(controller.rotation.y, expected_yaw, 0.00001)
	assert_almost_eq(pivot.rotation.x, expected_pitch, 0.00001)


func test_weapon_reference_refresh_does_not_reset_camera_transform() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	camera.position = Vector3(0.0, 0.04, 0.0)
	camera.rotation = Vector3(0.02, 0.03, 0.01)
	var initial_transform: Transform3D = camera.transform
	controller.weapon_rig._sync_active_weapon_refs()
	var transform_after_first_refresh: Transform3D = camera.transform
	controller.weapon_rig._sync_active_weapon_refs()

	assert_eq(transform_after_first_refresh, initial_transform)
	assert_eq(camera.transform, transform_after_first_refresh)


func test_unpaused_left_click_recaptures_mouse() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	var previous_mouse_mode: Input.MouseMode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(controller._should_recapture_mouse(click, false, false))
	if DisplayServer.get_name() != "headless":
		controller._unhandled_input(click)
		assert_eq(Input.get_mouse_mode(), Input.MOUSE_MODE_CAPTURED)
	Input.set_mouse_mode(previous_mouse_mode)
