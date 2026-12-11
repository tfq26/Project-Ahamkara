class_name ClipFrameWriter
extends RefCounted
## Writes JPEG frames into clip segments using the shared overlap timeline.

var _clip_dir: String = ""
var _segment_starts: PackedFloat32Array = PackedFloat32Array()
var _segment_frame_counts: Dictionary = {}


func begin_clip(clip_dir: String) -> void:
	_clip_dir = clip_dir
	_segment_starts = PackedFloat32Array()
	_segment_frame_counts.clear()
	DirAccess.make_dir_recursive_absolute(_clip_dir)


func write_frame(bytes: PackedByteArray, relative_time: float) -> void:
	if _clip_dir.is_empty() or bytes.is_empty() or relative_time < 0.0:
		return
	while relative_time >= _next_segment_start():
		_segment_starts.append(float(_segment_starts.size()) * ClipTimeline.STRIDE_SECONDS)
	for segment_index: int in range(_segment_starts.size()):
		var segment_start: float = _segment_starts[segment_index]
		if relative_time < segment_start:
			continue
		if relative_time >= segment_start + ClipTimeline.SEGMENT_SECONDS:
			continue
		var frame_number: int = int(_segment_frame_counts.get(segment_index, 0)) + 1
		_segment_frame_counts[segment_index] = frame_number
		write_segment_frame(_clip_dir, segment_index, frame_number, bytes)


func segment_count() -> int:
	return _segment_starts.size()


static func write_segment_frame(
	clip_dir: String, segment_index: int, frame_number: int, bytes: PackedByteArray
) -> void:
	var segment_name: String = "segment_%03d" % segment_index
	var segment_dir: String = clip_dir.path_join(segment_name)
	if DirAccess.make_dir_recursive_absolute(segment_dir) != OK:
		return
	var path: String = segment_dir.path_join("frame_%05d.jpg" % frame_number)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_buffer(bytes)
	file.close()


func _next_segment_start() -> float:
	return float(_segment_starts.size()) * ClipTimeline.STRIDE_SECONDS
