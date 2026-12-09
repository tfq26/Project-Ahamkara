class_name CombatAudio
extends Node
## Polyphonic combat cue player backed by the procedural AudioSfx synthesizer.
## Call Down API: gameplay code invokes typed play methods; this node owns the
## cached streams and a fixed pool of AudioStreamPlayers on the Master bus.

const POOL_SIZE: int = 8
const CUE_SHOT: StringName = &"shot"
const CUE_SHOT_LOW_AMMO: StringName = &"shot_low_ammo"
const CUE_RELOAD: StringName = &"reload"
const CUE_HIT_BODY: StringName = &"hit_body"
const CUE_HIT_CRIT: StringName = &"hit_crit"
const CUE_KILL_CONFIRM: StringName = &"kill_confirm"
const CUE_AR_SHOT: StringName = &"ar_shot"
const CUE_AR_SHOT_LOW_AMMO: StringName = &"ar_shot_low_ammo"
const CUE_GRENADE_THROW: StringName = &"grenade_throw"
const CUE_GRENADE_BOUNCE: StringName = &"grenade_bounce"
const CUE_GRENADE_EXPLOSION: StringName = &"grenade_explosion"

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_index: int = 0


func _init() -> void:
	_streams[CUE_SHOT] = AudioSfx.build_magnum_shot()
	_streams[CUE_SHOT_LOW_AMMO] = AudioSfx.build_magnum_shot(true)
	_streams[CUE_RELOAD] = AudioSfx.build_reload_cue()
	_streams[CUE_HIT_BODY] = AudioSfx.build_hit_body()
	_streams[CUE_HIT_CRIT] = AudioSfx.build_hit_crit()
	_streams[CUE_KILL_CONFIRM] = AudioSfx.build_kill_confirm()
	_streams[CUE_AR_SHOT] = AudioSfx.build_auto_rifle_shot()
	_streams[CUE_AR_SHOT_LOW_AMMO] = AudioSfx.build_auto_rifle_shot(true)
	_streams[CUE_GRENADE_THROW] = AudioSfx.build_grenade_throw()
	_streams[CUE_GRENADE_BOUNCE] = AudioSfx.build_grenade_bounce()
	_streams[CUE_GRENADE_EXPLOSION] = AudioSfx.build_grenade_explosion()
	_build_pool()


func play_shot(low_ammo: bool = false) -> void:
	_play_cue(CUE_SHOT_LOW_AMMO if low_ammo else CUE_SHOT)


func play_reload() -> void:
	_play_cue(CUE_RELOAD)


func play_hit(is_crit: bool, is_kill: bool = false) -> void:
	_play_cue(CUE_HIT_CRIT if is_crit else CUE_HIT_BODY)
	if is_kill:
		_play_cue(CUE_KILL_CONFIRM)


func play_auto_rifle_shot(low_ammo: bool = false) -> void:
	_play_cue(CUE_AR_SHOT_LOW_AMMO if low_ammo else CUE_AR_SHOT)


func play_grenade_throw() -> void:
	_play_cue(CUE_GRENADE_THROW)


func play_grenade_bounce() -> void:
	_play_cue(CUE_GRENADE_BOUNCE)


func play_grenade_explosion() -> void:
	_play_cue(CUE_GRENADE_EXPLOSION)


func get_cached_stream(cue_name: StringName) -> AudioStreamWAV:
	return _streams.get(cue_name) as AudioStreamWAV


func get_pool_size() -> int:
	return _players.size()


func _build_pool() -> void:
	for i: int in range(POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "CuePlayer%d" % i
		player.bus = &"Master"
		add_child(player)
		_players.append(player)


func _play_cue(cue_name: StringName) -> void:
	var stream: AudioStreamWAV = get_cached_stream(cue_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return
	if player.playing:
		player.stop()
	player.stream = stream
	player.play()


func _acquire_player() -> AudioStreamPlayer:
	if _players.is_empty():
		return null
	for offset: int in range(_players.size()):
		var index: int = (_next_player_index + offset) % _players.size()
		var candidate: AudioStreamPlayer = _players[index]
		if not candidate.playing:
			_next_player_index = (index + 1) % _players.size()
			return candidate
	var stolen: AudioStreamPlayer = _players[_next_player_index]
	_next_player_index = (_next_player_index + 1) % _players.size()
	return stolen
