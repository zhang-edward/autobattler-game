class_name HeroStats
extends RefCounted

## A hero's five stats (Hero.stats). Vitality is their health and Defense
## the size of their poise bar. Damage, P. Damage and Speed are points: each
## makes their hits do more to health, their blocked hits do more to poise,
## or them move and attack faster. They start from the archetype (roll) and
## only go up through training (Training).

enum Stat { VITALITY, DEFENSE, DAMAGE, P_DAMAGE, SPEED }

const NAMES := {
	Stat.VITALITY: "Vitality",
	Stat.DEFENSE: "Defense",
	Stat.DAMAGE: "Damage",
	Stat.P_DAMAGE: "P. Damage",
	Stat.SPEED: "Speed",
}
const DESCRIPTIONS := {
	Stat.VITALITY: "Health added to the team bar",
	Stat.DEFENSE: "Size of the poise bar",
	Stat.DAMAGE: "Damage to health",
	Stat.P_DAMAGE: "Damage to poise when blocked",
	Stat.SPEED: "Movement and attack speed",
}
## Shown after the number, for stats that are an amount of something.
const UNITS := { Stat.VITALITY: "health", Stat.DEFENSE: "poise" }

# TUNE: what one point adds.
const DAMAGE_PER_POINT := 0.01
const P_DAMAGE_PER_POINT := 0.02
const SPEED_PER_POINT := 0.01

# TUNE: a new hero's Vitality and Defense are their archetype's
# (CombatStats), give or take these; the other three roll in POINTS_RANGE.
const VITALITY_SPREAD := 8
const DEFENSE_SPREAD := 4
const POINTS_RANGE := Vector2i(5, 15)


## A new hero's stats.
static func roll(archetype: Ability.Archetype, rng: RandomNumberGenerator) -> Dictionary:
	return {
		Stat.VITALITY: base(archetype, Stat.VITALITY) + rng.randi_range(-VITALITY_SPREAD, VITALITY_SPREAD),
		Stat.DEFENSE: base(archetype, Stat.DEFENSE) + rng.randi_range(-DEFENSE_SPREAD, DEFENSE_SPREAD),
		Stat.DAMAGE: rng.randi_range(POINTS_RANGE.x, POINTS_RANGE.y),
		Stat.P_DAMAGE: rng.randi_range(POINTS_RANGE.x, POINTS_RANGE.y),
		Stat.SPEED: rng.randi_range(POINTS_RANGE.x, POINTS_RANGE.y),
	}


## The stat an untrained fighter of `archetype` has.
static func base(archetype: Ability.Archetype, stat: Stat) -> int:
	match stat:
		Stat.VITALITY:
			return CombatStats.ARCHETYPE_HEALTH[archetype]
		Stat.DEFENSE:
			return roundi(CombatStats.ARCHETYPE_POISE[archetype])
	return 0


## What the points do in a fight, e.g. "+24% damage to health"; "" for
## Vitality and Defense, whose number says it.
static func effect_text(stat: Stat, value: int) -> String:
	match stat:
		Stat.DAMAGE:
			return "+%d%% damage to health" % roundi(value * DAMAGE_PER_POINT * 100.0)
		Stat.P_DAMAGE:
			return "+%d%% damage to poise" % roundi(value * P_DAMAGE_PER_POINT * 100.0)
		Stat.SPEED:
			return "+%d%% move and attack speed" % roundi(value * SPEED_PER_POINT * 100.0)
	return ""
