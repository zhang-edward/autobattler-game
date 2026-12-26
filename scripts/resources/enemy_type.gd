class_name EnemyType
extends Resource

enum Tier {REGULAR, ELITE, BOSS}

# TUNE: for every enemy. More health means more loops in a fight.
const HEALTH_SCALE := 1.5
const DAMAGE_SCALE := 0.67

## A kind of enemy (see ENEMY_DESIGN.md).

@export var enemy_name := ""
@export var tier := Tier.REGULAR
## What's special about it, shown before a fight. Empty if nothing is.
@export var trait_text := ""
@export var health := 60
## Elites and bosses block until their guard breaks (see SkirmishEntity). 0: never blocks.
@export var max_fatigue := 0
@export var abilities: Array[Ability] = []
@export var tint := Color.WHITE
@export var size := 1.0
## See EntityConfig
@export var flinch_damage := 0
@export var is_stagger_immune := false
@export var thorns_damage := 0
## See AIBrain
@export var max_attackers := 2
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

func get_max_health() -> int:
	return roundi(health * HEALTH_SCALE)

func create_config() -> EntityConfig:
	var config := EntityConfig.new()
	config.entity_type = EntityConfig.EntityType.VILLAIN
	config.entity_name = enemy_name
	config.abilities = abilities
	config.max_health_override = get_max_health()
	config.curr_health = get_max_health()
	config.damage_scale = DAMAGE_SCALE
	config.tint = tint
	config.size = size
	config.flinch_damage = flinch_damage
	config.is_stagger_immune = is_stagger_immune
	config.thorns_damage = thorns_damage
	return config
