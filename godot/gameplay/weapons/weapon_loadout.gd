class_name WeaponLoadout
extends RefCounted
## Two-slot weapon loadout state machine: owns per-slot WeaponState and swap timing.

const SWAP_SECONDS: float = 0.28

var slots: Array[WeaponState] = []
var active_index: int = 0
var is_swapping: bool = false
var swap_remaining: float = 0.0


func _init(p_weapons: Array[WeaponData] = []) -> void:
	for weapon_data: WeaponData in p_weapons:
		slots.append(WeaponState.new(weapon_data))
	active_index = 0


func get_active_state() -> WeaponState:
	return get_slot_state(active_index)


func get_holstered_state() -> WeaponState:
	for index: int in range(slots.size()):
		if index != active_index:
			return slots[index]
	return null


func get_slot_state(index: int) -> WeaponState:
	if index < 0 or index >= slots.size():
		return null
	return slots[index]


func get_active_index() -> int:
	return active_index


func get_slot_count() -> int:
	return slots.size()


func is_swapping_weapons() -> bool:
	return is_swapping


func get_swap_progress() -> float:
	if not is_swapping or SWAP_SECONDS <= 0.0:
		return 1.0
	return clampf(1.0 - swap_remaining / SWAP_SECONDS, 0.0, 1.0)


func can_fire() -> bool:
	if is_swapping:
		return false
	var active: WeaponState = get_active_state()
	return active != null and active.can_fire()


func start_swap(target_index: int) -> bool:
	if is_swapping:
		return false
	if target_index < 0 or target_index >= slots.size():
		return false
	if target_index == active_index:
		return false
	_cancel_reload(get_active_state())
	active_index = target_index
	is_swapping = true
	swap_remaining = SWAP_SECONDS
	return true


func cycle_weapon() -> bool:
	if slots.is_empty():
		return false
	var target_index: int = (active_index + 1) % slots.size()
	return start_swap(target_index)


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	if is_swapping:
		swap_remaining = maxf(0.0, swap_remaining - delta)
		if swap_remaining <= 0.0:
			is_swapping = false
	var active: WeaponState = get_active_state()
	if active != null:
		active.tick(delta)


func _cancel_reload(state: WeaponState) -> void:
	if state == null:
		return
	state.is_reloading = false
	state.reload_remaining = 0.0
	state.auto_reload_pending = false
	state.auto_reload_remaining = 0.0
