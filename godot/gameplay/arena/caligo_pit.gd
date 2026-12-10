class_name CaligoPit
extends Node3D
## Circular recessed bowl pit (5 m deep) for CQC duels.
## Trap-and-release: a player who enters is trapped until an enemy in the pit dies.
## After release the floor cycles up/down on a 4 s period for the jump-out window.
## Rising mode lifts the floor into the sky, leaving a hole.

signal player_trapped
signal trap_released
signal rise_started

enum State { IDLE, TRAPPED, RELEASED, RISING, RISEN }

const CYCLE_PERIOD: float = 4.0
const RISE_SPEED: float = 3.0
const RISE_TARGET_Y: float = 20.0
const FLOOR_EXTENTS_Y: float = 5.0

var _state: int = State.IDLE
var _enemy: CombatTarget = null
var _has_player: bool = false
var _cycle_time: float = 0.0
var _floor_base_y: float = 0.0
var _floor_node: Node3D = null
var _rise_phase: float = 0.0


func _ready() -> void:
	_floor_node = get_node_or_null("FloorAssembly") as Node3D
	if _floor_node != null:
		_floor_base_y = _floor_node.position.y


## Called by parent when a player enters the pit area.
func register_player() -> void:
	_has_player = true
	if _state == State.IDLE and _enemy != null:
		_enter_trapped()


## Called by parent when an enemy is placed in or enters the pit.
func register_enemy(enemy: CombatTarget) -> void:
	if _enemy != null and _enemy != enemy:
		_disconnect_enemy(_enemy)
	_enemy = enemy
	if not _enemy.eliminated.is_connected(_on_enemy_eliminated):
		_enemy.eliminated.connect(_on_enemy_eliminated)
	if _state == State.IDLE and _has_player:
		_enter_trapped()


func is_trapped() -> bool:
	return _state == State.TRAPPED


func is_released() -> bool:
	return _state == State.RELEASED


func is_rising() -> bool:
	return _state == State.RISING


## Switch the pit to rising mode (one-way, single transition).
func begin_rise() -> void:
	if _state == State.RISING or _state == State.RISEN:
		return
	_state = State.RISING
	_cycle_time = 0.0
	_has_player = false
	rise_started.emit()


## Advance the pit state by delta seconds.
func step_cycle(delta: float) -> void:
	if delta <= 0.0:
		return
	if _state in [State.RELEASED, State.RISING]:
		_cycle_time += delta
		if _floor_node != null:
			_apply_floor_cycle()


func step_rise(delta: float) -> void:
	if delta <= 0.0 or _state != State.RISING:
		return
	_cycle_time += delta
	if _floor_node != null:
		var progress: float = _cycle_time * RISE_SPEED
		_floor_node.position.y = _floor_base_y + progress
		if _floor_node.position.y >= _floor_base_y + RISE_TARGET_Y:
			_floor_node.position.y = _floor_base_y + RISE_TARGET_Y
			_state = State.RISEN


## Return the current floor Y position (for testing).
func get_floor_y() -> float:
	if _floor_node == null:
		return 0.0
	return _floor_node.position.y


func _enter_trapped() -> void:
	_state = State.TRAPPED
	_cycle_time = 0.0
	player_trapped.emit()


func _on_enemy_eliminated(_hit_position: Vector3) -> void:
	if _state == State.TRAPPED:
		_state = State.RELEASED
		_cycle_time = 0.0
		trap_released.emit()


func _apply_floor_cycle() -> void:
	if _state == State.RELEASED:
		var t: float = _cycle_time / CYCLE_PERIOD
		var amplitude: float = FLOOR_EXTENTS_Y * 0.5
		var offset: float = sin(t * TAU) * amplitude
		_floor_node.position.y = _floor_base_y + offset
	elif _state == State.RISING:
		var progress: float = _cycle_time * RISE_SPEED
		_floor_node.position.y = _floor_base_y + progress
		if _floor_node.position.y >= _floor_base_y + RISE_TARGET_Y:
			_floor_node.position.y = _floor_base_y + RISE_TARGET_Y
			_state = State.RISEN


func _disconnect_enemy(enemy: CombatTarget) -> void:
	if enemy.eliminated.is_connected(_on_enemy_eliminated):
		enemy.eliminated.disconnect(_on_enemy_eliminated)
