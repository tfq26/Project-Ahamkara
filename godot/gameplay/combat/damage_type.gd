class_name DamageType
extends RefCounted
## Matrix of damage-type interactions: Mech / Photon / Doppler against shields
## and unshielded flesh. Constants and helpers are static so any system can
## query multipliers without instantiating the class.

enum Type { MECH = 0, PHOTON = 1, DOPPLER = 2 }

const MATCH_MULTIPLIER: float = 2.0
const MISMATCH_MULTIPLIER: float = 0.8
const MECH_FLESH_MULTIPLIER: float = 1.05
const NEUTRAL_MULTIPLIER: float = 1.0


static func is_valid(damage_type: int) -> bool:
	return damage_type == Type.MECH or damage_type == Type.PHOTON or damage_type == Type.DOPPLER


static func multiplier_for(attack_type: int, shield_type: int, has_active_shield: bool) -> float:
	if not has_active_shield:
		if attack_type == Type.MECH:
			return MECH_FLESH_MULTIPLIER
		return NEUTRAL_MULTIPLIER

	# Shield is active — follow the matrix table.
	if attack_type == Type.MECH:
		return NEUTRAL_MULTIPLIER

	if attack_type == shield_type:
		return MATCH_MULTIPLIER

	# If the shield is MECH, non-Mech attacks deal neutral damage.
	if shield_type == Type.MECH:
		return NEUTRAL_MULTIPLIER

	# Remaining cases: Photon-vs-Doppler or Doppler-vs-Photon.
	return MISMATCH_MULTIPLIER


static func label_for(damage_type: int) -> String:
	match damage_type:
		Type.MECH:
			return "MECH"
		Type.PHOTON:
			return "PHOTON"
		Type.DOPPLER:
			return "DOPPLER"
		_:
			return "UNKNOWN"


static func color_for(damage_type: int) -> Color:
	match damage_type:
		Type.MECH:
			return Color(0.35, 0.92, 1.0)
		Type.PHOTON:
			return Color(1.0, 0.68, 0.18)
		Type.DOPPLER:
			return Color(0.75, 0.34, 1.0)
		_:
			return Color.WHITE
