class_name ClipFrameBuffer
extends RefCounted
## Fixed-capacity rolling buffer of encoded JPEG frames.

const DEFAULT_CAPACITY: int = 300

var _frames: Array[PackedByteArray] = []
var _capacity: int = DEFAULT_CAPACITY


func _init(capacity: int = DEFAULT_CAPACITY) -> void:
	_capacity = maxi(capacity, 1)


func push(frame: PackedByteArray) -> void:
	_frames.append(frame)
	while _frames.size() > _capacity:
		_frames.pop_front()


func size() -> int:
	return _frames.size()


func capacity() -> int:
	return _capacity


func is_empty() -> bool:
	return _frames.is_empty()


func clear() -> void:
	_frames.clear()


func snapshot() -> Array[PackedByteArray]:
	return _frames.duplicate()


func duration_seconds(fps: int = 30) -> float:
	if fps <= 0:
		return 0.0
	return float(_frames.size()) / float(fps)
