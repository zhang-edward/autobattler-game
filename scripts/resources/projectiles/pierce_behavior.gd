class_name PierceBehavior
extends ProjectileBehavior

## Passes through this many hits before a hit ends it
@export var count := 1

func on_hit(_projectile: Projectile, _target: SkirmishEntity) -> bool:
	if count <= 0:
		return false
	count -= 1
	return true
