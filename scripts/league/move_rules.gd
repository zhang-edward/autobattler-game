class_name MoveRules
extends RefCounted

## How heroes get their attacks: the starting three, and new ones learned
## every few levels. Moves come from every move in res://abilities/
## (LeagueGenerator.all_abilities), weighted by the hero's power type, so
## Elemental heroes lean toward projectiles and Physical heroes toward
## strikes, but off-type moves can still turn up.
##
## A hero holds at most MAX_ATTACKS attacks. Learning a move when full means
## forgetting one (or skipping the pick). The super and the tag-in attack
## aren't attacks and never change.
##
## Every move is an opener (starts an attack from neutral), a combo (only
## follows up a hit) or both (Ability.roles). A hero always keeps at least
## one opener, or they'd never start an attack.

## A hero earns a move pick at every level divisible by this (3, 6, 9...).
const LEARN_EVERY_LEVELS := 3
const MAX_ATTACKS := 5
## Moves offered per pick.
const OPTION_COUNT := 3

# TUNE: how likely each power type is to be offered each attack type,
# relative to the others. Every melee type has the old strike weight.
const TYPE_WEIGHTS := {
	Hero.PowerType.ELEMENTAL: {
		Ability.AttackType.STRIKE: 1.0, Ability.AttackType.AERIAL: 1.0, Ability.AttackType.WALL_SLAM: 1.0,
		Ability.AttackType.GRAB: 1.0, Ability.AttackType.PROJECTILE: 4.0},
	Hero.PowerType.PHYSICAL: {
		Ability.AttackType.STRIKE: 3.0, Ability.AttackType.AERIAL: 3.0, Ability.AttackType.WALL_SLAM: 3.0,
		Ability.AttackType.GRAB: 3.0, Ability.AttackType.PROJECTILE: 0.5},
	Hero.PowerType.PSYCHIC: {
		Ability.AttackType.STRIKE: 1.0, Ability.AttackType.AERIAL: 1.0, Ability.AttackType.WALL_SLAM: 1.0,
		Ability.AttackType.GRAB: 1.0, Ability.AttackType.PROJECTILE: 2.0},
	Hero.PowerType.TRANSFORMATION: {
		Ability.AttackType.STRIKE: 2.0, Ability.AttackType.AERIAL: 2.0, Ability.AttackType.WALL_SLAM: 2.0,
		Ability.AttackType.GRAB: 2.0, Ability.AttackType.PROJECTILE: 1.0},
}
# Starting attacks: an opener and a combo.
const STARTING_ROLES: Array[Ability.Role] = [Ability.Role.OPENER, Ability.Role.COMBO]


## How likely `power_type` is to be offered `ability`, relative to others.
static func weight_for(power_type: Hero.PowerType, ability: Ability) -> float:
	return TYPE_WEIGHTS[power_type][ability.attack_type]


## Whether reaching `level` earns a move pick.
static func learns_move_at(level: int) -> bool:
	return level > 1 and level % LEARN_EVERY_LEVELS == 0


# ----- starting moves -----

## An opener and a combo, different moves, weighted by power type. The
## opener is never a projectile, so every hero has a reliable way in.
static func starting_moves(power_type: Hero.PowerType, rng: RandomNumberGenerator) -> Array[Ability]:
	var moves: Array[Ability] = []
	for i in STARTING_ROLES.size():
		var role := STARTING_ROLES[i]
		var pool := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
			return a.roles.has(role) and not moves.has(a) and (i > 0 or a.attack_type != Ability.AttackType.PROJECTILE))
		var pick := _pick_weighted(pool, power_type, rng)
		if pick != null:
			moves.append(pick)
	sort_moves(moves)
	return moves


## The attack a hero leaps in with when tagging in: an opener, weighted by
## power type.
static func tag_in_move(power_type: Hero.PowerType, rng: RandomNumberGenerator) -> Ability:
	var pool := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return is_opener(a))
	return _pick_weighted(pool, power_type, rng)


## Orders a moveset for display: openers first, then combo-only moves.
static func sort_moves(moves: Array[Ability]) -> void:
	moves.sort_custom(func(a: Ability, b: Ability) -> bool:
		return is_opener(a) and not is_opener(b))


static func is_opener(ability: Ability) -> bool:
	return ability.roles.has(Ability.Role.OPENER)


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
## except their last opener if `incoming` isn't one.
static func forgettable_moves(hero: Hero, incoming: Ability) -> Array[Ability]:
	var result: Array[Ability] = []
	var openers := hero.moves.filter(func(a: Ability) -> bool: return is_opener(a)).size()
	for move in hero.moves:
		if is_opener(move) and openers <= 1 and not is_opener(incoming):
			continue
		result.append(move)
	return result


## An AI manager's move pick: takes the hardest-hitting option that fits
## the power type best. When full, swaps out their weakest move (least
## damage, least on-type), but only for a stronger one; otherwise skips.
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
	if not candidates.is_empty() and power(candidates[0]) < power(best):
		hero.learn_move(best, candidates[0])
	else:
		hero.skip_move_pick()


static func _ai_value(hero: Hero, ability: Ability) -> float:
	return power(ability) + weight_for(hero.power_type, ability)


## A move's total damage per use (every hit of a flurry counts).
static func power(ability: Ability) -> float:
	var hit := ability.get_hit()
	return hit.damage * ability.get_hit_count() if hit != null else 0.0


# ----- helpers -----

static func _pick_weighted(pool: Array, power_type: Hero.PowerType, rng: RandomNumberGenerator) -> Ability:
	if pool.is_empty():
		return null
	var weights := PackedFloat32Array()
	for ability: Ability in pool:
		weights.append(weight_for(power_type, ability))
	return pool[rng.rand_weighted(weights)]

