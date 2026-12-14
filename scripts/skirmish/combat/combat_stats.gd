class_name CombatStats
extends RefCounted

## Fight numbers shared by the skirmish and the paper fight. Hero stats have
## no effect in fights (see Hero.Stat).

# TUNE: chance to block a hit a hero can block.
const BLOCK_CHANCE := 0.5
# TUNE: health per hero.
const HERO_HEALTH := 165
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


# ----- descriptions (stat tooltips) -----

## What a stat does in a fight, in a sentence.
static func stat_description(_stat: Hero.Stat) -> String:
	return "No effect in fights for now."


## What a stat of `value` works out to in a fight. Empty: nothing yet.
static func stat_effect(_stat: Hero.Stat, _value: int) -> String:
	return ""
