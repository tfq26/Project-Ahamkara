extends GutTest

const TEST_INDEX_DIR: String = "user://clip_index_test"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_INDEX_DIR))


func after_each() -> void:
	var dir_path: String = ProjectSettings.globalize_path(TEST_INDEX_DIR)
	if DirAccess.dir_exists_absolute(dir_path):
		for file_name: String in DirAccess.get_files_at(dir_path):
			DirAccess.remove_absolute(dir_path.path_join(file_name))
		DirAccess.remove_absolute(dir_path)


func test_hold_under_threshold_is_tap() -> void:
	var tracker: OptionHoldTracker = OptionHoldTracker.new()
	tracker.press()
	tracker.advance(0.59)
	assert_eq(tracker.release(), OptionHoldTracker.HoldKind.TAP)


func test_hold_at_threshold_is_long_press() -> void:
	var tracker: OptionHoldTracker = OptionHoldTracker.new()
	tracker.press()
	tracker.advance(0.6)
	assert_eq(tracker.release(), OptionHoldTracker.HoldKind.LONG_PRESS)


func test_release_without_press_is_none() -> void:
	var tracker: OptionHoldTracker = OptionHoldTracker.new()
	assert_eq(tracker.release(), OptionHoldTracker.HoldKind.NONE)


func test_rolling_buffer_drops_frames_beyond_ten_seconds() -> void:
	var buffer: ClipFrameBuffer = ClipFrameBuffer.new()
	for frame_index: int in range(305):
		var frame: PackedByteArray = PackedByteArray()
		frame.resize(4)
		frame.encode_u32(0, frame_index)
		buffer.push(frame)

	assert_eq(buffer.size(), 300)
	var frames: Array[PackedByteArray] = buffer.snapshot()
	assert_eq(frames.size(), 300)
	assert_eq(frames[0].decode_u32(0), 5)
	assert_eq(frames[299].decode_u32(0), 304)
	assert_almost_eq(buffer.duration_seconds(30), 10.0, 0.0001)


func test_65_second_recording_has_segments_at_0_27_54() -> void:
	var starts: PackedFloat32Array = ClipTimeline.segment_start_times(65.0)
	assert_eq(starts.size(), 3)
	assert_almost_eq(starts[0], 0.0, 0.0001)
	assert_almost_eq(starts[1], 27.0, 0.0001)
	assert_almost_eq(starts[2], 54.0, 0.0001)
	assert_eq(ClipTimeline.segment_count_for_duration(65.0), 3)


func test_index_entry_is_written_with_id_duration_and_segments() -> void:
	var index_path: String = TEST_INDEX_DIR.path_join("index.json")
	var index: ClipIndex = ClipIndex.new(index_path)
	var entry: Dictionary = ClipIndex.make_entry(
		"clip001", "2026-12-10T00:00:00Z", 65.0, "caligo_surface", 3
	)
	assert_eq(index.append(entry), OK)

	var entries: Array = index.read_all()
	assert_eq(entries.size(), 1)
	assert_eq(entries[0]["id"], "clip001")
	assert_almost_eq(float(entries[0]["duration"]), 65.0, 0.0001)
	assert_eq(int(entries[0]["segment_count"]), 3)
	assert_eq(entries[0]["map_name"], "caligo_surface")


func test_index_appends_multiple_clips() -> void:
	var index_path: String = TEST_INDEX_DIR.path_join("index.json")
	var index: ClipIndex = ClipIndex.new(index_path)
	assert_eq(
		index.append(
			ClipIndex.make_entry("clip001", "2026-12-10T00:00:00Z", 10.0, "caligo_surface", 1)
		),
		OK,
	)
	assert_eq(
		index.append(
			ClipIndex.make_entry("clip002", "2026-12-10T00:01:00Z", 12.0, "combat_gym", 1)
		),
		OK,
	)

	assert_eq(index.read_all().size(), 2)


func test_option_input_maps_back_button_in_debug_only() -> void:
	if not OS.is_debug_build():
		pass_test("Option input is debug-only; skipping in release")
		return
	ClipOptionInput.unregister()
	assert_true(ClipOptionInput.register(true))
	assert_true(InputMap.has_action(ClipOptionInput.ACTION))

	var has_option_button: bool = false
	for event: InputEvent in InputMap.action_get_events(ClipOptionInput.ACTION):
		if event is InputEventJoypadButton:
			var joy_event: InputEventJoypadButton = event as InputEventJoypadButton
			if joy_event.button_index == JOY_BUTTON_BACK:
				has_option_button = true
	assert_true(has_option_button, "Option action should be bound to JOY_BUTTON_BACK")

	assert_false(ClipOptionInput.register(false))
	assert_false(InputMap.has_action(ClipOptionInput.ACTION))


func test_rec_indicator_visible_only_while_recording() -> void:
	var indicator: RecIndicator = RecIndicator.new()
	add_child_autofree(indicator)

	assert_false(indicator.is_recording())
	assert_false(indicator.visible)

	indicator.set_recording(true)
	assert_true(indicator.is_recording())
	assert_true(indicator.visible)

	indicator.set_recording(false)
	assert_false(indicator.is_recording())
	assert_false(indicator.visible)
