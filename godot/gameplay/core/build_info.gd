class_name BuildInfo
extends RefCounted

const BUILD_SHA: String = ""
const BUILD_SHA_FULL: String = ""
const BUILD_TIME_UTC: String = ""


static func get_label() -> String:
	if BUILD_SHA.is_empty():
		return "build dev"
	return "build %s" % BUILD_SHA


static func get_details_text() -> String:
	var stamped: bool = not BUILD_SHA_FULL.is_empty()
	var label: String = BUILD_SHA if stamped else "dev"
	var commit: String = BUILD_SHA_FULL if stamped else "unstamped (local)"
	var built: String = BUILD_TIME_UTC if stamped else "unknown"
	return (
		"Build: %s\nCommit: %s\nBuilt: %s\nGodot: %s\nOS: %s"
		% [label, commit, built, Engine.get_version_info()["string"], OS.get_name()]
	)
