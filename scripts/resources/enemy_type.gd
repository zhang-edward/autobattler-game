class_name EnemyType
extends Resource

enum Tier {REGULAR, ELITE, BOSS}

# TUNE: for every enemy
const HEALTH_SCALE := 1.125
# TUNE: how much more health regular enemies have for every column of the map
const HEALTH_PER_FLOOR := 0.15
const DAMAGE_SCALE := 0.67
# TUNE: lower makes every enemy attack more often
const COOLDOWN_SCALE := 0.5

@export var enemy_name := ""
@export var tier := Tier.REGULAR
@export var trait_text := ""
@export var health := 60
## Elites and bosses block until they're exhausted. 0: never blocks.
@export var max_fatigue := 0
@export var chains: Array[Chain] = []
@export var tint := Color.WHITE
@export var size := 1.0
## See EntityConfig
@export var flinch_damage := 0
@export var thorns_damage := 0
## How many hits its shell takes. Until it breaks, hits do nothing else. 0: no shell.
@export var shell_hits := 0
## Cuts the player's chain off when they start another move after this many. 0: never.
@export var interrupts_after := 0
## How much of the player's damage goes away every EnemyTraits.DECAY_SECONDS, 0 to 1
@export var decay := 0.0
## What it does when the player gets exhausted, or null
@export var punish_chain: Chain
## Their traits and boss attacks. The first one starts at full health. An elite has
## one, for its fighting style. A boss's change as its health drops.
@export var phases: Array[EnemyPhase] = []
## Bosses: how many hits in a row until they shrug the rest off
@export var hits_to_break_out := 5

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
	config.max_health = get_max_health(floor_index)
	config.curr_health = config.max_health
	config.damage_scale = DAMAGE_SCALE
	config.cooldown_scale = COOLDOWN_SCALE
	config.tint = tint
	config.size = size
	config.flinch_damage = flinch_damage
	config.thorns_damage = thorns_damage
	return config
