extends GutTest
## Issue #71: the first-person magnum follows the animated player body.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")


func test_equipped_magnum_uses_head_camera_and_right_hand_attachment() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	var magnum: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	magnum.name = "MagnumViewmodel"
	camera.add_child(magnum)
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	var rig: PlayerRig = controller.get_node("PlayerRig") as PlayerRig
	var head_attachment: BoneAttachment3D = rig.get_head_bone_attachment()
	var hand_attachment: BoneAttachment3D = rig.get_right_hand_bone_attachment()

	assert_eq(camera.get_parent(), head_attachment)
	assert_eq(magnum.get_parent(), hand_attachment)
	assert_false(camera.get_cull_mask_value(PlayerRig.HEAD_RENDER_LAYER))
	assert_not_null(magnum.first_person_arms)
	assert_false(
		magnum.first_person_arms.is_visible_in_tree(),
		"The WRAD arms must be hidden while the body-attached magnum is equipped"
	)
