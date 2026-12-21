extends GutTest
## Build stamp label behavior for development and CI exports.


func test_build_label_uses_sha_or_development_fallback() -> void:
	var expected_label: String = "build dev"
	if not BuildInfo.BUILD_SHA.is_empty():
		expected_label = "build %s" % BuildInfo.BUILD_SHA

	assert_eq(BuildInfo.get_label(), expected_label)


func test_build_details_include_full_commit_and_utc_time() -> void:
	var sha: String = "abcdef0123456789abcdef0123456789abcdef01"
	var timestamp: String = "2026-06-01T12:34:56Z"
	var stamped: GDScript = GDScript.new()
	var source: String = FileAccess.get_file_as_string("res://gameplay/core/build_info.gd")
	source = source.replace("class_name BuildInfo", "")
	source = source.replace('BUILD_SHA: String = ""', 'BUILD_SHA: String = "abcdef0"')
	source = source.replace('BUILD_SHA_FULL: String = ""', 'BUILD_SHA_FULL: String = "%s"' % sha)
	stamped.source_code = source.replace(
		'BUILD_TIME_UTC: String = ""', 'BUILD_TIME_UTC: String = "%s"' % timestamp
	)
	assert_eq(stamped.reload(), OK)
	var details: String = stamped.call("get_details_text")
	assert_eq(details, _expected_details("abcdef0", sha, timestamp))


func test_local_build_details_claim_no_commit() -> void:
	assert_eq(
		BuildInfo.get_details_text(), _expected_details("dev", "unstamped (local)", "unknown")
	)


func _expected_details(label: String, commit: String, built: String) -> String:
	return (
		"Build: %s\nCommit: %s\nBuilt: %s\nGodot: %s\nOS: %s"
		% [label, commit, built, Engine.get_version_info()["string"], OS.get_name()]
	)
