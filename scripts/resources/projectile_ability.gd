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

## Seconds from release until it can hit a target `distance` away, flying
## `speed_scale` times as fast as usual (Mastery.projectile_speed).
func flight_time(distance: float, speed_scale := 1.0) -> float:
	var motion := projectile.motion if projectile != null else null
	var delay := projectile.delay if projectile != null else 0.0
	if motion is StationaryMotion or spawn_point == SpawnPoint.TARGET:
		return delay
	var speed: float = motion.get("speed") if motion != null else StraightMotion.new().speed
	return delay + distance / (speed * speed_scale)

func _init() -> void:
	ability_name = "Energy Blast"
