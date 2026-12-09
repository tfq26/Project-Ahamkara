extends GutTest
## Behavioral invariant tests for AbilityData/AbilityState and MovementState.

const FRAG_PATH: String = "res://data/abilities/frag_grenade.tres"


func test_frag_grenade_resource_loads_and_validates() -> void:
	var data: AbilityData = load(FRAG_PATH) as AbilityData
	assert_not_null(data, "frag_grenade.tres should load as AbilityData")
	assert_eq(data.validate().size(), 0, "frag_grenade.tres should pass validation")
	assert_eq(data.ability_id, &"frag_grenade", "Frag ability id should be stable")
	assert_eq(data.display_name, "FRAG", "Frag display name should be stable")
	assert_almost_eq(data.cooldown_seconds, 8.0, 0.0001)
	assert_almost_eq(data.max_damage, 120.0, 0.0001)
	assert_almost_eq(data.blast_radius, 5.5, 0.0001)
	assert_almost_eq(data.fuse_seconds, 1.25, 0.0001)
	assert_almost_eq(data.throw_speed, 19.5, 0.0001)
	assert_almost_eq(data.upward_boost, 3.2, 0.0001)
	assert_almost_eq(data.bounce_damping, 0.45, 0.0001)
	assert_eq(data.max_bounces, 1)
	assert_true(data.detonate_on_target_hit)


func test_ability_data_validate_rejects_invalid_values() -> void:
	var data: AbilityData = AbilityData.new()
	assert_eq(data.validate().size(), 0, "Default AbilityData should be valid")

	data.cooldown_seconds = 0.0
	assert_gt(data.validate().size(), 0, "Zero cooldown must be rejected")
	data.cooldown_seconds = 8.0

	data.max_damage = 0.0
	assert_gt(data.validate().size(), 0, "Zero damage must be rejected")
	data.max_damage = 120.0

	data.blast_radius = 0.0
	assert_gt(data.validate().size(), 0, "Zero blast radius must be rejected")
	data.blast_radius = 5.5

	data.bounce_damping = 1.5
	assert_gt(data.validate().size(), 0, "Out-of-range bounce damping must be rejected")
	data.bounce_damping = -0.1
	assert_gt(data.validate().size(), 0, "Negative bounce damping must be rejected")
	data.bounce_damping = 0.45

	data.ability_id = &""
	assert_gt(data.validate().size(), 0, "Empty ability id must be rejected")
	data.ability_id = &"frag_grenade"

	data.display_name = ""
	assert_gt(data.validate().size(), 0, "Empty display name must be rejected")
	data.display_name = "FRAG"

	data.throw_speed = 0.0
	assert_gt(data.validate().size(), 0, "Zero throw speed must be rejected")
	data.throw_speed = 19.5

	data.fuse_seconds = 0.0
	assert_gt(data.validate().size(), 0, "Zero fuse must be rejected")
	data.fuse_seconds = 1.25

	data.upward_boost = -0.5
	assert_gt(data.validate().size(), 0, "Negative upward boost must be rejected")
	data.upward_boost = 3.2

	data.max_bounces = -1
	assert_gt(data.validate().size(), 0, "Negative max bounces must be rejected")
	data.max_bounces = 1

	assert_eq(data.validate().size(), 0, "Restored AbilityData should be valid again")


func test_ability_state_defaults_to_new_data_when_null() -> void:
	var state: AbilityState = AbilityState.new()
	assert_not_null(state.data, "Null AbilityData should fall back to a fresh instance")
	assert_true(state.is_ready(), "Fresh ability should be ready")
	assert_almost_eq(
		state.get_cooldown_ratio(), 1.0, 0.0001, "Ready ability should be fully charged"
	)


func test_ability_state_gates_trigger_and_ticks_cooldown() -> void:
	var data: AbilityData = AbilityData.new()
	data.cooldown_seconds = 4.0
	var state: AbilityState = AbilityState.new(data)

	assert_true(state.is_ready(), "Ability should start ready")
	assert_almost_eq(state.get_cooldown_ratio(), 1.0, 0.0001)

	assert_true(state.try_trigger(), "Ready ability should trigger")
	assert_almost_eq(state.cooldown_remaining, 4.0, 0.0001, "Trigger should arm full cooldown")
	assert_false(state.is_ready(), "Ability should be on cooldown after triggering")
	assert_almost_eq(state.get_cooldown_ratio(), 0.0, 0.0001)

	assert_false(state.try_trigger(), "Re-trigger must fail while on cooldown")
	assert_almost_eq(
		state.cooldown_remaining, 4.0, 0.0001, "Failed trigger must not re-arm cooldown"
	)

	state.tick(2.0)
	assert_almost_eq(state.cooldown_remaining, 2.0, 0.0001)
	assert_almost_eq(
		state.get_cooldown_ratio(), 0.5, 0.0001, "Half cooldown should read half charge"
	)

	state.tick(10.0)
	assert_almost_eq(state.cooldown_remaining, 0.0, 0.0001, "Cooldown must clamp at zero")
	assert_true(state.is_ready(), "Ability should be ready once cooldown elapses")
	assert_almost_eq(state.get_cooldown_ratio(), 1.0, 0.0001)
	assert_true(state.try_trigger(), "Ability should trigger again after cooldown")


func test_movement_state_sprint_hold_mode() -> void:
	var state: MovementState = MovementState.new()

	_step(state, true, false, false, false, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sprinting, "Holding sprint while moving forward should sprint")
	assert_almost_eq(state.get_speed_multiplier(), MovementState.SPRINT_MULTIPLIER, 0.0001)

	_step(state, false, false, false, false, Vector3.FORWARD, true, true, false)
	assert_false(state.is_sprinting, "Releasing held sprint should stop sprinting")

	_step(state, true, false, false, false, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sprinting)
	_step(state, true, false, false, false, Vector3.FORWARD, false, true, false)
	assert_false(state.is_sprinting, "Stopping forward movement should stop sprinting")


func test_movement_state_sprint_toggle_mode_and_cancel() -> void:
	var state: MovementState = MovementState.new()

	_step(state, false, true, false, false, Vector3.FORWARD, true, true, true)
	assert_true(state.is_sprinting, "Toggle press should latch sprint in toggle mode")

	_step(state, false, false, false, false, Vector3.FORWARD, true, true, true)
	assert_true(state.is_sprinting, "Toggled sprint should persist without holding the button")

	state.cancel_sprint()
	assert_false(state.is_sprinting, "cancel_sprint should stop sprinting")
	_step(state, false, false, false, false, Vector3.FORWARD, true, true, true)
	assert_false(state.is_sprinting, "cancel_sprint should clear the latched toggle")

	_step(state, false, true, false, false, Vector3.FORWARD, true, true, true)
	assert_true(state.is_sprinting, "Toggle press should re-latch sprint after cancel")
	_step(state, false, false, false, false, Vector3.FORWARD, false, true, true)
	assert_false(state.is_sprinting, "Standing still should clear the latched toggle")


func test_movement_state_hold_ignored_in_toggle_mode() -> void:
	var state: MovementState = MovementState.new()

	_step(state, true, false, false, false, Vector3.FORWARD, true, true, true)
	assert_false(state.is_sprinting, "Held sprint should be ignored while toggle mode is active")


func test_movement_state_sprinting_crouch_starts_slide_with_boost() -> void:
	var state: MovementState = MovementState.new()

	_step(state, true, false, false, false, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sprinting)

	_step(state, true, false, true, true, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sliding, "Crouch while sprinting on the ground should start a slide")
	assert_false(state.is_sprinting, "Slide should consume the sprint state")
	assert_true(state.is_crouching, "Slide should read as crouched")
	assert_almost_eq(state.slide_remaining, MovementState.SLIDE_DURATION_SECONDS, 0.0001)
	assert_eq(state.slide_direction, Vector3.FORWARD)
	assert_almost_eq(
		state.get_speed_multiplier(),
		MovementState.SLIDE_INITIAL_MULTIPLIER,
		0.0001,
		"A fresh slide should carry the boosted initial speed"
	)
	assert_almost_eq(state.get_target_eye_height(), MovementState.CROUCH_EYE_HEIGHT, 0.0001)


func test_movement_state_slide_ends_into_crouch_when_crouch_held() -> void:
	var state: MovementState = MovementState.new()
	_start_slide(state)
	assert_true(state.is_sliding)

	_advance(state, MovementState.SLIDE_DURATION_SECONDS, true, true)
	assert_false(state.is_sliding, "Slide should end when its duration elapses")
	assert_true(state.is_crouching, "Holding crouch through slide end should settle into crouch")
	assert_almost_eq(state.slide_cooldown, MovementState.SLIDE_COOLDOWN_SECONDS, 0.0001)
	assert_almost_eq(state.get_speed_multiplier(), MovementState.CROUCH_MULTIPLIER, 0.0001)


func test_movement_state_slide_ends_into_stand_when_crouch_released() -> void:
	var state: MovementState = MovementState.new()
	_start_slide(state)

	_advance(state, MovementState.SLIDE_DURATION_SECONDS, false, true)
	assert_false(state.is_sliding, "Slide should end when its duration elapses")
	assert_false(state.is_crouching, "Releasing crouch should return to standing")
	assert_almost_eq(state.get_speed_multiplier(), MovementState.WALK_MULTIPLIER, 0.0001)


func test_movement_state_airborne_ends_slide() -> void:
	var state: MovementState = MovementState.new()
	_start_slide(state)

	_step(state, false, false, true, false, Vector3.FORWARD, false, false, false)
	assert_false(state.is_sliding, "Leaving the ground should end the slide")
	assert_false(state.is_crouching, "Airborne slide end should not force crouch")


func test_movement_state_slide_respects_cooldown() -> void:
	var state: MovementState = MovementState.new()
	_start_slide(state)

	_advance(state, MovementState.SLIDE_DURATION_SECONDS, false, true)
	assert_false(state.is_sliding)
	assert_almost_eq(state.slide_cooldown, MovementState.SLIDE_COOLDOWN_SECONDS, 0.0001)

	_step(state, true, false, false, false, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sprinting, "Player should be able to sprint after a slide")

	_step(state, true, false, true, true, Vector3.FORWARD, true, true, false)
	assert_false(state.is_sliding, "Slide must not start while the cooldown is active")

	state.step(1.0, true, false, false, false, Vector3.FORWARD, true, true, false)
	_step(state, true, false, true, true, Vector3.FORWARD, true, true, false)
	assert_true(state.is_sliding, "Slide should start again once the cooldown expires")


func test_movement_state_stationary_crouch_reduces_speed_and_eye_height() -> void:
	var state: MovementState = MovementState.new()

	_step(state, false, false, true, true, Vector3.ZERO, false, true, false)
	assert_false(state.is_sliding, "Stationary crouch should not start a slide")
	assert_true(state.is_crouching, "Holding crouch should crouch")
	assert_almost_eq(state.get_speed_multiplier(), MovementState.CROUCH_MULTIPLIER, 0.0001)
	assert_almost_eq(state.get_target_eye_height(), MovementState.CROUCH_EYE_HEIGHT, 0.0001)

	for _i: int in range(30):
		_step(state, false, false, true, false, Vector3.ZERO, false, true, false)
	assert_lt(
		state.current_eye_height,
		MovementState.STANDING_EYE_HEIGHT,
		"Crouch should damp the eye height down over time"
	)
	assert_almost_eq(state.current_eye_height, MovementState.CROUCH_EYE_HEIGHT, 0.01)


func test_movement_state_reset_restores_standing_defaults() -> void:
	var state: MovementState = MovementState.new()
	_start_slide(state)
	assert_true(state.is_sliding)

	state.reset()
	assert_false(state.is_sliding)
	assert_false(state.is_crouching)
	assert_false(state.is_sprinting)
	assert_almost_eq(state.slide_remaining, 0.0, 0.0001)
	assert_almost_eq(state.slide_cooldown, 0.0, 0.0001)
	assert_almost_eq(state.current_eye_height, MovementState.STANDING_EYE_HEIGHT, 0.0001)
	assert_eq(state.slide_direction, Vector3.ZERO)
	assert_almost_eq(state.get_speed_multiplier(), MovementState.WALK_MULTIPLIER, 0.0001)


func _step(
	state: MovementState,
	sprint_held: bool,
	sprint_toggle_pressed: bool,
	crouch_held: bool,
	crouch_just_pressed: bool,
	move_dir: Vector3,
	is_moving_forward: bool,
	is_grounded: bool,
	sprint_toggle_mode: bool
) -> void:
	state.step(
		0.016,
		sprint_held,
		sprint_toggle_pressed,
		crouch_held,
		crouch_just_pressed,
		move_dir,
		is_moving_forward,
		is_grounded,
		sprint_toggle_mode
	)


func _start_slide(state: MovementState) -> void:
	_step(state, true, false, false, false, Vector3.FORWARD, true, true, false)
	_step(state, true, false, true, true, Vector3.FORWARD, true, true, false)


func _advance(state: MovementState, delta: float, crouch_held: bool, is_grounded: bool) -> void:
	state.step(delta, false, false, crouch_held, false, Vector3.FORWARD, false, is_grounded, false)
