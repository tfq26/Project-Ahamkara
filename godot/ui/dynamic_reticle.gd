class_name DynamicReticle
extends Control
## Halo / Destiny-inspired custom-drawn hip-fire reticle.
## Draws crisp vector shapes via _draw() — zero blurry scaled fonts.
## Active reticle components + read-only getters for GUT testing.

enum WeaponStyle {
	STYLE_PRECISION = 0,
	STYLE_CARBINE = 1,
}

const BASE_RADIUS_PRECISION: float = 10.0
const BASE_RADIUS_CARBINE: float = 14.0
const MAX_BLOOM_PIXELS: float = 28.0
const BLOOM_DECAY_SPEED: float = 12.0
const SPREAD_SMOOTH_SPEED: float = 16.0
const NOMINAL_COLOR: Color = Color(0.95, 0.97, 1.0, 0.92)
const TARGET_HOSTILE_COLOR: Color = Color(1.0, 0.25, 0.25, 0.96)
const SPRINT_OR_RELOAD_ALPHA: float = 0.35
const OUTLINE_COLOR: Color = Color(0.04, 0.06, 0.09, 0.78)

## Tick half-length in pixels (perpendicular line extending from each radius point).
const TICK_LENGTH: float = 6.0
## Carbine arc angular span in degrees on each side of the 45° line.
const CARBINE_ARC_HALF_SPAN: float = 30.0
## Number of line segments used to draw each carbine arc.
const CARBINE_ARC_SEGMENTS: int = 8
## Center dot radius in pixels.
const CENTER_DOT_RADIUS: float = 1.0

# --- Private state ---
var _weapon_style: WeaponStyle = WeaponStyle.STYLE_PRECISION
var _current_bloom: float = 0.0
var _movement_spread: float = 0.0
var _current_spread: float = 0.0
var _ads_blend: float = 0.0
var _target_hovered: bool = false
var _is_sprinting: bool = false
var _is_reloading: bool = false
var _ui_zoom: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	step_reticle(delta)


# --- Call-Down API ---


func set_weapon_style(style: WeaponStyle) -> void:
	_weapon_style = style


func add_bloom(pixels: float) -> void:
	if pixels <= 0.0:
		return
	_current_bloom = minf(_current_bloom + pixels, MAX_BLOOM_PIXELS)


func set_movement_spread(pixels: float) -> void:
	_movement_spread = maxf(0.0, pixels)


func set_ads_blend(ads_blend: float) -> void:
	_ads_blend = clampf(ads_blend, 0.0, 1.0)


func set_target_hovered(hovered: bool) -> void:
	_target_hovered = hovered


func set_sprinting(sprinting: bool) -> void:
	_is_sprinting = sprinting


func set_reloading(reloading: bool) -> void:
	_is_reloading = reloading


func set_ui_scale(zoom: float) -> void:
	_ui_zoom = zoom
	queue_redraw()


func step_reticle(delta: float) -> void:
	if delta <= 0.0:
		return
	_current_bloom = maxf(0.0, _current_bloom - BLOOM_DECAY_SPEED * delta)
	var target_spread: float = _current_bloom + _movement_spread
	_current_spread = lerpf(_current_spread, target_spread, minf(SPREAD_SMOOTH_SPEED * delta, 1.0))
	queue_redraw()


# --- Read-only getters for testing ---


func get_weapon_style() -> WeaponStyle:
	return _weapon_style


func get_current_gap() -> float:
	return _base_radius() + _current_spread


func get_current_color() -> Color:
	return TARGET_HOSTILE_COLOR if _target_hovered else NOMINAL_COLOR


func get_effective_alpha() -> float:
	var base_alpha: float = clampf(1.0 - _ads_blend, 0.0, 1.0)
	if _is_sprinting or _is_reloading:
		return base_alpha * SPRINT_OR_RELOAD_ALPHA
	return base_alpha


func is_target_hovered() -> bool:
	return _target_hovered


# --- Drawing ---


func _draw() -> void:
	var gap: float = get_current_gap() * _ui_zoom
	var color: Color = get_current_color()
	var alpha: float = get_effective_alpha()
	if alpha <= 0.0:
		return

	var fg: Color = Color(color.r, color.g, color.b, color.a * alpha)
	var bg: Color = Color(
		OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, OUTLINE_COLOR.a * alpha
	)
	var center: Vector2 = get_rect().size * 0.5

	match _weapon_style:
		WeaponStyle.STYLE_PRECISION:
			_draw_precision_ticks(center, gap, bg, fg)
		WeaponStyle.STYLE_CARBINE:
			_draw_carbine_arcs(center, gap, bg, fg)

	_draw_circle_dot(center, bg, fg)


func _draw_precision_ticks(center: Vector2, gap: float, bg_color: Color, fg_color: Color) -> void:
	# Top tick: horizontal line at (center.x, center.y - gap)
	_draw_tick_line(
		Vector2(center.x - TICK_LENGTH * _ui_zoom, center.y - gap),
		Vector2(center.x + TICK_LENGTH * _ui_zoom, center.y - gap),
		bg_color,
		fg_color,
	)
	# Bottom tick: horizontal line at (center.x, center.y + gap)
	_draw_tick_line(
		Vector2(center.x - TICK_LENGTH * _ui_zoom, center.y + gap),
		Vector2(center.x + TICK_LENGTH * _ui_zoom, center.y + gap),
		bg_color,
		fg_color,
	)
	# Left tick: vertical line at (center.x - gap, center.y)
	_draw_tick_line(
		Vector2(center.x - gap, center.y - TICK_LENGTH * _ui_zoom),
		Vector2(center.x - gap, center.y + TICK_LENGTH * _ui_zoom),
		bg_color,
		fg_color,
	)
	# Right tick: vertical line at (center.x + gap, center.y)
	_draw_tick_line(
		Vector2(center.x + gap, center.y - TICK_LENGTH * _ui_zoom),
		Vector2(center.x + gap, center.y + TICK_LENGTH * _ui_zoom),
		bg_color,
		fg_color,
	)


func _draw_carbine_arcs(center: Vector2, gap: float, bg_color: Color, fg_color: Color) -> void:
	# Four arc brackets at 45° offsets: NE (45°), SE (135°), SW (225°), NW (315°)
	var base_angles: Array[float] = [45.0, 135.0, 225.0, 315.0]
	for base_deg: float in base_angles:
		var start_deg: float = base_deg - CARBINE_ARC_HALF_SPAN
		var end_deg: float = base_deg + CARBINE_ARC_HALF_SPAN
		_draw_arc_segment(center, gap, start_deg, end_deg, bg_color, fg_color)


func _draw_arc_segment(
	center: Vector2,
	radius: float,
	start_deg: float,
	end_deg: float,
	bg_color: Color,
	fg_color: Color,
) -> void:
	var step_deg: float = (end_deg - start_deg) / float(CARBINE_ARC_SEGMENTS)
	var points_bg: PackedVector2Array = PackedVector2Array()
	var points_fg: PackedVector2Array = PackedVector2Array()
	var thick_offset_bg: float = 1.8 * _ui_zoom  # Slightly thicker outline

	for i: int in range(CARBINE_ARC_SEGMENTS + 1):
		var angle_rad: float = deg_to_rad(start_deg + step_deg * float(i))
		var dir: Vector2 = Vector2(cos(angle_rad), sin(angle_rad))
		points_bg.append(center + dir * (radius - thick_offset_bg))
		points_bg.append(center + dir * (radius + thick_offset_bg))
		points_fg.append(center + dir * radius)

	# Draw outline as thicker multi-line
	for i: int in range(points_bg.size() / 2 - 1):
		var idx: int = i * 2
		draw_line(points_bg[idx], points_bg[idx + 2], bg_color, 2.5 * _ui_zoom)
		draw_line(points_bg[idx + 1], points_bg[idx + 3], bg_color, 2.5 * _ui_zoom)

	# Draw foreground arc as connected line segments
	for i: int in range(points_fg.size() - 1):
		draw_line(points_fg[i], points_fg[i + 1], fg_color, 1.5 * _ui_zoom)


func _draw_tick_line(from: Vector2, to: Vector2, bg_color: Color, fg_color: Color) -> void:
	# Dark outline strokes underneath
	var perp: Vector2 = (to - from).orthogonal().normalized() * 1.5 * _ui_zoom
	draw_line(from + perp, to + perp, bg_color, 2.5 * _ui_zoom)
	draw_line(from - perp, to - perp, bg_color, 2.5 * _ui_zoom)
	# Foreground stroke
	draw_line(from, to, fg_color, 1.5 * _ui_zoom)


func _draw_circle_dot(center: Vector2, bg_color: Color, fg_color: Color) -> void:
	draw_circle(center, (CENTER_DOT_RADIUS + 1.0) * _ui_zoom, bg_color)
	draw_circle(center, CENTER_DOT_RADIUS * _ui_zoom, fg_color)


# --- Helpers ---


func _base_radius() -> float:
	return (
		BASE_RADIUS_PRECISION
		if _weapon_style == WeaponStyle.STYLE_PRECISION
		else BASE_RADIUS_CARBINE
	)
