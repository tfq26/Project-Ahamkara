class_name SettingsStoreNode
extends Node
## Autoload that owns the active PlayerSettings and persists updates.

signal settings_changed(settings: PlayerSettings)

var _current: PlayerSettings = PlayerSettings.new()


func _ready() -> void:
	_current = PlayerSettings.load_from_path()
	_current.apply_audio()


func get_settings() -> PlayerSettings:
	return _current


func update_settings(new_settings: PlayerSettings, persist: bool = true) -> void:
	if new_settings == null:
		return
	new_settings.clamp_values()
	_current = new_settings
	_current.apply_audio()
	if persist:
		_current.save_to_path()
	settings_changed.emit(_current)


func reset_defaults(persist: bool = true) -> void:
	_current = PlayerSettings.new()
	_current.apply_audio()
	if persist:
		_current.save_to_path()
	settings_changed.emit(_current)
