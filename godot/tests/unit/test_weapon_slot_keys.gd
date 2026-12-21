extends GutTest
## Issue #82: number keys select loadout slots and key 4 selects the camera slot.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const HAND_CANNON_DATA: WeaponData = preload("res://data/weapons/hand_cannon_proto.tres")
const AUTO_RIFLE_DATA: WeaponData = preload("res://data/weapons/auto_rifle_proto.tres")


func after_each() -> void:
	Input.action_release("weapon_slot_1")
	Input.action_release("weapon_slot_2")
	Input.action_release("weapon_slot_3")
	Input.action_release("weapon_slot_4")
	Input.action_release("weapon_swap")


func test_weapon_slot_4_is_bound_to_key_4() -> void:
	assert_true(InputMap.has_action(&"weapon_slot_4"), "weapon_slot_4 must be registered")
	var bound: bool = false
	for event: InputEvent in InputMap.action_get_events(&"weapon_slot_4"):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			if key.keycode == KEY_4:
				bound = true
	assert_true(bound, "weapon_slot_4 must be bound to key 4")


func test_key_3_selects_sniper_loadout_slot() -> void:
	var controller: FpsController = _make_controller()

	await _press_action(controller, &"weapon_slot_3")

	assert_eq(controller.loadout.get_active_index(), 2, "Key 3 must select loadout index 2")
	assert_eq(controller.weapon_data, WeaponRig.SNIPER_DATA, "Slot 2 must hold the sniper")
	assert_false(
		controller.weapon_rig.is_camera_slot_active(), "Key 3 must not select the camera slot"
	)


func test_key_4_selects_camera_slot() -> void:
	var controller: FpsController = _make_controller()

	await _press_action(controller, &"weapon_slot_4")

	assert_true(controller.weapon_rig.is_camera_slot_active(), "Key 4 must select the camera slot")
	assert_null(controller.weapon_viewmodel, "Camera slot must hide the weapon viewmodel")


func test_keys_1_and_2_keep_their_loadout_slots() -> void:
	var controller: FpsController = _make_controller()

	await _press_action(controller, &"weapon_slot_2")
	assert_eq(controller.loadout.get_active_index(), 1, "Key 2 must select loadout index 1")
	assert_eq(controller.weapon_data, AUTO_RIFLE_DATA)
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)

	await _press_action(controller, &"weapon_slot_1")
	assert_eq(controller.loadout.get_active_index(), 0, "Key 1 must select loadout index 0")
	assert_eq(controller.weapon_data, HAND_CANNON_DATA)


func _press_action(controller: FpsController, action: StringName) -> void:
	Input.action_press(action)
	controller._update_weapon(0.016)
	Input.action_release(action)
	await get_tree().process_frame


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)

	var magnum: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	magnum.name = "MagnumViewmodel"
	camera.add_child(magnum)
	var auto_rifle: WeaponViewmodel = AUTO_RIFLE_SCENE.instantiate() as WeaponViewmodel
	auto_rifle.name = "AutoRifleViewmodel"
	camera.add_child(auto_rifle)

	controller.add_child(pivot)
	add_child_autofree(controller)
	magnum.set_process(false)
	auto_rifle.set_process(false)
	return controller
