class_name RapidJabAbility
extends Ability

@export var jab_interval := 0.12
@export var jab_count := 8
@export var hitbox: HitboxConfig

func get_hit() -> HitConfig:
	return hitbox.hit

func get_hit_count() -> int:
	return jab_count

func _init() -> void:
	ability_name = "Rapid Jab"
