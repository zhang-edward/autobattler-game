class_name ProjectileAbility
extends Ability

enum SpawnPoint {USER, TARGET}

@export var projectile: ProjectileConfig
## Projectiles fired per use
@export var count := 1
## Seconds between shots. 0 fires them all at once.
@export var burst_interval := 0.0
## USER fires from in front of the user. TARGET makes it appear where the target stands.
@export var spawn_point: SpawnPoint = SpawnPoint.USER
@export var active_duration := 0.2
@export var velocity := Vector2.ZERO
@export_range(0.0, 0.5) var friction := 0.0

func get_hit() -> HitConfig:
	return projectile.hit if projectile != null else null

func get_hit_count() -> int:
	return count

func _init() -> void:
	ability_name = "Energy Blast"
