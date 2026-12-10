extends GutTest
## Issue #32: debug-only player rig and third-person dev camera.

const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")


func _make_controller() -> FpsController:
	var controller: FpsController = FpsController.new()
	controller.set_physics_process(false)

	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position = Vector3(0.0, 0.65, 0.0)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	pivot.add_child(camera)
	controller.add_child(pivot)

	add_child_autofree(controller)
	return controller


func _dev_pov(controller: FpsController) -> DevPovCamera:
	return controller.get_node_or_null("DevPovCamera") as DevPovCamera


func _player_rig(controller: FpsController) -> PlayerRig:
	return controller.get_node_or_null("PlayerRig") as PlayerRig


func test_toggle_switches_fp_tp_and_rig_visibility() -> void:
	var controller: FpsController = _make_controller()
	var dev_pov: DevPovCamera = _dev_pov(controller)
	var rig: PlayerRig = _player_rig(controller)
	assert_not_null(dev_pov, "Debug builds should add a DevPovCamera")
	assert_not_null(rig, "Debug builds should add a PlayerRig")
	assert_not_null(rig.get_rig_model(), "PlayerRig must instance the Quaternius GLB")
	assert_not_null(rig.get_animation_player(), "PlayerRig must resolve the rig AnimationPlayer")

	assert_false(dev_pov.is_third_person())
	assert_false(rig.is_dev_visible(), "Rig starts hidden in first person")
	assert_false(rig.is_visible_in_tree(), "Rig starts hidden in the tree")
	var fp_camera_position: Vector3 = controller.camera.position

	dev_pov.toggle()
	assert_true(dev_pov.is_third_person())
	assert_true(rig.is_dev_visible(), "Rig becomes visible in third person")
	assert_true(rig.is_visible_in_tree())
	assert_gt(
		controller.camera.global_position.distance_to(controller.global_position),
		1.0,
		"Third-person camera should sit behind the player"
	)

	dev_pov.toggle()
	assert_false(dev_pov.is_third_person())
	assert_false(rig.is_dev_visible(), "Rig hides again in first person")
	assert_true(controller.camera.position.is_equal_approx(fp_camera_position))


func test_viewmodel_arm_wiring_uses_controller_references() -> void:
	var controller: FpsController = FpsController.new()
	var pivot: Node3D = Node3D.new()
	pivot.name = "CameraPivot"
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	var magnum: WeaponViewmodel = MAGNUM_SCENE.instantiate() as WeaponViewmodel
	magnum.name = "MagnumViewmodel"
	camera.add_child(magnum)
	var rifle: WeaponViewmodel = RIFLE_SCENE.instantiate() as WeaponViewmodel
	rifle.name = "AutoRifleViewmodel"
	camera.add_child(rifle)
	pivot.add_child(camera)
	controller.add_child(pivot)
	add_child_autofree(controller)

	magnum.name = "SidearmViewmodel"
	rifle.name = "PrimaryViewmodel"
	controller._setup_dev_pov()
	assert_true(
		controller.dev_pov_camera.third_person_changed.is_connected(
			Callable(magnum, "set_third_person")
		),
		"Dev-POV wiring should use the typed magnum viewmodel method"
	)
	assert_true(
		controller.dev_pov_camera.third_person_changed.is_connected(
			Callable(rifle, "set_third_person")
		),
		"Dev-POV wiring should use the typed rifle viewmodel method"
	)
	controller.dev_pov_camera.set_third_person(true)
	assert_false(magnum.first_person_arms.is_visible_in_first_person())
	assert_false(rifle.first_person_arms.is_visible_in_first_person())


func test_debug_guard_registers_both_inputs_only_when_enabled() -> void:
	DevPovCamera.unregister_toggle_input()
	assert_false(DevPovCamera.is_available(false))
	assert_false(DevPovCamera.register_toggle_input(false))
	assert_false(
		InputMap.has_action(DevPovCamera.TOGGLE_ACTION),
		"Simulated release must not register the dev toggle"
	)

	assert_true(DevPovCamera.is_available(true))
	assert_true(DevPovCamera.register_toggle_input(true))
	assert_true(InputMap.has_action(DevPovCamera.TOGGLE_ACTION))
	var has_f5: bool = false
	var has_dpad_up: bool = false
	for event: InputEvent in InputMap.action_get_events(DevPovCamera.TOGGLE_ACTION):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.keycode == KEY_F5 or key_event.physical_keycode == KEY_F5:
				has_f5 = true
		elif event is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = event as InputEventJoypadButton
			if joy_event.button_index == JOY_BUTTON_DPAD_UP:
				has_dpad_up = true
	assert_true(has_f5, "F5 must be bound")
	assert_true(has_dpad_up, "DPad-up must be bound")

	DevPovCamera.unregister_toggle_input()
	assert_false(InputMap.has_action(DevPovCamera.TOGGLE_ACTION))
	DevPovCamera.register_toggle_input(true)


func test_third_person_boom_pulls_in_against_wall() -> void:
	var controller: FpsController = _make_controller()
	var dev_pov: DevPovCamera = _dev_pov(controller)
	assert_not_null(dev_pov)

	var wall: StaticBody3D = StaticBody3D.new()
	wall.name = "ProbeWall"
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 0.2)
	shape_node.shape = box
	wall.add_child(shape_node)
	wall.position = Vector3(0.0, 1.5, 1.5)
	add_child_autofree(wall)

	dev_pov.toggle()
	assert_gt(dev_pov.get_desired_camera_position().z, 3.0 - 0.001)
	await get_tree().physics_frame
	dev_pov.update_camera(1.0)

	var camera_z: float = controller.camera.global_position.z
	assert_lt(camera_z, 1.4, "Boom must stop at the wall instead of clipping through")
	assert_gt(camera_z, 0.5, "Boom should still sit behind the player")


func test_dpad_up_toggles_when_control_has_focus() -> void:
	var controller: FpsController = _make_controller()
	var dev_pov: DevPovCamera = _dev_pov(controller)
	assert_not_null(dev_pov)
	assert_false(dev_pov.is_third_person())

	var button: Button = Button.new()
	button.text = "FocusTrap"
	add_child_autofree(button)
	button.grab_focus()
	assert_true(button.has_focus(), "Button must hold focus to reproduce #55")

	var dpad_event := InputEventJoypadButton.new()
	dpad_event.button_index = JOY_BUTTON_DPAD_UP
	dpad_event.pressed = true
	Input.parse_input_event(dpad_event)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame

	assert_true(
		dev_pov.is_third_person(),
		"DPad-up must toggle third-person even when a UI Control has focus"
	)


func test_locomotion_anim_matches_velocity_buckets() -> void:
	var controller: FpsController = _make_controller()
	var rig: PlayerRig = _player_rig(controller)
	assert_not_null(rig)
	var anim_player: AnimationPlayer = rig.get_animation_player()
	assert_not_null(anim_player)

	rig.update_locomotion(Vector3.ZERO, true, false, 7.0)
	assert_eq(anim_player.current_animation, "Idle")

	rig.update_locomotion(Vector3(2.0, 0.0, 0.0), true, false, 7.0)
	assert_eq(anim_player.current_animation, "Walk")

	rig.update_locomotion(Vector3(7.0, 0.0, 0.0), true, false, 7.0)
	assert_eq(anim_player.current_animation, "Jog_Fwd")

	rig.update_locomotion(Vector3(10.2, 0.0, 0.0), true, true, 7.0)
	assert_eq(anim_player.current_animation, "Sprint")

	rig.update_locomotion(Vector3(7.0, 0.0, 0.0), false, false, 7.0)
	assert_eq(anim_player.current_animation, "Idle")
