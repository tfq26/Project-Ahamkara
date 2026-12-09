class_name LookMath
extends RefCounted


static func apply_stick_curve(
	raw: Vector2, deadzone: float = 0.12, exponent: float = 1.8
) -> Vector2:
	var magnitude: float = raw.length()
	if magnitude <= deadzone or magnitude <= 0.0:
		return Vector2.ZERO

	var clamped_magnitude: float = minf(magnitude, 1.0)
	var available_range: float = maxf(1.0 - deadzone, 0.0001)
	var normalized_magnitude: float = clampf(
		(clamped_magnitude - deadzone) / available_range, 0.0, 1.0
	)
	return raw.normalized() * pow(normalized_magnitude, exponent)
