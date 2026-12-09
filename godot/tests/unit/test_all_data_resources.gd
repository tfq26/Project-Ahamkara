extends GutTest
## Automatically validates every .tres Resource under res://data/.


func test_all_data_resources_pass_validation() -> void:
	var paths: PackedStringArray = _collect_tres_files("res://data")
	assert_gt(paths.size(), 0, "Expected at least one .tres resource under res://data")
	for res_path: String in paths:
		var res: Resource = load(res_path)
		assert_not_null(res, "Failed to load resource: %s" % res_path)
		if res != null and res.has_method("validate"):
			var errors: PackedStringArray = res.call("validate")
			assert_eq(
				errors.size(),
				0,
				"%s failed validate(): %s" % [res_path, ", ".join(errors)],
			)


func _collect_tres_files(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path: String = dir_path.path_join(entry)
			if dir.current_is_dir():
				found.append_array(_collect_tres_files(full_path))
			elif entry.ends_with(".tres"):
				found.append(full_path)
		entry = dir.get_next()
	dir.list_dir_end()
	return found
