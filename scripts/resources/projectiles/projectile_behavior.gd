class_name ProjectileBehavior
extends Resource

## Something a projectile does on contact. Each projectile gets its own copy.

## Return true to keep flying after hitting `target`
func on_hit(_projectile: Projectile, _target: SkirmishEntity) -> bool:
	return false

## Return true if it keeps going after reaching a side wall
func on_wall(_projectile: Projectile) -> bool:
	return false

func on_end(_projectile: Projectile) -> void:
	pass
