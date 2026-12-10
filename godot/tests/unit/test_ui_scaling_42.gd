extends GutTest
## Regression tests for Issue #42: UI zoom must not push HUD elements off-screen.
## At any zoom level (50%-200%), every HUD widget rect must lie fully within
## the viewport.

const VIEWPORT_W: int = 1920
const VIEWPORT_H: int = 1080


func test_combat_hud_root_not_scaled_at_200_percent() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	hud.on_ui_scale_changed(2.0)
	assert_eq(hud.scale, Vector2.ONE, "Zoom must NOT scale the root Control transform")


func test_combat_hud_root_not_scaled_at_50_percent() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	hud.on_ui_scale_changed(0.5)
	assert_eq(hud.scale, Vector2.ONE, "Zoom must NOT scale the root Control transform at min zoom")


func test_hud_widget_rects_within_viewport_at_200_percent() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud.set_size(Vector2(VIEWPORT_W, VIEWPORT_H))
	hud.on_ui_scale_changed(2.0)

	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(VIEWPORT_W, VIEWPORT_H))

	for child: Node in hud.get_children():
		if not (child is Control):
			continue
		var ctrl: Control = child as Control
		# BlindFlashOverlay should be full-screen; skip it
		if ctrl is BlindFlashOverlay:
			continue
		var child_rect: Rect2 = ctrl.get_global_rect()
		assert_true(
			viewport_rect.encloses(child_rect),
			(
				"%s rect %s must be inside viewport %s at 200%% zoom"
				% [ctrl.name, child_rect, viewport_rect]
			),
		)


func test_hud_widget_rects_within_viewport_at_50_percent() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud.set_size(Vector2(VIEWPORT_W, VIEWPORT_H))
	hud.on_ui_scale_changed(0.5)

	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(VIEWPORT_W, VIEWPORT_H))

	for child: Node in hud.get_children():
		if not (child is Control):
			continue
		var ctrl: Control = child as Control
		if ctrl is BlindFlashOverlay:
			continue
		var child_rect: Rect2 = ctrl.get_global_rect()
		assert_true(
			viewport_rect.encloses(child_rect),
			(
				"%s rect %s must be inside viewport %s at 50%% zoom"
				% [ctrl.name, child_rect, viewport_rect]
			),
		)


func test_specific_widgets_at_extreme_zoom() -> void:
	# Verify each named HUD component is fully visible at 200%
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud.set_size(Vector2(VIEWPORT_W, VIEWPORT_H))
	hud.on_ui_scale_changed(2.0)

	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(VIEWPORT_W, VIEWPORT_H))

	# Combat HUD widgets
	var vitals: VitalsHudWidget = hud.get_vitals_widget()
	if vitals != null:
		assert_true(
			viewport_rect.encloses(vitals.get_global_rect()),
			"Vitals must be fully inside viewport at 200%",
		)

	var ability: AbilityStackWidget = hud.get_ability_stack_widget()
	if ability != null:
		assert_true(
			viewport_rect.encloses(ability.get_global_rect()),
			"Ability widget must be fully inside viewport at 200%",
		)

	var badge: ElementModeBadge = hud.get_element_badge()
	if badge != null:
		assert_true(
			viewport_rect.encloses(badge.get_global_rect()),
			"Element badge must be fully inside viewport at 200%",
		)

	var reticle: DynamicReticle = hud.get_dynamic_reticle()
	if reticle != null:
		assert_true(
			viewport_rect.encloses(reticle.get_global_rect()),
			"Dynamic reticle must be fully inside viewport at 200%",
		)
