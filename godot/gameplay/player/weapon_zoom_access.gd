class_name WeaponZoomAccess
extends CharacterBody3D
## Exposes the active weapon's magnification through the player controller.

var weapon_rig: WeaponRig


func get_zoom_level() -> float:
	return weapon_rig.get_zoom_access().get_zoom() if weapon_rig != null else 1.0
