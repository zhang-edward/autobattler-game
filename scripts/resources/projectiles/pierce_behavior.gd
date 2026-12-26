class_name PierceBehavior
extends ProjectileBehavior

@export var count := 1

func on_hit(_projectile: Projectile, _target: SkirmishEntity) -> bool:
	if count <= 0:
		return false
	count -= 1
	return true
