class_name EnemyType
extends Resource

## A kind of enemy (see ENEMY_DESIGN.md).

@export var enemy_name := ""
## What's special about it, shown before a fight. Empty if nothing is.
@export var trait_text := ""
@export var health := 60
@export var abilities: Array[Ability] = []
@export var tint := Color.WHITE
@export var size := 1.0
## See EntityConfig
@export var flinch_damage := 0
@export var thorns_damage := 0
## See AIBrain
@export var max_attackers := 1

func create_config() -> EntityConfig:
	var config := EntityConfig.new()
	config.entity_type = EntityConfig.EntityType.VILLAIN
	config.entity_name = enemy_name
	config.abilities = abilities
	config.max_health_override = health
	config.curr_health = health
	config.tint = tint
	config.size = size
	config.flinch_damage = flinch_damage
	config.thorns_damage = thorns_damage
	return config
