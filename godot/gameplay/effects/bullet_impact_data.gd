class_name BulletImpactData
extends Resource

@export var capacity: int
@export var lifetime: float
@export var fade: float
@export var eviction: float
@export var diameter: float
@export var offset: float
@export var dust_size: float
@export var dust_time: float
@export var spark_size: float
@export var spark_time: float


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if capacity <= 0 or not (lifetime > fade and fade >= eviction and eviction > 0):
		errors.append("Invalid mark capacity or fade intervals")
	if minf(diameter, offset) <= 0 or minf(dust_size, spark_size) <= 0:
		errors.append("Impact dimensions must be positive")
	if minf(dust_time, spark_time) <= 0:
		errors.append("Particle lifetimes must be positive")
	return errors
