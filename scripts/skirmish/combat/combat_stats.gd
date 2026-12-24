class_name CombatStats
extends RefCounted

## Fight numbers shared by the skirmish and the paper fight. A hero's
## health and poise come from their archetype and level (LevelRules); how hard their moves hit
## comes from the moves and their mastery ranks (Mastery).

# TUNE: the health each archetype adds to their team, and the size of their
# poise bar as the lead. Close-range archetypes walk into hits, so they get
# more of both; Zoners keep their distance and break fastest when caught.
# The averages at level 1 are 110 health and 45 poise; each level adds
# LevelRules.HEALTH_PER_LEVEL and POISE_PER_LEVEL.
const ARCHETYPE_HEALTH := {
	Ability.Archetype.GRAPPLER: 120,
	Ability.Archetype.WALL_SLAMMER: 115,
	Ability.Archetype.COMBO: 110,
	Ability.Archetype.AERIAL: 105,
	Ability.Archetype.ZONER: 100,
}
const ARCHETYPE_POISE := {
	Ability.Archetype.GRAPPLER: 55.0,
	Ability.Archetype.WALL_SLAMMER: 50.0,
	Ability.Archetype.COMBO: 40.0,
	Ability.Archetype.AERIAL: 45.0,
	Ability.Archetype.ZONER: 35.0,
}
# TUNE: how fast a lead lunges into a move (MagnetState).
const LUNGE_SPEED := 800.0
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


static func max_health(archetype: Ability.Archetype, level := 1) -> int:
	return ARCHETYPE_HEALTH[archetype] + LevelRules.HEALTH_PER_LEVEL * (level - 1)


static func max_poise(archetype: Ability.Archetype, level := 1) -> float:
	return ARCHETYPE_POISE[archetype] + LevelRules.POISE_PER_LEVEL * (level - 1)


## How much stagger a hit of `damage` adds.
static func stagger_for(damage: float) -> float:
	return damage


## Stagger left after `seconds` of draining.
static func drain_stagger(stagger: float, seconds: float) -> float:
	return maxf(stagger - STAGGER_DECAY_PER_SECOND * seconds, 0.0)
