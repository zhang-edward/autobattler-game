class_name ProjectileMotion
extends Resource

## How a projectile moves. Each projectile gets its own copy.

func start(_projectile: Projectile) -> void:
	pass

func step(_projectile: Projectile, _delta: float) -> void:
	pass

func turn_around(projectile: Projectile) -> void:
	projectile.direction = -projectile.direction

## Whether reaching a side wall turns it around without a Wall Bounce
func turns_at_walls() -> bool:
	return false
