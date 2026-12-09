class_name BarrierData
extends Resource
## Data-driven definition for deployable element barriers.
## The barrier is quick-cast at the player's feet; one cooldown slot (~25 s),
## one element-swappable kit that matches the AR's current element stance.

## DamageType.Type matching the barrier's element (MECH=0, PHOTON=1, DOPPLER=2).
@export var element_type: int = DamageType.Type.MECH
## Total hit points the barrier can absorb before being destroyed.
@export_range(1.0, 2000.0, 1.0) var max_health: float = 400.0
## Seconds from placement until the barrier is fully deployed (blocks bullets).
@export_range(0.1, 5.0, 0.05) var deploy_seconds: float = 1.0
## Width (X), height (Y), depth (Z) of the barrier collision box.
@export var barrier_size: Vector3 = Vector3(2.0, 1.5, 0.3)
## Cooldown before the barrier ability can be used again.
@export_range(0.5, 60.0, 0.25) var cooldown_seconds: float = 25.0

# -- Photon-specific fields --
## Radius within which enemies are blinded when a Photon barrier is destroyed.
@export_range(0.0, 20.0, 0.5) var blind_radius: float = 5.0

# -- Doppler-specific fields --
## Radius for the deploy-complete and charge-pulse knockback impulse.
@export_range(0.0, 20.0, 0.5) var knockback_radius: float = 5.0
## Impulse strength in m/s applied at the centre of the knockback radius.
@export_range(0.0, 30.0, 0.5) var knockback_impulse_mps: float = 14.0
## Inner radius where full impulse is applied (outer radius falls off linearly).
@export_range(0.0, 20.0, 0.5) var knockback_full_radius: float = 2.5
## Number of Doppler-damage hits required to re-trigger the knockback pulse.
@export_range(1, 50, 1) var doppler_charge_threshold: int = 8


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if not DamageType.is_valid(element_type):
		errors.append("element_type must be a valid DamageType.Type value (0-2)")
	if max_health <= 0.0:
		errors.append("max_health must be > 0")
	if deploy_seconds <= 0.0:
		errors.append("deploy_seconds must be > 0")
	if barrier_size.x <= 0.0 or barrier_size.y <= 0.0 or barrier_size.z <= 0.0:
		errors.append("barrier_size x/y/z must all be > 0")
	if cooldown_seconds <= 0.0:
		errors.append("cooldown_seconds must be > 0")
	if blind_radius < 0.0:
		errors.append("blind_radius must be >= 0")
	if knockback_radius < 0.0:
		errors.append("knockback_radius must be >= 0")
	if knockback_impulse_mps < 0.0:
		errors.append("knockback_impulse_mps must be >= 0")
	if knockback_full_radius < 0.0 or knockback_full_radius > knockback_radius:
		errors.append("knockback_full_radius must be >= 0 and <= knockback_radius")
	if doppler_charge_threshold < 1:
		errors.append("doppler_charge_threshold must be >= 1")
	if element_type == DamageType.Type.PHOTON and blind_radius <= 0.0:
		errors.append("PHOTON barrier must have blind_radius > 0")
	if element_type == DamageType.Type.DOPPLER and knockback_radius <= 0.0:
		errors.append("DOPPLER barrier must have knockback_radius > 0")
	return errors
