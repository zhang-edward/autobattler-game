class_name SuperMeter
extends RefCounted

## A team's super meter for one round. Fills from damage dealt and taken (so
## a team that's behind still gets its super), and a little from blocking.
## When it's full, the team's hero on the field can use their super.

const MAX_VALUE := 100.0
# TUNE: meter for a whole health bar dealt or taken, or a whole fatigue bar
# blocked; a hit gives its share. So supers charge as fast at every level.
const PER_HEALTH_BAR_DEALT := 150.0
const PER_HEALTH_BAR_TAKEN := 100.0
const PER_FATIGUE_BAR_BLOCKED := 11.0

var value := 0.0


func add(amount: float) -> void:
	value = minf(value + amount, MAX_VALUE)


func is_full() -> bool:
	return value >= MAX_VALUE


func spend() -> void:
	value = 0.0
