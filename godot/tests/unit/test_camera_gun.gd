extends GutTest
## Issue #54: camera gun slot, clean view, capture input, and shared frame writer.

const CAMERA_DATA: WeaponData = preload("res://data/weapons/camera_gun.tres")
const MAGNUM_SCENE: PackedScene = preload("res://scenes/weapons/magnum_viewmodel.tscn")
const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const TEST_OUTPUT_DIR: String = "user://camera_gun_test"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_OUTPUT_DIR))


func after_each() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path(TEST_OUTPUT_DIR))
	Input.action_release("fire")
	Input.action_release("camera_snapshot")
	Input.action_release("camera_record")
	Input.action_release("deploy_barrier")


func test_camera_gun_resource_is_clean_and_valid() -> void:
	assert_not_null(CAMERA_DATA)
	assert_true(CAMERA_DATA.is_camera_gun, "Camera gun must be tagged as a camera")
	assert_false(CAMERA_DATA.can_fire, "Camera gun must not fire")
	assert_false(CAMERA_DATA.has_ammo, "Camera gun must not carry ammo")
	assert_false(CAMERA_DATA.has_viewmodel, "Camera gun must not have a viewmodel")
	assert_false(CAMERA_DATA.has_weapon_hud, "Camera gun must hide the gun HUD")
	assert_eq(CAMERA_DATA.damage, 0.0, "Camera gun must not deal damage")
	assert_eq(CAMERA_DATA.mag_size, 0, "Camera gun must not have a magazine")
	assert_true(
		CAMERA_DATA.validate().is_empty(),
		"camera_gun.tres should validate: %s" % ", ".join(CAMERA_DATA.validate()),
	)


func test_camera_slot_hides_viewmodel_arms_and_hud() -> void:
	var controller: FpsController = _make_controller()
	var magnum: WeaponViewmodel = controller.weapon_viewmodel
	var arms: FirstPersonArms = magnum.first_person_arms
	watch_signals(controller)

	assert_true(controller.switch_weapon(2), "Camera gun must be a selectable slot")
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)

	assert_null(controller.weapon_viewmodel, "Camera slot must have no active viewmodel")
	assert_false(magnum.visible, "The previous gun viewmodel must be hidden")
	assert_not_null(arms, "Magnum viewmodel should own first-person arms")
	assert_false(arms.is_visible_in_tree(), "Arms must be hidden with the viewmodel")
	assert_signal_emitted_with_parameters(controller, "weapon_hud_changed", [false])


func test_controller_camera_slot_query_uses_rig_selection_state() -> void:
	var controller: FpsController = _make_controller()
	controller.weapon_rig.camera_slot_selected = true
	controller.weapon_rig.weapon_data = WeaponData.new()

	assert_true(controller._is_camera_slot_active())


func test_switching_back_restores_viewmodel_and_hud() -> void:
	var controller: FpsController = _make_controller()
	var magnum: WeaponViewmodel = controller.weapon_viewmodel
	watch_signals(controller)

	assert_true(controller.switch_weapon(2))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	assert_true(controller.switch_weapon(0))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)

	assert_eq(controller.weapon_viewmodel, magnum)
	assert_true(magnum.visible)
	assert_signal_emitted_with_parameters(controller, "weapon_hud_changed", [true])


func test_camera_input_emits_one_snapshot_per_press_and_record_start_stop() -> void:
	var camera: CameraGun = CameraGun.new()
	add_child_autofree(camera)
	watch_signals(camera)

	camera.update_input(true, false)
	camera.update_input(true, false)
	assert_signal_emit_count(camera, "snapshot_requested", 1)

	camera.update_input(false, false)
	camera.update_input(true, false)
	assert_signal_emit_count(camera, "snapshot_requested", 2)

	camera.update_input(false, true)
	assert_signal_emitted(camera, "recording_started")
	assert_true(camera.is_recording())
	camera.update_input(false, true)
	assert_signal_emit_count(camera, "recording_started", 1)

	camera.update_input(false, false)
	assert_signal_emitted(camera, "recording_stopped")
	assert_false(camera.is_recording())


func test_camera_slot_input_never_calls_fire_path() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)
	assert_true(controller.switch_weapon(2))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)
	var ammo_before: int = controller.weapon_state.ammo_in_mag

	Input.action_press("fire")
	controller._update_weapon(0.016)
	Input.action_release("fire")
	controller._update_weapon(0.016)

	assert_signal_emitted(controller, "camera_recording_started")
	assert_signal_emitted(controller, "camera_recording_stopped")
	assert_signal_not_emitted(controller, "shot_fired")
	assert_eq(controller.weapon_state.ammo_in_mag, ammo_before)
	assert_false(controller.fire_weapon(), "Camera gun must reject the fire path")
	assert_signal_not_emitted(controller, "shot_fired")


func test_camera_snapshot_action_routes_through_controller() -> void:
	var controller: FpsController = _make_controller()
	watch_signals(controller)
	assert_true(controller.switch_weapon(2))
	controller.advance_weapon(WeaponLoadout.SWAP_SECONDS)

	Input.action_press("camera_snapshot")
	controller._update_weapon(0.016)
	Input.action_release("camera_snapshot")

	assert_signal_emit_count(controller, "camera_snapshot_requested", 1)
	assert_signal_not_emitted(controller, "shot_fired")


func test_frame_writer_uses_clip_segment_overlap_rules() -> void:
	var clip_dir: String = ProjectSettings.globalize_path(TEST_OUTPUT_DIR).path_join("capture001")
	var writer: ClipFrameWriter = ClipFrameWriter.new()
	writer.begin_clip(clip_dir)
	var frame: PackedByteArray = PackedByteArray([255, 216, 255])

	writer.write_frame(frame, 0.0)
	writer.write_frame(frame, 26.9)
	writer.write_frame(frame, 27.0)
	writer.write_frame(frame, 29.9)
	writer.write_frame(frame, 30.0)

	assert_eq(writer.segment_count(), 2)
	assert_true(FileAccess.file_exists(clip_dir.path_join("segment_000/frame_00001.jpg")))
	assert_true(FileAccess.file_exists(clip_dir.path_join("segment_000/frame_00004.jpg")))
	assert_true(FileAccess.file_exists(clip_dir.path_join("segment_001/frame_00001.jpg")))
	assert_true(FileAccess.file_exists(clip_dir.path_join("segment_001/frame_00003.jpg")))
	assert_false(FileAccess.file_exists(clip_dir.path_join("segment_000/frame_00005.jpg")))


func test_camera_output_roots_are_dev_log_directories() -> void:
	var camera: CameraGun = CameraGun.new()
	autofree(camera)

	assert_true(camera.photos_root_path().ends_with("/logs/photos"))
	assert_true(camera.captures_root_path().ends_with("/logs/captures"))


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


static func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for file_name: String in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(file_name))
	for directory_name: String in DirAccess.get_directories_at(dir_path):
		_remove_dir_recursive(dir_path.path_join(directory_name))
	DirAccess.remove_absolute(dir_path)
