class_name PullBehavior
extends ProjectileBehavior

## Drags the target toward the user instead of knocking them away

@export var strength := 500.0

func on_hit(projectile: Projectile, target: SkirmishEntity) -> bool:
	if is_instance_valid(projectile.source):
		target.absolute_velocity.x = signf(projectile.source.position.x - target.position.x) * strength
	return false
