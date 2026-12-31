class_name EnemyType
extends Resource

enum Tier {REGULAR, ELITE, BOSS}

# TUNE: for every enemy
const HEALTH_SCALE := 1.125
const DAMAGE_SCALE := 0.67
# TUNE: regular enemies get stronger from the first column of the map to the last one before
# the campfire. These are shares of the numbers in their file.
const FIRST_HEALTH := 0.45
const LAST_HEALTH := 1.5
const FIRST_DAMAGE := 0.5
const LAST_DAMAGE := 1.0
const LAST_FLOOR := Map.CAMPFIRE_FLOOR - 1
# TUNE: their rule starts weak too, and is at full strength from this column on, counted from 0
const FIRST_RULE := 0.4
const FULL_RULE_FLOOR := 4
# TUNE: how many more moves in a row they allow in the first column
const FIRST_EXTRA_MOVES := 2
# TUNE: how much more health elites have for every column after the first they can be on
const ELITE_HEALTH_PER_FLOOR := 0.1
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

## Set by at_floor
var health_scale := 1.0
var damage_scale := 1.0

## A copy that's as strong as it should be in that column. Bosses are always the same.
func at_floor(floor_index: int) -> EnemyType:
	var copy := duplicate_deep() as EnemyType
	match tier:
		Tier.REGULAR:
			var depth := clampf(float(floor_index) / LAST_FLOOR, 0.0, 1.0)
			copy.health_scale = lerpf(FIRST_HEALTH, LAST_HEALTH, depth)
			copy.damage_scale = lerpf(FIRST_DAMAGE, LAST_DAMAGE, depth)
			copy._weaken_rule(clampf(float(floor_index) / FULL_RULE_FLOOR, 0.0, 1.0))
		Tier.ELITE:
			copy.health_scale = 1.0 + ELITE_HEALTH_PER_FLOOR * maxi(floor_index - (Map.FIRST_ELITE_FLOOR - 1), 0)
	return copy

# `progress` is 0 in the first column, and 1 when the rule is at full strength
func _weaken_rule(progress: float) -> void:
	var strength := lerpf(FIRST_RULE, 1.0, progress)
	thorns_damage = ceili(thorns_damage * strength - 0.5)
	shell_hits = roundi(shell_hits * strength)
	decay = snappedf(decay * strength, 0.01)
	if interrupts_after > 0:
		interrupts_after += roundi(FIRST_EXTRA_MOVES * (1.0 - progress))
	for phase in phases:
		phase.regen_per_second = roundi(phase.regen_per_second * strength)

func get_trait_text() -> String:
	if phases.is_empty():
		return trait_text.format({
			"thorns": thorns_damage,
			"shell": shell_hits,
			"decay": roundi(decay * 100.0),
			"interrupted_move": interrupts_after + 1,
		})
	var lines: Array[String] = []
	for phase in phases:
		if phase.below_health >= 1.0:
			lines.append(phase.trait_text.format({"regen": phase.regen_per_second}))
		elif is_equal_approx(phase.below_health, 0.5):
			lines.append("At half health: " + phase.trait_text)
		else:
			lines.append("At %d%% health: %s" % [roundi(phase.below_health * 100.0), phase.trait_text])
	return "\n".join(lines)

func get_max_health() -> int:
	return roundi(health * HEALTH_SCALE * health_scale)

## How much of their moves' damage they do
func get_damage_scale() -> float:
	return DAMAGE_SCALE * damage_scale

func create_config() -> EntityConfig:
	var config := EntityConfig.new()
	config.entity_type = EntityConfig.EntityType.VILLAIN
	config.entity_name = enemy_name
	for chain in chains:
		config.abilities.append_array(chain.abilities)
	config.max_health = get_max_health()
	config.curr_health = config.max_health
	config.damage_scale = get_damage_scale()
	config.cooldown_scale = COOLDOWN_SCALE
	config.tint = tint
	config.size = size
	config.flinch_damage = flinch_damage
	config.thorns_damage = thorns_damage
	return config
