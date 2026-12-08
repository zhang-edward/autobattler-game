class_name CombatStats
extends RefCounted

## How a league hero's stats feed a fight, for the stat tooltips. The
## fight itself uses EntityConfig's combat stats (see EntityConfig.from_hero).
##
## Stats start around 2-9 at level 1 and rise 1-3 per level-up.

# TUNE: chance to block a hit is Defense / (Defense + scale), capped.
# 5 -> 29%, 10 -> 45%, 20 -> 62%, 28+ -> 70%.
const BLOCK_CHANCE_DEFENSE_SCALE := 12.0
const BLOCK_CHANCE_MAX := 0.7
# TUNE: Strength multiplies all damage a hero deals (supers too) by
# (scale + Strength) / (scale + baseline): an average hero (baseline)
# deals the moves' listed damage; 4 -> 0.85x, 12 -> 1x, 24 -> 1.23x.
const STRENGTH_DAMAGE_SCALE := 40.0
const STRENGTH_BASELINE := 12.0
# TUNE: Skill multiplies the super meter a hero builds from landing hits and
# blocking them by (scale + Skill) / (scale + baseline): an average hero
# (baseline) builds the normal amount; 4 -> 0.75x, 12 -> 1x, 24 -> 1.38x.
const SKILL_METER_SCALE := 20.0
const SKILL_METER_BASELINE := 12.0
# TUNE: health per hero: 5 Vitality -> 113, 20 -> 225.
const BASE_HEALTH := 75
const HEALTH_PER_VITALITY := 7.5
# TUNE: staggering. A hit only makes a hero flinch (hitstun) once enough
# stagger has built up: each hit adds its damage, and it drains at
# STAGGER_DECAY_PER_SECOND. Reaching STAGGER_THRESHOLD staggers and empties
# it. A hero already flinching, knocked down or exhausted is always hit
# into the combo, and a hit that rolls a knockdown always knocks down.
const STAGGER_THRESHOLD := 15.0
const STAGGER_DECAY_PER_SECOND := 10.0


static func hit_damage(hit: HitConfig, attacker: EntityConfig) -> int:
	return maxi(roundi(hit.damage * attacker.damage_multiplier()), 1)


static func max_health(vitality: float) -> int:
	return BASE_HEALTH + roundi(vitality * HEALTH_PER_VITALITY)


## How much stagger a hit of `damage` adds.
static func stagger_for(damage: float) -> float:
	return damage


## Stagger left after `seconds` of draining.
static func drain_stagger(stagger: float, seconds: float) -> float:
	return maxf(stagger - STAGGER_DECAY_PER_SECOND * seconds, 0.0)


## The damage multiplier from `strength`.
static func strength_multiplier(strength: float) -> float:
	return (STRENGTH_DAMAGE_SCALE + strength) / (STRENGTH_DAMAGE_SCALE + STRENGTH_BASELINE)


## The multiplier on meter built from hits landed and blocks, from `skill`.
static func skill_meter_multiplier(skill: float) -> float:
	return (SKILL_METER_SCALE + skill) / (SKILL_METER_SCALE + SKILL_METER_BASELINE)


## Chance (0-1) that a hero with `defense` blocks a hit they can block.
static func block_chance(defense: float) -> float:
	return minf(defense / (defense + BLOCK_CHANCE_DEFENSE_SCALE), BLOCK_CHANCE_MAX)


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(stat: Hero.Stat) -> String:
	match stat:
		Hero.Stat.STRENGTH:
			return "Damage. Every hit deals more, supers included."
		Hero.Stat.SKILL:
			return "Super charge. The hero's hits and blocks fill the team's super meter faster."
		Hero.Stat.DEFENSE:
			return "Blocking. A chance to block each hit, and adds to the team's shared block bar, so it takes more hits before the guard breaks."
		Hero.Stat.VITALITY:
			return "Health. Every hero's health adds to the team's shared health bar."
		Hero.Stat.GROWTH:
			return "EXP. Earns more EXP from every match, so levels come faster. Doesn't count in a fight."
	return ""


## What a stat of `value` works out to, e.g. "1.25x damage".
static func stat_effect(stat: Hero.Stat, value: int) -> String:
	match stat:
		Hero.Stat.STRENGTH:
			return "%.2fx damage" % strength_multiplier(value)
		Hero.Stat.SKILL:
			return "%.2fx super meter from hits and blocks" % skill_meter_multiplier(value)
		Hero.Stat.DEFENSE:
			return "%d%% block chance, +%d team block" % [roundi(block_chance(value) * 100.0),
				roundi(SkirmishEntity.BLOCK_METER_BASE + SkirmishEntity.BLOCK_METER_PER_DEFENSE * value)]
		Hero.Stat.VITALITY:
			return "%d health" % max_health(value)
		Hero.Stat.GROWTH:
			return "%.2fx EXP" % ExpRules.growth_multiplier(value)
	return ""

