class_name CombatStats
extends RefCounted

## How a league hero's stats feed a fight, for the stat tooltips. The
## fight itself uses EntityConfig's combat stats (see EntityConfig.from_hero):
##
##   Strength  hitstun and launch distance (HurtState, SkirmishEntity)
##   Skill     becomes Recovery: how long a broken guard lasts
##   Agility   attack speed (AbilityState)
##   Vitality  health, added to the team's shared health bar
##   Defense   chance to block each hit, and adds to the team's shared
##             block bar (BlockBar)
##
## Stats start around 2-9 at level 1 and rise 1-3 per level-up.
##
## hit_damage() (Strength/Skill damage scaling) is only used for supers.

# TUNE: +4% damage per point. 5 -> x1.2, 20 -> x1.8.
const STRENGTH_DAMAGE_PER_POINT := 0.04
const SKILL_DAMAGE_PER_POINT := 0.04
# TUNE: chance to block a hit is Defense / (Defense + scale), capped.
# 5 -> 29%, 10 -> 45%, 20 -> 62%, 28+ -> 70%.
const BLOCK_CHANCE_DEFENSE_SCALE := 12.0
const BLOCK_CHANCE_MAX := 0.7
# TUNE: 5 -> 150 health, 20 -> 300.
const BASE_HEALTH := 100
const HEALTH_PER_VITALITY := 10


## Damage `hit` does when thrown by `attacker`: strikes scale with
## Strength, projectiles and supers with Skill. Boosts (Power Up, Strike
## Boost) multiply on top.
static func hit_damage(hit: HitConfig, attacker: EntityConfig) -> int:
	var multiplier := 1.0
	if hit.kind == HitConfig.Kind.STRIKE:
		multiplier = strength_damage_multiplier(attacker.strength)
	else:
		multiplier = skill_damage_multiplier(attacker.skill)
	multiplier *= attacker.damage_multiplier()
	return maxi(roundi(hit.damage * multiplier), 1)


static func strength_damage_multiplier(strength: float) -> float:
	return 1.0 + strength * STRENGTH_DAMAGE_PER_POINT


static func skill_damage_multiplier(skill: float) -> float:
	return 1.0 + skill * SKILL_DAMAGE_PER_POINT


static func max_health(vitality: float) -> int:
	return BASE_HEALTH + roundi(vitality * HEALTH_PER_VITALITY)


## Chance (0-1) that a hero with `defense` blocks a hit they can block.
static func block_chance(defense: float) -> float:
	return minf(defense / (defense + BLOCK_CHANCE_DEFENSE_SCALE), BLOCK_CHANCE_MAX)


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(stat: Hero.Stat) -> String:
	match stat:
		Hero.Stat.STRENGTH:
			return "Hits stun opponents longer and knock them farther."
		Hero.Stat.SKILL:
			return "Recovery. A broken guard wears off sooner."
		Hero.Stat.AGILITY:
			return "Attack speed."
		Hero.Stat.VITALITY:
			return "Health. Every hero's health adds to the team's shared health bar."
		Hero.Stat.DEFENSE:
			return "Blocking. A chance to block each hit, and adds to the team's shared block bar, so it takes more hits before the guard breaks."
	return ""


## What a stat of `value` works out to, e.g. "1.5x hitstun, 1.2x knockback".
static func stat_effect(stat: Hero.Stat, value: int) -> String:
	match stat:
		Hero.Stat.STRENGTH:
			return "%.1fx hitstun, %.1fx knockback" % [HurtState.hitstun_for(1.0, value),
				(SkirmishEntity.STRENGTH_LAUNCH_SCALE + value) / SkirmishEntity.STRENGTH_LAUNCH_SCALE]
		Hero.Stat.SKILL:
			return "Broken guard lasts %.1fs" % guard_break_seconds(value)
		Hero.Stat.AGILITY:
			return "Attacks take %d%% of base time" % roundi(attack_time_scale(value) * 100.0)
		Hero.Stat.VITALITY:
			return "%d health" % max_health(value)
		Hero.Stat.DEFENSE:
			return "%d%% block chance, +%d team block" % [roundi(block_chance(value) * 100.0),
				roundi(SkirmishEntity.BLOCK_METER_BASE + SkirmishEntity.BLOCK_METER_PER_DEFENSE * value)]
	return ""


## How long a broken guard lasts with `recovery`.
static func guard_break_seconds(recovery: float) -> float:
	return SkirmishEntity.EXHAUSTED_SECONDS * SkirmishEntity.RECOVERY_SCALE / (SkirmishEntity.RECOVERY_SCALE + recovery)


## Multiplier on attack startup and recovery times with `agility` (as in
## AbilityState). Lower is faster.
static func attack_time_scale(agility: float) -> float:
	return (AbilityState.AGILITY_SCALE + AbilityState.AGILITY_BASELINE) / (AbilityState.AGILITY_SCALE + agility)
