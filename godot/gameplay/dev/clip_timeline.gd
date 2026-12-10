class_name ClipTimeline
extends RefCounted
## Segment timing for overlapping clip recordings.

const FPS: int = 30
const SEGMENT_SECONDS: float = 30.0
const OVERLAP_SECONDS: float = 3.0
const STRIDE_SECONDS: float = SEGMENT_SECONDS - OVERLAP_SECONDS


static func segment_start_times(duration_seconds: float) -> PackedFloat32Array:
	var starts: PackedFloat32Array = PackedFloat32Array()
	if duration_seconds <= 0.0:
		return starts
	var segment_index: int = 0
	while float(segment_index) * STRIDE_SECONDS < duration_seconds:
		starts.append(float(segment_index) * STRIDE_SECONDS)
		segment_index += 1
	return starts


static func segment_count_for_duration(duration_seconds: float) -> int:
	return segment_start_times(duration_seconds).size()
