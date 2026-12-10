class_name ClipIndex
extends RefCounted
## Append-only JSON index of saved clips.

var _path: String


func _init(path: String) -> void:
	_path = path


func append(entry: Dictionary) -> Error:
	var entries: Array = read_all()
	entries.append(entry)
	var directory: String = _path.get_base_dir()
	if not directory.is_empty():
		var dir_error: Error = DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(directory)
		)
		if dir_error != OK:
			return dir_error
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(entries, "\t"))
	file.close()
	return OK


func read_all() -> Array:
	if not FileAccess.file_exists(_path):
		return []
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ)
	if file == null:
		return []
	var text: String = file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return []
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Array:
		return parsed
	return []


func get_path() -> String:
	return _path


static func make_entry(
	clip_id: String,
	timestamp: String,
	duration_seconds: float,
	map_name: String,
	segment_count: int,
) -> Dictionary:
	return {
		"id": clip_id,
		"timestamp": timestamp,
		"duration": duration_seconds,
		"map_name": map_name,
		"segment_count": segment_count,
	}
