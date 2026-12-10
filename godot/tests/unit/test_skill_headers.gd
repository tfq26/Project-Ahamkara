extends GutTest


func test_every_skill_has_a_valid_yaml_header() -> void:
	var skills_dir_path: String = _skills_directory_path()
	var skills_dir: DirAccess = DirAccess.open(skills_dir_path)
	assert_not_null(skills_dir, "Could not open skills directory: %s" % skills_dir_path)
	if skills_dir == null:
		return

	skills_dir.list_dir_begin()
	var entry: String = skills_dir.get_next()
	var skill_count: int = 0
	while entry != "":
		if skills_dir.current_is_dir() and not entry.begins_with("."):
			var skill_path: String = skills_dir_path.path_join(entry).path_join("SKILL.md")
			if FileAccess.file_exists(skill_path):
				skill_count += 1
				_assert_skill_header(skill_path, entry)
		entry = skills_dir.get_next()
	skills_dir.list_dir_end()

	assert_gt(skill_count, 0, "Expected at least one skill SKILL.md file")


func _assert_skill_header(skill_path: String, folder_name: String) -> void:
	var contents: String = FileAccess.get_file_as_string(skill_path)
	var lines: PackedStringArray = contents.split("\n")
	assert_true(
		lines.size() > 0 and lines[0].begins_with("---"), "%s must start with ---" % skill_path
	)

	var has_matching_name: bool = false
	var has_description: bool = false
	for line: String in lines:
		if line.begins_with("name:"):
			has_matching_name = line.trim_prefix("name:").strip_edges() == folder_name
		if line.begins_with("description:"):
			has_description = not line.trim_prefix("description:").strip_edges().is_empty()

	assert_true(has_matching_name, "%s must declare name: %s" % [skill_path, folder_name])
	assert_true(has_description, "%s must declare a non-empty description" % skill_path)


func _skills_directory_path() -> String:
	var repo_relative_path: String = ProjectSettings.globalize_path("res://../.agents/skills")
	if DirAccess.dir_exists_absolute(repo_relative_path):
		return repo_relative_path
	return "/workspace/.agents/skills"
