class_name AnimationLibraryLookup
extends RefCounted
## Resolves animation names in the default or a named library.


static func resolve(animation_player: AnimationPlayer, base: String) -> StringName:
	if animation_player.has_animation(base):
		return StringName(base)
	for lib: StringName in animation_player.get_animation_library_list():
		var candidate: String = String(lib) + "/" + base
		if animation_player.has_animation(candidate):
			return StringName(candidate)
	return &""
