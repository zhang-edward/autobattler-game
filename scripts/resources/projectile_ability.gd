class_name ProjectileAbility
extends Ability

@export var hit: HitConfig = HitConfig.create(100, Vector2(200.0, 0.0), false, Hitstop.DEFAULT_DURATION, HitConfig.Kind.PROJECTILE)
@export var active_duration := 0.2
@export var velocity := Vector2.ZERO
@export_range(0.0, 0.5) var friction := 0.0
@export var speed := 500.0
@export var lifespan := 1.2
@export var hitbox_size := Vector2(30, 30)
@export var projectile_scene: PackedScene

func get_hit() -> HitConfig:
	return hit

func _init() -> void:
	ability_name = "Energy Blast"
