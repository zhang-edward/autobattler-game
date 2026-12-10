class_name ReturnMotion
extends ProjectileMotion

## Flies out a set distance, then back to the user. Ends when it reaches them.

const CATCH_DISTANCE := 30.0

@export var speed := 700.0
@export var distance := 350.0

var _travelled := 0.0
var _returning := false

func step(projectile: Projectile, delta: float) -> void:
	if not _returning:
		projectile.position.x += projectile.direction * speed * delta
		_travelled += speed * delta
		if _travelled >= distance:
			projectile.turn_around()
		return
	if not is_instance_valid(projectile.source):
		projectile.end()
		return
	var to_user := projectile.source.position - projectile.position
	if to_user.length() <= maxf(CATCH_DISTANCE, speed * delta):
		projectile.end()
		return
	projectile.position += to_user.normalized() * speed * delta
	projectile.direction = signf(to_user.x) if to_user.x != 0.0 else projectile.direction

func turn_around(_projectile: Projectile) -> void:
	_returning = true

func turns_at_walls() -> bool:
	return true
