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
# TUNE: 5 -> 150 health, 20 -> 300.
const BASE_HEALTH := 100
const HEALTH_PER_VITALITY := 10
# TUNE: staggering. A hit only makes a hero flinch (hitstun) once enough
# stagger has built up: each hit adds its damage, scaled up by the
# attacker's Hitstun (x(scale + Hitstun) / scale), and it drains at
# STAGGER_DECAY_PER_SECOND. Reaching STAGGER_THRESHOLD staggers and empties
# it. A hero already flinching, knocked down or exhausted is always hit
# into the combo, and launchers always launch.
const STAGGER_THRESHOLD := 20.0
const STAGGER_DECAY_PER_SECOND := 10.0
const STAGGER_HITSTUN_SCALE := 20.0


static func hit_damage(hit: HitConfig, attacker: EntityConfig) -> int:
	return maxi(roundi(hit.damage * attacker.damage_multiplier()), 1)


static func max_health(vitality: float) -> int:
	return BASE_HEALTH + roundi(vitality * HEALTH_PER_VITALITY)


## How much stagger a hit of `damage` adds, from an attacker with `hitstun`.
static func stagger_for(damage: float, hitstun: float) -> float:
	return damage * (STAGGER_HITSTUN_SCALE + hitstun) / STAGGER_HITSTUN_SCALE


## Stagger left after `seconds` of draining.
static func drain_stagger(stagger: float, seconds: float) -> float:
	return maxf(stagger - STAGGER_DECAY_PER_SECOND * seconds, 0.0)


## Chance (0-1) that a hero with `defense` blocks a hit they can block.
static func block_chance(defense: float) -> float:
	return minf(defense / (defense + BLOCK_CHANCE_DEFENSE_SCALE), BLOCK_CHANCE_MAX)


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(stat: Hero.Stat) -> String:
	match stat:
		Hero.Stat.LAUNCH:
			return "Hits knock opponents farther."
		Hero.Stat.HITSTUN:
			return "Hits stagger opponents sooner and stun them longer."
		Hero.Stat.DASH:
			return "Dashes cover more ground."
		Hero.Stat.DEFENSE:
			return "Blocking. A chance to block each hit, and adds to the team's shared block bar, so it takes more hits before the guard breaks."
		Hero.Stat.VITALITY:
			return "Health. Every hero's health adds to the team's shared health bar."
	return ""


## What a stat of `value` works out to, e.g. "1.5x hitstun, 1.2x knockback".
static func stat_effect(stat: Hero.Stat, value: int) -> String:
	match stat:
		Hero.Stat.LAUNCH:
			return "%.1fx knockback" % [(SkirmishEntity.LAUNCH_STAT_SCALE + value) / SkirmishEntity.LAUNCH_STAT_SCALE]
		Hero.Stat.HITSTUN:
			return "%.1fx hitstun" % [HurtState.hitstun_for(1.0, value)]
		Hero.Stat.DASH:
			return "Reach %d px" % [(MagnetState.BASE_SPEED + MagnetState.SPEED_PER_DASH * value) * MagnetState.SECONDS]
		Hero.Stat.DEFENSE:
			return "%d%% block chance, +%d team block" % [roundi(block_chance(value) * 100.0),
				roundi(SkirmishEntity.BLOCK_METER_BASE + SkirmishEntity.BLOCK_METER_PER_DEFENSE * value)]
		Hero.Stat.VITALITY:
			return "%d health" % max_health(value)
	return ""

