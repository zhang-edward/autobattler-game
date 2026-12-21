class_name CombatStats
extends RefCounted

## Fight numbers shared by the skirmish and the paper fight, and how hero
## stats feed them. At AVERAGE_STAT a hero's moves do what they list.

const AVERAGE_STAT := 20
# TUNE: the health a hero adds to their team: 5 -> 80, 20 -> 110, 60 -> 190.
const BASE_HEALTH := 70.0
const HEALTH_PER_VITALITY := 2.0
# TUNE: the size of a lead's poise bar: 5 -> 34, 20 -> 45, 60 -> 75.
const BASE_POISE := 30.0
const POISE_PER_DEFENSE := 0.75
# TUNE: Strength scales health damage and Pressure poise damage by
# (scale + stat) / (scale + AVERAGE_STAT): 5 -> 0.75x, 20 -> 1x, 60 -> 1.67x.
const DAMAGE_STAT_SCALE := 40.0
# TUNE: lunge speed (MagnetState): 5 -> 575, 20 -> 800, 60 -> 1400.
const BASE_LUNGE_SPEED := 500.0
const LUNGE_SPEED_PER_STAT := 15.0
# TUNE: staggering. A hit only makes a hero flinch (hitstun) once enough
# stagger has built up: each hit adds its damage, and it drains at
# STAGGER_DECAY_PER_SECOND. Reaching STAGGER_THRESHOLD staggers and empties
# it. A hero already flinching, knocked down or exhausted is always hit
# into the combo, and a hit that rolls a knockdown always knocks down.
const STAGGER_THRESHOLD := 15.0
const STAGGER_DECAY_PER_SECOND := 10.0


## `power` is the mastery rank's damage multiplier (Mastery).
static func hit_damage(hit: HitConfig, attacker: EntityConfig, power := 1.0) -> int:
	return maxi(roundi(hit.damage * power * attacker.damage_multiplier()), 1)


static func max_health(vitality: int) -> int:
	return roundi(BASE_HEALTH + HEALTH_PER_VITALITY * vitality)


static func max_poise(defense: int) -> float:
	return BASE_POISE + POISE_PER_DEFENSE * defense


## The damage multiplier from Strength, or the poise one from Pressure.
static func damage_scale(stat_value: int) -> float:
	return (DAMAGE_STAT_SCALE + stat_value) / (DAMAGE_STAT_SCALE + AVERAGE_STAT)


static func lunge_speed(speed: int) -> float:
	return BASE_LUNGE_SPEED + LUNGE_SPEED_PER_STAT * speed


## How much stagger a hit of `damage` adds.
static func stagger_for(damage: float) -> float:
	return damage


## Stagger left after `seconds` of draining.
static func drain_stagger(stagger: float, seconds: float) -> float:
	return maxf(stagger - STAGGER_DECAY_PER_SECOND * seconds, 0.0)


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(stat: Hero.Stat) -> String:
	match stat:
		Hero.Stat.VITALITY:
			return "Health added to the team's health bar, from the bench too."
		Hero.Stat.DEFENSE:
			return "The size of their poise bar. Only counts as the lead."
		Hero.Stat.STRENGTH:
			return "Damage to health."
		Hero.Stat.PRESSURE:
			return "Damage to poise when a hit is blocked."
		Hero.Stat.SPEED:
			return "How far they can lunge into a move. Only counts as the lead."
	return ""


## What a stat of `value` works out to in a fight, e.g. "1.25x damage".
static func stat_effect(stat: Hero.Stat, value: int) -> String:
	match stat:
		Hero.Stat.VITALITY:
			return "%d health" % max_health(value)
		Hero.Stat.DEFENSE:
			return "%d poise bar" % roundi(max_poise(value))
		Hero.Stat.STRENGTH:
			return "%.2fx damage" % damage_scale(value)
		Hero.Stat.PRESSURE:
			return "%.2fx poise damage" % damage_scale(value)
		Hero.Stat.SPEED:
			return "%.2fx lunge distance" % (lunge_speed(value) / lunge_speed(AVERAGE_STAT))
	return ""
