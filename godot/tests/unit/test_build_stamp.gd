extends GutTest
## Build stamp label behavior for development and CI exports.


func test_build_label_uses_sha_or_development_fallback() -> void:
	var expected_label: String = "build dev"
	if not BuildInfo.BUILD_SHA.is_empty():
		expected_label = "build %s" % BuildInfo.BUILD_SHA

	assert_eq(BuildInfo.get_label(), expected_label)


func test_build_details_include_build_engine_os_and_project_version() -> void:
	var details: String = BuildInfo.get_details_text()
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	assert_string_contains(details, BuildInfo.get_label())
	assert_string_contains(details, Engine.get_version_info()["string"])
	assert_string_contains(details, OS.get_name())
	assert_string_contains(details, "Project version: %s" % version)
	assert_eq(details.split("\n").size(), 4)
