class_name StraightMotion
extends ProjectileMotion

@export var speed := 500.0
@export var acceleration := 0.0

var _speed := 0.0

func start(_projectile: Projectile) -> void:
	_speed = speed

func step(projectile: Projectile, delta: float) -> void:
	_speed += acceleration * delta
	projectile.position.x += projectile.direction * _speed * delta
