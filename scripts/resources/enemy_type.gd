class_name EnemyType
extends Resource

enum Tier {REGULAR, ELITE, BOSS}

# TUNE: for every enemy. More health means more loops in a fight.
const HEALTH_SCALE := 1.125
# TUNE: how much more health regular enemies have for every column of the map
const HEALTH_PER_FLOOR := 0.15
const DAMAGE_SCALE := 0.67

## A kind of enemy (see ENEMY_DESIGN.md).

@export var enemy_name := ""
@export var tier := Tier.REGULAR
## What's special about it, shown before a fight. Empty if nothing is.
@export var trait_text := ""
@export var health := 60
## Elites and bosses block until their guard breaks (see SkirmishEntity). 0: never blocks.
@export var max_fatigue := 0
## The first ready one goes first, the same as the player's
@export var chains: Array[Chain] = []
@export var tint := Color.WHITE
@export var size := 1.0
## See EntityConfig
@export var flinch_damage := 0
@export var is_stagger_immune := false
@export var thorns_damage := 0
## Their traits and boss attacks. The first one starts at full health. An elite has
## one, for its fighting style. A boss's change as its health drops.
@export var phases: Array[EnemyPhase] = []
## Bosses: how many hits in a row until they shrug the rest off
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

func get_max_health(floor_index: int) -> int:
	var growth := 1.0 + HEALTH_PER_FLOOR * floor_index if tier == Tier.REGULAR else 1.0
	return roundi(health * HEALTH_SCALE * growth)

func create_config(floor_index: int) -> EntityConfig:
	var config := EntityConfig.new()
	config.entity_type = EntityConfig.EntityType.VILLAIN
	config.entity_name = enemy_name
	for chain in chains:
		config.abilities.append_array(chain.abilities)
	config.max_health_override = get_max_health(floor_index)
	config.curr_health = config.max_health_override
	config.damage_scale = DAMAGE_SCALE
	config.tint = tint
	config.size = size
	config.flinch_damage = flinch_damage
	config.is_stagger_immune = is_stagger_immune
	config.thorns_damage = thorns_damage
	return config
