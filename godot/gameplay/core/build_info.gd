class_name BuildInfo
extends RefCounted

const BUILD_SHA: String = ""


static func get_label() -> String:
	if BUILD_SHA.is_empty():
		return "build dev"
	return "build %s" % BUILD_SHA


static func get_details_text() -> String:
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	return (
		"%s\nGodot: %s\nOS: %s\nProject version: %s"
		% [get_label(), Engine.get_version_info()["string"], OS.get_name(), version]
	)
