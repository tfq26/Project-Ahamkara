extends GutTest

const PIT_SCENE: PackedScene = preload("res://scenes/maps/zones/caligo_pit.tscn")
const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const CYCLE_PERIOD: float = 4.0
const PERIOD_TOLERANCE: float = 0.05


func test_jumping_into_pit_traps_player() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	var enemy: CombatTarget = _make_enemy(pit)
	watch_signals(pit)

	pit.register_enemy(enemy)
	pit.register_player()

	assert_signal_emitted(pit, "player_trapped")
	assert_true(pit.is_trapped())


func test_kill_inside_releases_trap() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	var enemy: CombatTarget = _make_enemy(pit)
	pit.register_enemy(enemy)
	pit.register_player()
	watch_signals(pit)

	assert_true(pit.is_trapped())
	enemy.eliminated.emit(Vector3.ZERO)

	assert_signal_emitted(pit, "trap_released")
	assert_false(pit.is_trapped())
	assert_true(pit.is_released())


func test_floor_cycle_period_is_4_seconds() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	pit.set_process(false)
	var enemy: CombatTarget = _make_enemy(pit)
	pit.register_enemy(enemy)
	pit.register_player()

	# Trap then release by killing enemy.
	enemy.eliminated.emit(Vector3.ZERO)
	assert_true(pit.is_released())
	assert_false(pit.is_trapped())

	# Step one full cycle in small increments and measure floor position.
	var start_y: float = pit.get_floor_y()
	var accumulated: float = 0.0
	var step_count: int = 80
	var step: float = CYCLE_PERIOD / float(step_count)
	for i: int in range(step_count):
		pit.step_cycle(step)
		accumulated += step

	# After one full period the floor should return to its starting position.
	assert_almost_eq(accumulated, CYCLE_PERIOD, 0.001)
	assert_almost_eq(pit.get_floor_y(), start_y, PERIOD_TOLERANCE)


func test_rising_mode_lifts_floor_and_leaves_hole() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	pit.set_process(false)
	watch_signals(pit)

	var start_y: float = pit.get_floor_y()
	pit.begin_rise()

	assert_signal_emitted(pit, "rise_started")
	assert_true(pit.is_rising())

	# Advance rise by a few seconds — floor should be notably higher.
	pit.step_rise(2.0)
	assert_gt(pit.get_floor_y(), start_y + 1.0, "Floor should rise after 2 seconds")

	# One-way: calling begin_rise again does not restart or change state.
	var y_after: float = pit.get_floor_y()
	pit.begin_rise()
	assert_almost_eq(pit.get_floor_y(), y_after, 0.001)
	assert_signal_emit_count(pit, "rise_started", 1)


func test_trap_does_not_trigger_without_enemy() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	watch_signals(pit)

	pit.register_player()
	assert_false(pit.is_trapped())
	assert_signal_not_emitted(pit, "player_trapped")


func test_trap_does_not_trigger_after_release() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	watch_signals(pit)
	var enemy_a: CombatTarget = _make_enemy(pit)
	pit.register_enemy(enemy_a)
	pit.register_player()
	assert_true(pit.is_trapped())

	# Kill first enemy — trap releases.
	enemy_a.eliminated.emit(Vector3.ZERO)
	assert_true(pit.is_released())
	assert_false(pit.is_trapped())

	# Place a second enemy while player is still inside. No re-trap after release.
	var enemy_b: CombatTarget = _make_enemy(pit)
	pit.register_enemy(enemy_b)
	assert_false(pit.is_trapped(), "Should not re-trap after release")
	assert_signal_emit_count(pit, "player_trapped", 1)


func test_rising_mode_releases_trap() -> void:
	var pit: CaligoPit = PIT_SCENE.instantiate() as CaligoPit
	add_child_autofree(pit)
	var enemy: CombatTarget = _make_enemy(pit)
	pit.register_enemy(enemy)
	pit.register_player()
	assert_true(pit.is_trapped())

	pit.begin_rise()
	assert_false(pit.is_trapped())
	assert_false(pit.is_released())
	assert_true(pit.is_rising())


func _make_enemy(parent: Node3D) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	parent.add_child(target)
	target.set_process(false)
	return target
