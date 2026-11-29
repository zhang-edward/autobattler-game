class_name MoveRules
extends RefCounted

## How heroes get their attacks: the starting three, and new ones learned
## every few levels. Moves come from every move in res://abilities/
## (LeagueGenerator.all_abilities), weighted by the hero's power type, so
## Elemental heroes lean toward projectiles and Physical heroes toward
## strikes, but off-type moves can still turn up.
##
## A hero holds at most MAX_ATTACKS attacks. Learning a move when full means
## forgetting one (or skipping the pick). The super and the tag assist
## aren't attacks and never change.

## A hero earns a move pick at every level divisible by this (3, 6, 9...).
const LEARN_EVERY_LEVELS := 3
const MAX_ATTACKS := 5
## Moves offered per pick.
const OPTION_COUNT := 3

enum Style { STRIKE, PROJECTILE }

# TUNE: how likely each power type is to be offered each style of move,
# relative to the others.
const STYLE_WEIGHTS := {
	Hero.PowerType.ELEMENTAL: {Style.STRIKE: 1.0, Style.PROJECTILE: 4.0},
	Hero.PowerType.PHYSICAL: {Style.STRIKE: 3.0, Style.PROJECTILE: 0.5},
	Hero.PowerType.PSYCHIC: {Style.STRIKE: 1.0, Style.PROJECTILE: 2.0},
	Hero.PowerType.TRANSFORMATION: {Style.STRIKE: 2.0, Style.PROJECTILE: 1.0},
}
# Starting attacks: one of each tier.
const STARTING_TIERS: Array[Ability.Tier] = [Ability.Tier.LIGHT, Ability.Tier.MEDIUM, Ability.Tier.HEAVY]


static func style_of(ability: Ability) -> Style:
	return Style.PROJECTILE if ability is ProjectileAbility else Style.STRIKE


## How likely `power_type` is to be offered `ability`, relative to others.
static func weight_for(power_type: Hero.PowerType, ability: Ability) -> float:
	return STYLE_WEIGHTS[power_type][style_of(ability)]


## Whether reaching `level` earns a move pick.
static func learns_move_at(level: int) -> bool:
	return level > 1 and level % LEARN_EVERY_LEVELS == 0


# ----- starting moves -----

## One attack of each tier, weighted by power type. Always includes at least
## one strike: a hero can only have one projectile out, so a hero with only
## projectiles would stand still while it flies.
static func starting_moves(power_type: Hero.PowerType, rng: RandomNumberGenerator) -> Array[Ability]:
	var moves: Array[Ability] = []
	for tier in STARTING_TIERS:
		var pool := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return a.tier == tier)
		var pick := _pick_weighted(pool, power_type, rng)
		if pick != null:
			moves.append(pick)
	if not moves.is_empty() and not _has_strike(moves):
		# Swap a random one for a strike of the same tier.
		var i := rng.randi_range(0, moves.size() - 1)
		var tier := moves[i].tier
		var strikes := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
			return a.tier == tier and style_of(a) == Style.STRIKE)
		var strike := _pick_weighted(strikes, power_type, rng)
		if strike != null:
			moves[i] = strike
	return moves


# ----- learning -----

## OPTION_COUNT different moves the hero doesn't know yet, weighted by power
## type. Fewer if there aren't enough left.
static func roll_options(hero: Hero, rng: RandomNumberGenerator) -> Array[Ability]:
	var pool: Array[Ability] = []
	for ability in LeagueGenerator.all_abilities():
		if not hero.knows_move(ability):
			pool.append(ability)
	var options: Array[Ability] = []
	while options.size() < OPTION_COUNT and not pool.is_empty():
		var pick := _pick_weighted(pool, hero.power_type, rng)
		options.append(pick)
		pool.erase(pick)
	return options


## The moves `hero` could forget to make room for `incoming`: any attack,
## except their last strike if `incoming` isn't one.
static func forgettable_moves(hero: Hero, incoming: Ability) -> Array[Ability]:
	var result: Array[Ability] = []
	var strikes := hero.moves.filter(func(a: Ability) -> bool: return style_of(a) == Style.STRIKE).size()
	for move in hero.moves:
		if style_of(move) == Style.STRIKE and strikes <= 1 and style_of(incoming) != Style.STRIKE:
			continue
		result.append(move)
	return result


## An AI manager's move pick: takes the heaviest option that fits the power
## type best. When full, swaps out their weakest move (lowest tier, least
## on-type), but only for a heavier one; otherwise skips.
static func ai_learn(hero: Hero, rng: RandomNumberGenerator) -> void:
	var options: Array[Ability] = hero.roll_move_options(rng).duplicate()
	if options.is_empty():
		hero.skip_move_pick()
		return
	options.sort_custom(func(a: Ability, b: Ability) -> bool:
		return _ai_value(hero, a) > _ai_value(hero, b))
	var best: Ability = options[0]
	if hero.moves.size() < MAX_ATTACKS:
		hero.learn_move(best)
		return
	var candidates := forgettable_moves(hero, best)
	candidates.sort_custom(func(a: Ability, b: Ability) -> bool:
		return _ai_value(hero, a) < _ai_value(hero, b))
	if not candidates.is_empty() and candidates[0].tier < best.tier:
		hero.learn_move(best, candidates[0])
	else:
		hero.skip_move_pick()


static func _ai_value(hero: Hero, ability: Ability) -> float:
	return ability.tier * 10.0 + weight_for(hero.power_type, ability)


# ----- helpers -----

static func _pick_weighted(pool: Array, power_type: Hero.PowerType, rng: RandomNumberGenerator) -> Ability:
	if pool.is_empty():
		return null
	var weights := PackedFloat32Array()
	for ability: Ability in pool:
		weights.append(weight_for(power_type, ability))
	return pool[rng.rand_weighted(weights)]


static func _has_strike(moves: Array[Ability]) -> bool:
	for move in moves:
		if style_of(move) == Style.STRIKE:
			return true
	return false
