extends GutTest
## Issue #41: first-person arms rig visibility, dev-POV hiding, and grip offset bounds.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const ARM_DATA_RES: ArmData = preload("res://data/viewmodel/default_arm_data.tres")
const SWAY_MAX_METERS: float = 0.022
const GRIP_SWAY_BOUND_METERS: float = 0.25

# ----- Requirement 1: arms node exists and is visible in first-person mode -----


func test_magnum_viewmodel_has_arms_node_and_visible_fp() -> void:
	var magnum: WeaponViewmodel = _instantiate_viewmodel(MAGNUM_SCENE)
	var arms: FirstPersonArms = magnum.first_person_arms
	assert_not_null(arms, "Magnum viewmodel must have a FirstPersonArms child")
	assert_true(arms.is_visible_in_first_person(), "Arms must be visible in first-person mode")


func test_auto_rifle_viewmodel_has_arms_node_and_visible_fp() -> void:
	var rifle: WeaponViewmodel = _instantiate_viewmodel(RIFLE_SCENE)
	var arms: FirstPersonArms = rifle.first_person_arms
	assert_not_null(arms, "Auto rifle viewmodel must have a FirstPersonArms child")
	assert_true(arms.is_visible_in_first_person(), "Arms must be visible in first-person mode")


func test_magnum_scene_contains_arms_mesh() -> void:
	_assert_scene_contains_arms_mesh(MAGNUM_SCENE, "Magnum")


func test_auto_rifle_scene_contains_arms_mesh() -> void:
	_assert_scene_contains_arms_mesh(RIFLE_SCENE, "Auto rifle")


# ----- Requirement 2: arms are hidden in dev-POV / third-person mode -----


func test_arms_hide_when_set_third_person_true() -> void:
	var magnum: WeaponViewmodel = _instantiate_viewmodel(MAGNUM_SCENE)
	magnum.set_third_person(true)
	assert_false(
		magnum.first_person_arms.is_visible_in_first_person(),
		"Arms must hide when third person is enabled"
	)


func test_arms_show_again_when_third_person_disabled() -> void:
	var magnum: WeaponViewmodel = _instantiate_viewmodel(MAGNUM_SCENE)
	magnum.set_third_person(true)
	magnum.set_third_person(false)
	assert_true(
		magnum.first_person_arms.is_visible_in_first_person(),
		"Arms must reappear when returning to first person"
	)


func test_both_viewmodels_honour_set_third_person() -> void:
	var magnum: WeaponViewmodel = _instantiate_viewmodel(MAGNUM_SCENE)
	var rifle: WeaponViewmodel = _instantiate_viewmodel(RIFLE_SCENE)
	magnum.set_third_person(true)
	rifle.set_third_person(true)
	assert_false(magnum.first_person_arms.is_visible_in_first_person())
	assert_false(rifle.first_person_arms.is_visible_in_first_person())

	magnum.set_third_person(false)
	rifle.set_third_person(false)
	assert_true(magnum.first_person_arms.is_visible_in_first_person())
	assert_true(rifle.first_person_arms.is_visible_in_first_person())


# ----- Requirement 3: grip offset stays within bounds at max sway -----


func test_magnum_grip_offset_within_bound() -> void:
	var data: ArmData = _arm_data_copy()
	var offset: Vector3 = data.magnum_grip_offset
	assert_between(offset.x, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)
	assert_between(offset.y, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)
	assert_between(offset.z, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)


func test_auto_rifle_grip_offsets_within_bound() -> void:
	var data: ArmData = _arm_data_copy()
	for offset: Vector3 in [data.auto_rifle_grip_offset, data.auto_rifle_foregrip_offset]:
		assert_between(offset.x, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)
		assert_between(offset.y, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)
		assert_between(offset.z, -GRIP_SWAY_BOUND_METERS, GRIP_SWAY_BOUND_METERS)


func test_grip_offset_plus_sway_max_stays_in_bound() -> void:
	# Simulate worst case: grip offset + sway_max applied in the worst direction.
	for axis: int in 3:
		var data: ArmData = _arm_data_copy()
		var grip_mag: float = absf(data.magnum_grip_offset[axis])
		assert_lt(
			grip_mag + SWAY_MAX_METERS,
			GRIP_SWAY_BOUND_METERS,
			(
				"Magnum grip axis %d: |%.4f| + sway_max %.4f must be < %.4f"
				% [axis, grip_mag, SWAY_MAX_METERS, GRIP_SWAY_BOUND_METERS]
			)
		)

		var rifle_grip: float = absf(data.auto_rifle_grip_offset[axis])
		assert_lt(
			rifle_grip + SWAY_MAX_METERS,
			GRIP_SWAY_BOUND_METERS,
			(
				"Auto rifle grip axis %d: |%.4f| + sway_max %.4f must be < %.4f"
				% [axis, rifle_grip, SWAY_MAX_METERS, GRIP_SWAY_BOUND_METERS]
			)
		)

		var foregrip: float = absf(data.auto_rifle_foregrip_offset[axis])
		assert_lt(
			foregrip + SWAY_MAX_METERS,
			GRIP_SWAY_BOUND_METERS,
			(
				"Auto rifle foregrip axis %d: |%.4f| + sway_max %.4f must be < %.4f"
				% [axis, foregrip, SWAY_MAX_METERS, GRIP_SWAY_BOUND_METERS]
			)
		)


# ----- Helpers -----


func _assert_scene_contains_arms_mesh(scene: PackedScene, label: String) -> void:
	var viewmodel: WeaponViewmodel = _instantiate_viewmodel(scene)

	assert_not_null(
		viewmodel.first_person_arms,
		"%s scene must resolve first_person_arms" % label,
	)
	var arms: FirstPersonArms = (
		viewmodel.get_node_or_null("Pivot/FirstPersonArms") as FirstPersonArms
	)
	assert_not_null(arms, "%s scene must contain FirstPersonArms" % label)
	if arms == null:
		return

	assert_true(
		viewmodel.is_ancestor_of(arms),
		"%s FirstPersonArms must be a descendant of the viewmodel" % label,
	)
	var arm_meshes: Array[Node] = arms.find_children("*", "MeshInstance3D", true, false)
	assert_gt(
		arm_meshes.size(),
		0,
		"%s FirstPersonArms must contain an arms MeshInstance3D" % label,
	)


func _instantiate_viewmodel(scene: PackedScene) -> WeaponViewmodel:
	var viewmodel: WeaponViewmodel = scene.instantiate() as WeaponViewmodel
	add_child_autofree(viewmodel)
	return viewmodel


func _arm_data_copy() -> ArmData:
	return ARM_DATA_RES.duplicate() as ArmData
