class_name EnemyType
extends Resource

enum Tier {REGULAR, ELITE, BOSS}

## A kind of enemy (see ENEMY_DESIGN.md).

@export var enemy_name := ""
@export var tier := Tier.REGULAR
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
## Elites and bosses: their traits, which can change as their health drops.
## The first one starts at full health.
@export var phases: Array[EnemyPhase] = []
## Elites and bosses: how many hits in a row until they shrug the rest off
@export var hits_to_break_out := 5

## Everything special about it, one line for each phase
func get_trait_text() -> String:
	if phases.is_empty():
		return trait_text
	var lines: Array[String] = []
	for phase in phases:
		if phase.below_health >= 1.0:
			lines.append(phase.trait_text)
		elif is_equal_approx(phase.below_health, 0.5):
			lines.append("At half health: " + phase.trait_text)
		else:
			lines.append("At %d%% health: %s" % [roundi(phase.below_health * 100.0), phase.trait_text])
	return "\n".join(lines)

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
