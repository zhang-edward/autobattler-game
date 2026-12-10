class_name ProjectileConfig
extends Resource

## One projectile: how it moves, what it does on contact, and its hit.

@export var motion: ProjectileMotion
## Run in order on hits, side walls and when the projectile ends
@export var behaviors: Array[ProjectileBehavior] = []
@export var hit: HitConfig = HitConfig.create(100, Vector2(200.0, 0.0), false, Hitstop.DEFAULT_DURATION, HitConfig.Kind.PROJECTILE)
@export var size := Vector2(30, 30)
## Screen offset of the hitbox above the ground; negative is up
@export var height := -109.0
@export var lifespan := 1.2
## Seconds after it appears before it can hit
@export var delay := 0.0
@export var color := Color(0.4, 0.9, 1.0)
