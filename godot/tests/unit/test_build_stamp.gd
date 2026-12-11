extends GutTest
## Build stamp label behavior for development and CI exports.


func test_build_label_uses_sha_or_development_fallback() -> void:
	var expected_label: String = "build dev"
	if not BuildInfo.BUILD_SHA.is_empty():
		expected_label = "build %s" % BuildInfo.BUILD_SHA

	assert_eq(BuildInfo.get_label(), expected_label)
