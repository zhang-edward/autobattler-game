class_name MoveRules
extends RefCounted

## How heroes get their attacks: ATTACK_COUNT to start, and new ones
## swapped in every few levels. Moves come from the hero's learn set: the moves of their
## archetype (Ability.archetypes) plus the basic moves any hero can learn,
## with their archetype's moves more likely.
##
## Every hero has exactly ATTACK_COUNT attacks, so no hero is stronger just
## for knowing more moves. Learning a move means forgetting one (or skipping
## the pick). The super and the assist aren't
## attacks and never change.
##
## Every move is an opener (starts an attack from neutral), a combo (only
## follows up a hit) or both (Ability.roles). A hero always keeps at least
## one opener, or they'd never start an attack.

## A hero earns a move pick at every level divisible by this (3, 6, 9...).
const LEARN_EVERY_LEVELS := 3
const ATTACK_COUNT := 4
## Moves offered per pick.
const OPTION_COUNT := 3

# TUNE: how much likelier a hero is to be offered one of their archetype's
# moves than a basic move.
const ARCHETYPE_MOVE_WEIGHT := 3.0
# Starting attacks: an opener and a combo, then any roles.
const STARTING_ROLES: Array[Ability.Role] = [Ability.Role.OPENER, Ability.Role.COMBO]


## How likely a hero of `archetype` is to be offered `ability`, relative to
## others. 0 if it isn't in their learn set.
static func weight_for(archetype: Ability.Archetype, ability: Ability) -> float:
	if not ability.learnable_by(archetype):
		return 0.0
	return ARCHETYPE_MOVE_WEIGHT if ability.archetypes.has(archetype) else 1.0


## Whether reaching `level` earns a move pick.
static func learns_move_at(level: int) -> bool:
	return level > 1 and level % LEARN_EVERY_LEVELS == 0


# ----- starting moves -----

## ATTACK_COUNT different moves from the archetype's learn set: an opener,
## a combo (if one is left), then any. The opener is never a projectile, so
## every hero has a reliable way in.
static func starting_moves(archetype: Ability.Archetype, rng: RandomNumberGenerator) -> Array[Ability]:
	var moves: Array[Ability] = []
	for i in ATTACK_COUNT:
		var pool := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
			if moves.has(a):
				return false
			if i == 0:
				return a.roles.has(Ability.Role.OPENER) and a.attack_type != Ability.AttackType.PROJECTILE
			return i >= STARTING_ROLES.size() or a.roles.has(STARTING_ROLES[i]))
		var pick := _pick_weighted(pool, archetype, rng)
		if pick == null:
			pick = _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return not moves.has(a)), archetype, rng)
		if pick != null:
			moves.append(pick)
	sort_moves(moves)
	return moves


## Orders a moveset for display: openers first, then combo-only moves.
static func sort_moves(moves: Array[Ability]) -> void:
	moves.sort_custom(func(a: Ability, b: Ability) -> bool:
		return is_opener(a) and not is_opener(b))


static func is_opener(ability: Ability) -> bool:
	return ability.roles.has(Ability.Role.OPENER)


# ----- learning -----

## OPTION_COUNT different moves from the hero's learn set that they don't
## know yet. Fewer if there aren't enough left.
static func roll_options(hero: Hero, rng: RandomNumberGenerator) -> Array[Ability]:
	var pool: Array[Ability] = []
	for ability in LeagueGenerator.all_abilities():
		if not hero.knows_move(ability) and ability.learnable_by(hero.archetype):
			pool.append(ability)
	var options: Array[Ability] = []
	while options.size() < OPTION_COUNT and not pool.is_empty():
		var pick := _pick_weighted(pool, hero.archetype, rng)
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


## An AI manager's move pick: learns one of the options at random in place
## of a random attack it can forget.
static func ai_learn(hero: Hero, rng: RandomNumberGenerator) -> void:
	var options := hero.roll_move_options(rng)
	if options.is_empty():
		hero.skip_move_pick()
		return
	var pick: Ability = options[rng.randi_range(0, options.size() - 1)]
	var forget: Ability = null
	if not hero.has_room_for_move():
		var candidates := forgettable_moves(hero, pick)
		forget = candidates[rng.randi_range(0, candidates.size() - 1)]
	hero.learn_move(pick, forget)


# ----- helpers -----

static func _pick_weighted(pool: Array, archetype: Ability.Archetype, rng: RandomNumberGenerator) -> Ability:
	pool = pool.filter(func(a: Ability) -> bool: return a.learnable_by(archetype))
	if pool.is_empty():
		return null
	var weights := PackedFloat32Array()
	for ability: Ability in pool:
		weights.append(weight_for(archetype, ability))
	return pool[rng.rand_weighted(weights)]

