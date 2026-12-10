class_name Ricochet
extends Passive

const BOUNCES := 1

func _init() -> void:
	passive_name = "Ricochet"

func modify_projectile(_entity: SkirmishEntity, config: ProjectileConfig) -> void:
	var bounce := WallBounceBehavior.new()
	bounce.count = BOUNCES
	config.behaviors.append(bounce)

func get_description() -> String:
	return "%s: Your projectiles bounce off side walls %d more time." % [passive_name, BOUNCES]
