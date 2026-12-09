class_name TeamId
extends RefCounted
## Pure-data team identity contract for server-authoritative match logic.
## Enum-based, no scene dependency, Netfox-friendly.

enum Team { NEUTRAL = 0, GOVERNMENT = 1, EMPIRE = 2 }


static func is_valid(team: int) -> bool:
	return team == Team.NEUTRAL or team == Team.GOVERNMENT or team == Team.EMPIRE


static func label_for(team: int) -> String:
	match team:
		Team.NEUTRAL:
			return "NEUTRAL"
		Team.GOVERNMENT:
			return "GOVERNMENT"
		Team.EMPIRE:
			return "EMPIRE"
		_:
			return "UNKNOWN"


static func is_hostile(team_a: int, team_b: int) -> bool:
	if team_a == Team.NEUTRAL or team_b == Team.NEUTRAL:
		return false
	return team_a != team_b
