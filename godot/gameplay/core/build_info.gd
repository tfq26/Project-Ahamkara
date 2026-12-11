class_name BuildInfo
extends RefCounted

const BUILD_SHA: String = ""


static func get_label() -> String:
	if BUILD_SHA.is_empty():
		return "build dev"
	return "build %s" % BUILD_SHA
