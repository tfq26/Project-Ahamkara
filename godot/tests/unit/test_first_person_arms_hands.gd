extends GutTest
## Regression coverage for rendered first-person arm meshes.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const ARM_DATA_RES: ArmData = preload("res://data/viewmodel/default_arm_data.tres")


func test_magnum_has_visible_arms_mesh_with_geometry() -> void:
	var viewmodel: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	var arms: FirstPersonArms = viewmodel.get_node("Pivot/FirstPersonArms") as FirstPersonArms
	assert_eq(
		arms.position,
		ARM_DATA_RES.magnum_grip_offset,
		"Magnum arms must use the configured ArmData grip offset"
	)
	var arm_meshes: Array[Node] = arms.find_children("*", "MeshInstance3D", true, false)
	assert_gt(arm_meshes.size(), 0, "FirstPersonArms must contain an arm mesh")
	if arm_meshes.is_empty():
		return
	var arm_mesh: MeshInstance3D = arm_meshes[0] as MeshInstance3D
	assert_not_null(arm_mesh.mesh, "The arm mesh must have geometry")
	assert_true(arm_mesh.is_visible_in_tree(), "The arm mesh must be visible in the scene tree")


func test_auto_rifle_arms_use_configured_grip_offset() -> void:
	var viewmodel: WeaponViewmodel = AUTO_RIFLE_SCENE.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	var arms: FirstPersonArms = viewmodel.get_node("Pivot/FirstPersonArms") as FirstPersonArms
	assert_eq(
		arms.position,
		ARM_DATA_RES.auto_rifle_grip_offset,
		"Auto rifle arms must use the configured ArmData grip offset"
	)
