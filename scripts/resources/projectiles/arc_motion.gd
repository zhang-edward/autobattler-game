class_name ArcMotion
extends ProjectileMotion

## A lob. Ends when it comes back down to the floor.

@export var speed := 350.0
@export var rise_speed := 450.0
@export var gravity := 1200.0

var _z_velocity := 0.0

func start(_projectile: Projectile) -> void:
	_z_velocity = -rise_speed

func step(projectile: Projectile, delta: float) -> void:
	projectile.position.x += projectile.direction * speed * delta
	projectile.z += _z_velocity * delta
	_z_velocity += gravity * delta
	if _z_velocity > 0.0 and projectile.config.height + projectile.z >= 0.0:
		projectile.end()
