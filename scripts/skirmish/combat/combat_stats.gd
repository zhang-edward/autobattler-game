class_name CombatStats
extends RefCounted

## How a league hero's stats feed a fight, for the stat tooltips. The
## fight itself uses EntityConfig's combat stats (see EntityConfig.from_hero).
##
## Stats are resistances, one per Ability.AttackType. They start around
## 2-9 at level 1 and every one rises 1-4 per level-up.

# TUNE: chance to block a hit a hero can block.
const BLOCK_CHANCE := 0.5
# TUNE: health per hero.
const HERO_HEALTH := 165
# TUNE: resistance multiplies damage taken from its attack type by
# (scale + baseline) / (scale + resistance): an average hero (baseline)
# takes the moves' listed damage; 3 -> 1.39x, 12 -> 1x, 30 -> 0.64x, 60 -> 0.4x.
const RESIST_SCALE := 20.0
const RESIST_BASELINE := 12.0
# TUNE: staggering. A hit only makes a hero flinch (hitstun) once enough
# stagger has built up: each hit adds its damage, and it drains at
# STAGGER_DECAY_PER_SECOND. Reaching STAGGER_THRESHOLD staggers and empties
# it. A hero already flinching, knocked down or exhausted is always hit
# into the combo, and a hit that rolls a knockdown always knocks down.
const STAGGER_THRESHOLD := 15.0
const STAGGER_DECAY_PER_SECOND := 10.0


static func hit_damage(hit: HitConfig, attacker: EntityConfig) -> int:
	return maxi(roundi(hit.damage * attacker.damage_multiplier()), 1)


## How much stagger a hit of `damage` adds.
static func stagger_for(damage: float) -> float:
	return damage


## Stagger left after `seconds` of draining.
static func drain_stagger(stagger: float, seconds: float) -> float:
	return maxf(stagger - STAGGER_DECAY_PER_SECOND * seconds, 0.0)


## The damage-taken multiplier from a `resistance` to the hit's attack type.
static func resistance_multiplier(resistance: float) -> float:
	return (RESIST_SCALE + RESIST_BASELINE) / (RESIST_SCALE + resistance)


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(stat: Hero.Stat) -> String:
	return "Takes less damage from %s moves." % Ability.AttackType.keys()[stat].capitalize().to_lower()


## What a stat of `value` works out to, e.g. "0.80x damage taken".
static func stat_effect(_stat: Hero.Stat, value: int) -> String:
	return "%.2fx damage taken" % resistance_multiplier(value)
