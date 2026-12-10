class_name ClipRecorder
extends Node
## Dev-only clip recorder with a rolling 10 s buffer and segmented disk output.
## Frame acquisition runs in the post-draw callback; JPEG encoding and segment
## writes are handed to a dedicated worker thread so the main thread stays free.

signal recording_changed(active: bool)
signal recording_started
signal recording_stopped(clip_id: String)
signal clip_saved(clip_id: String)

const FPS: int = 30
const FRAME_INTERVAL: float = 1.0 / float(FPS)
const FRAME_WIDTH: int = 1280
const FRAME_HEIGHT: int = 720
const JPEG_QUALITY: float = 0.8
const CLIP_PREFIX: String = "clip"
const CLIPS_ROOT_RELATIVE: String = "../logs/clips"
const SYNC_SCRIPT_RELATIVE: String = "../scripts/clips-sync.sh"

@export var clips_root_override: String = ""

var _hold: OptionHoldTracker = OptionHoldTracker.new()
var _buffer: ClipFrameBuffer = ClipFrameBuffer.new()
var _input_registered: bool = false
var _capture_accumulator: float = 0.0
var _capture_requested: bool = false
var _encode_thread: Thread = null
var _queue_mutex: Mutex = Mutex.new()
var _queue_semaphore: Semaphore = Semaphore.new()
var _completed_mutex: Mutex = Mutex.new()
var _encode_queue: Array[Dictionary] = []
var _completed_frames: Array[Dictionary] = []
var _pending_frames: Dictionary = {}
var _next_sequence: int = 0
var _next_emit_sequence: int = 0
var _worker_running: bool = false
var _recording: bool = false
var _recording_start_seconds: float = 0.0
var _next_segment_start: float = 0.0
var _segment_starts: PackedFloat32Array = PackedFloat32Array()
var _segment_frame_counts: Dictionary = {}
var _clip_id: String = ""
var _clip_dir: String = ""


func _ready() -> void:
	_input_registered = ClipOptionInput.register(OS.is_debug_build())
	if not _input_registered:
		return
	_start_worker()
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _exit_tree() -> void:
	if _recording:
		stop_recording()
	if RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_frame_post_draw)
	_stop_worker()


func _process(delta: float) -> void:
	if not _input_registered:
		return
	_hold.advance(delta)
	_drain_encoded_frames()
	_capture_accumulator += delta
	if _capture_accumulator < FRAME_INTERVAL:
		return
	_capture_accumulator = fmod(_capture_accumulator, FRAME_INTERVAL)
	_capture_requested = true


func _unhandled_input(event: InputEvent) -> void:
	if not _input_registered or not InputMap.has_action(ClipOptionInput.ACTION):
		return
	if not event.is_action(ClipOptionInput.ACTION):
		return
	if event.is_action_pressed(ClipOptionInput.ACTION):
		_hold.press()
	elif event.is_action_released(ClipOptionInput.ACTION):
		_handle_hold_release()
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func start_recording() -> void:
	if _recording:
		return
	_clip_id = _next_clip_id()
	_clip_dir = clips_root_path().path_join(_clip_id)
	_recording = true
	_recording_start_seconds = _now_seconds()
	_next_segment_start = 0.0
	_segment_starts = PackedFloat32Array()
	_segment_frame_counts.clear()
	recording_changed.emit(true)
	recording_started.emit()


func stop_recording() -> void:
	if not _recording:
		return
	_recording = false
	_drain_encoded_frames()
	var finished_clip_id: String = _clip_id
	var duration: float = maxf(_now_seconds() - _recording_start_seconds, 0.0)
	_finalize_clip(finished_clip_id, _clip_dir, duration, _segment_starts.size())
	_clip_id = ""
	_clip_dir = ""
	recording_changed.emit(false)
	recording_stopped.emit(finished_clip_id)


func toggle_recording() -> void:
	if _recording:
		stop_recording()
	else:
		start_recording()


func save_recent_clip() -> String:
	var frames: Array[PackedByteArray] = _buffer.snapshot()
	if frames.is_empty():
		return ""
	var clip_id: String = _next_clip_id()
	var clip_dir: String = clips_root_path().path_join(clip_id)
	var segment_dir: String = _ensure_segment_dir(clip_dir, 0)
	if segment_dir.is_empty():
		return ""
	var frame_number: int = 1
	for frame: PackedByteArray in frames:
		_write_frame(segment_dir, frame_number, frame)
		frame_number += 1
	_finalize_clip(clip_id, clip_dir, float(frames.size()) / float(FPS), 1)
	return clip_id


func is_recording() -> bool:
	return _recording


func clips_root_path() -> String:
	if not clips_root_override.is_empty():
		return clips_root_override
	return ProjectSettings.globalize_path("res://").path_join(CLIPS_ROOT_RELATIVE).simplify_path()


func _handle_hold_release() -> void:
	var kind: OptionHoldTracker.HoldKind = _hold.release()
	if kind == OptionHoldTracker.HoldKind.TAP:
		toggle_recording()
	elif kind == OptionHoldTracker.HoldKind.LONG_PRESS:
		save_recent_clip()


func _on_frame_post_draw() -> void:
	if not _capture_requested:
		return
	_capture_requested = false
	_capture_frame()


func _capture_frame() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		return
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return
	_queue_mutex.lock()
	(
		_encode_queue
		. append(
			{
				"image": image,
				"time": _now_seconds(),
				"sequence": _next_sequence,
			}
		)
	)
	_next_sequence += 1
	_queue_mutex.unlock()
	_queue_semaphore.post()


func _start_worker() -> void:
	if _encode_thread != null:
		return
	_worker_running = true
	_encode_thread = Thread.new()
	var error: Error = _encode_thread.start(_encode_loop)
	if error != OK:
		_encode_thread = null
		_worker_running = false


func _stop_worker() -> void:
	_queue_mutex.lock()
	_worker_running = false
	_queue_mutex.unlock()
	_queue_semaphore.post()
	if _encode_thread != null:
		_encode_thread.wait_to_finish()
		_encode_thread = null


func _encode_loop() -> void:
	while true:
		_queue_semaphore.wait()
		_queue_mutex.lock()
		var should_exit: bool = not _worker_running and _encode_queue.is_empty()
		var job: Dictionary = {}
		if not _encode_queue.is_empty():
			job = _encode_queue.pop_front() as Dictionary
		_queue_mutex.unlock()
		if should_exit:
			return
		if job.is_empty():
			continue
		var image: Image = job["image"] as Image
		var bytes: PackedByteArray = _encode_image(image)
		_completed_mutex.lock()
		(
			_completed_frames
			. append(
				{
					"sequence": int(job["sequence"]),
					"time": float(job["time"]),
					"bytes": bytes,
				}
			)
		)
		_completed_mutex.unlock()


func _encode_image(image: Image) -> PackedByteArray:
	if image == null:
		return PackedByteArray()
	if image.get_width() != FRAME_WIDTH or image.get_height() != FRAME_HEIGHT:
		image.resize(FRAME_WIDTH, FRAME_HEIGHT, Image.INTERPOLATE_BILINEAR)
	return image.save_jpg_to_buffer(JPEG_QUALITY)


func _drain_encoded_frames() -> void:
	var completed: Array[Dictionary] = []
	_completed_mutex.lock()
	completed.assign(_completed_frames)
	_completed_frames.clear()
	_completed_mutex.unlock()
	for frame_data: Dictionary in completed:
		_pending_frames[int(frame_data["sequence"])] = frame_data
	while _pending_frames.has(_next_emit_sequence):
		var next_frame: Dictionary = _pending_frames[_next_emit_sequence] as Dictionary
		_pending_frames.erase(_next_emit_sequence)
		_next_emit_sequence += 1
		var bytes: PackedByteArray = next_frame["bytes"] as PackedByteArray
		if bytes.is_empty():
			continue
		_buffer.push(bytes)
		if _recording:
			_record_frame(bytes, float(next_frame["time"]))


func _record_frame(bytes: PackedByteArray, capture_time: float) -> void:
	var relative_time: float = maxf(capture_time - _recording_start_seconds, 0.0)
	while relative_time >= _next_segment_start:
		_segment_starts.append(_next_segment_start)
		_next_segment_start += ClipTimeline.STRIDE_SECONDS
	for segment_index: int in range(_segment_starts.size()):
		var segment_start: float = _segment_starts[segment_index]
		if relative_time < segment_start:
			continue
		if relative_time >= segment_start + ClipTimeline.SEGMENT_SECONDS:
			continue
		_write_segment_frame(segment_index, bytes)


func _write_segment_frame(segment_index: int, bytes: PackedByteArray) -> void:
	var segment_dir: String = _ensure_segment_dir(_clip_dir, segment_index)
	if segment_dir.is_empty():
		return
	var frame_number: int = int(_segment_frame_counts.get(segment_index, 0)) + 1
	_segment_frame_counts[segment_index] = frame_number
	_write_frame(segment_dir, frame_number, bytes)


func _ensure_segment_dir(clip_dir: String, segment_index: int) -> String:
	var segment_name: String = "segment_%03d" % segment_index
	var segment_dir: String = clip_dir.path_join(segment_name)
	var error: Error = DirAccess.make_dir_recursive_absolute(segment_dir)
	if error != OK:
		return ""
	return segment_dir


func _write_frame(directory: String, frame_number: int, bytes: PackedByteArray) -> void:
	var path: String = directory.path_join("frame_%05d.jpg" % frame_number)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_buffer(bytes)
	file.close()


func _finalize_clip(
	clip_id: String,
	clip_dir: String,
	duration: float,
	segment_count: int,
) -> void:
	if clip_id.is_empty() or segment_count <= 0:
		return
	_build_zip(clip_dir, segment_count)
	var entry: Dictionary = (
		ClipIndex
		. make_entry(
			clip_id,
			_utc_timestamp(),
			duration,
			_current_map_name(),
			segment_count,
		)
	)
	var index: ClipIndex = ClipIndex.new(clips_root_path().path_join("index.json"))
	index.append(entry)
	_start_sync(clip_id)
	clip_saved.emit(clip_id)


func _build_zip(clip_dir: String, segment_count: int) -> void:
	var zip: ZIPPacker = ZIPPacker.new()
	var zip_path: String = clip_dir.path_join("clip.zip")
	if zip.open(zip_path) != OK:
		return
	for segment_index: int in range(segment_count):
		var segment_name: String = "segment_%03d" % segment_index
		var segment_dir: String = clip_dir.path_join(segment_name)
		if not DirAccess.dir_exists_absolute(segment_dir):
			continue
		for file_name: String in DirAccess.get_files_at(segment_dir):
			var relative_path: String = segment_name.path_join(file_name)
			if zip.start_file(relative_path) != OK:
				continue
			var bytes: PackedByteArray = FileAccess.get_file_as_bytes(
				segment_dir.path_join(file_name)
			)
			zip.store_buffer(bytes)
			zip.close_file()
	zip.close()


func _next_clip_id() -> String:
	var root: String = clips_root_path()
	DirAccess.make_dir_recursive_absolute(root)
	var highest: int = 0
	if DirAccess.dir_exists_absolute(root):
		for directory_name: String in DirAccess.get_directories_at(root):
			if not directory_name.begins_with(CLIP_PREFIX):
				continue
			var suffix: String = directory_name.substr(CLIP_PREFIX.length())
			if suffix.is_valid_int():
				highest = maxi(highest, int(suffix))
	return "%s%03d" % [CLIP_PREFIX, highest + 1]


func _start_sync(clip_id: String) -> void:
	if not OS.is_debug_build():
		return
	var script_path: String = (
		ProjectSettings.globalize_path("res://").path_join(SYNC_SCRIPT_RELATIVE).simplify_path()
	)
	if not FileAccess.file_exists(script_path):
		return
	OS.create_process("bash", PackedStringArray([script_path, clip_id]))


func _current_map_name() -> String:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return "unknown"
	var scene_path: String = tree.current_scene.scene_file_path
	if scene_path.is_empty():
		return "unknown"
	return scene_path.get_file().get_basename()


static func _now_seconds() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0


static func _utc_timestamp() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"
