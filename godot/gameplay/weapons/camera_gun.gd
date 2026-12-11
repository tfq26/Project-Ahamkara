class_name CameraGun
extends Node
## Non-combat camera slot for snapshots and short gameplay recordings.

signal snapshot_requested
signal recording_started
signal recording_stopped

const FRAME_INTERVAL: float = 1.0 / float(ClipTimeline.FPS)

var _writer: ClipFrameWriter = ClipFrameWriter.new()
var _recording: bool = false
var _snapshot_pressed: bool = false
var _record_pressed: bool = false
var _frame_accumulator: float = 0.0
var _recording_start_seconds: float = 0.0
var _photo_sequence: int = 0


func _process(delta: float) -> void:
	if not _recording:
		return
	_frame_accumulator += delta
	if _frame_accumulator < FRAME_INTERVAL:
		return
	_frame_accumulator = fmod(_frame_accumulator, FRAME_INTERVAL)
	_capture_clip_frame()


func update_input(snapshot_pressed: bool, record_pressed: bool) -> void:
	if snapshot_pressed and not _snapshot_pressed:
		snapshot_requested.emit()
		_save_snapshot()
	_snapshot_pressed = snapshot_pressed
	if record_pressed and not _record_pressed:
		_start_recording()
	elif not record_pressed and _record_pressed:
		_stop_recording()
	_record_pressed = record_pressed


func is_recording() -> bool:
	return _recording


func photos_root_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../logs/photos").simplify_path()


func captures_root_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../logs/captures").simplify_path()


func _save_snapshot() -> void:
	var image: Image = _capture_viewport_image()
	if image == null:
		return
	var root: String = photos_root_path()
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return
	_photo_sequence += 1
	var filename: String = (
		"photo_%s_%03d.png"
		% [Time.get_datetime_string_from_system().replace(":", "-"), _photo_sequence]
	)
	image.save_png(root.path_join(filename))


func _start_recording() -> void:
	var root: String = captures_root_path()
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return
	var capture_dir: String = root.path_join(_next_capture_id(root))
	_writer.begin_clip(capture_dir)
	_recording = true
	_recording_start_seconds = _now_seconds()
	_frame_accumulator = 0.0
	recording_started.emit()


func _stop_recording() -> void:
	if not _recording:
		return
	_recording = false
	recording_stopped.emit()


func _capture_clip_frame() -> void:
	var image: Image = _capture_viewport_image()
	if image == null:
		return
	var bytes: PackedByteArray = image.save_jpg_to_buffer(0.8)
	_writer.write_frame(bytes, _now_seconds() - _recording_start_seconds)


func _capture_viewport_image() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return null
	var image: Image = viewport.get_texture().get_image()
	if image.is_empty():
		return null
	return image


func _next_capture_id(root: String) -> String:
	var highest: int = 0
	for directory_name: String in DirAccess.get_directories_at(root):
		if not directory_name.begins_with("capture"):
			continue
		var suffix: String = directory_name.trim_prefix("capture")
		if suffix.is_valid_int():
			highest = maxi(highest, int(suffix))
	return "capture%03d" % (highest + 1)


static func _now_seconds() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0
