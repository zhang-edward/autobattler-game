class_name RapidJabAbility
extends Ability

@export var jab_interval := 0.12
@export var hitbox: HitboxConfig

func get_hit() -> HitConfig:
	return hitbox.hit

func get_hit_count() -> int:
	return RapidJabState.total_jabs()

func _init() -> void:
	ability_name = "Rapid Jab"
