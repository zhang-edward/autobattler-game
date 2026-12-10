class_name WallBounceBehavior
extends ProjectileBehavior

@export var count := 1

func on_wall(projectile: Projectile) -> bool:
	if count <= 0:
		return false
	count -= 1
	projectile.turn_around()
	return true
