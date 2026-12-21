class_name MoveRules
extends RefCounted

## Rolls a hero's attacks. Moves come from the hero's archetype
## (Ability.archetypes) plus the basic moves any hero can have, with their
## archetype's moves more likely.
##
## Every hero starts with STARTING_ATTACKS. Each time one of their moves
## ranks up they learn a random new one (Hero.learn_attack), until they know
## as many as their stars allow (ATTACKS_BY_STARS). Known attacks are never
## replaced, and the player can't choose them.
##
## Every move is an opener (starts an attack from neutral), a combo (only
## follows up a hit) or both (Ability.roles). A hero always has at least
## one opener, or they'd never start an attack.

const STARTING_ATTACKS := 2
## How many attacks a hero can know, by stars (index 0 unused). A 5-star's
## edge is rank IV, not a sixth attack.
const ATTACKS_BY_STARS: Array[int] = [0, 2, 3, 4, 5, 5]

# TUNE: how much likelier a hero is to get one of their archetype's moves
# than a basic move.
const ARCHETYPE_MOVE_WEIGHT := 3.0
# TUNE: how likely a hero is to get an assist that attacks (a throw, Web
# Pull, Pushback), against 1 for one that helps the lead (BoostAssist).
const ATTACK_ASSIST_WEIGHT := 0.33
# The attacks: an opener and a combo, then any roles.
const FIRST_ROLES: Array[Ability.Role] = [Ability.Role.OPENER, Ability.Role.COMBO]


## How likely a hero of `archetype` is to get `ability`, relative to others.
## 0 if they can't.
static func weight_for(archetype: Ability.Archetype, ability: Ability) -> float:
	if not ability.available_to(archetype):
		return 0.0
	return ARCHETYPE_MOVE_WEIGHT if ability.archetypes.has(archetype) else 1.0


## How many attacks a hero with `stars` can know.
static func attack_limit(stars: int) -> int:
	return ATTACKS_BY_STARS[clampi(stars, 1, ATTACKS_BY_STARS.size() - 1)]


## `count` different moves for a hero of `archetype`: an opener, a combo
## (if one is left), then any. The opener is never a projectile, so every
## hero has a reliable way in.
static func roll_attacks(archetype: Ability.Archetype, rng: RandomNumberGenerator, count := STARTING_ATTACKS) -> Array[Ability]:
	var moves: Array[Ability] = []
	for i in count:
		var pool := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
			if moves.has(a):
				return false
			if i == 0:
				return a.roles.has(Ability.Role.OPENER) and a.attack_type != Ability.AttackType.PROJECTILE
			return i >= FIRST_ROLES.size() or a.roles.has(FIRST_ROLES[i]))
		var pick := _pick_weighted(pool, archetype, rng)
		if pick == null:
			pick = _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return not moves.has(a)), archetype, rng)
		if pick != null:
			moves.append(pick)
	sort_attacks(moves)
	return moves


## A random move for a hero of `archetype` that isn't in `known`, or null
## if there's none left.
static func roll_new_attack(archetype: Ability.Archetype, known: Array[Ability], rng: RandomNumberGenerator) -> Ability:
	return _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return not known.has(a)), archetype, rng)


## Openers first, then combo-only moves; otherwise in the order learned.
static func sort_attacks(moves: Array[Ability]) -> void:
	var openers := moves.filter(func(a: Ability) -> bool: return a.roles.has(Ability.Role.OPENER))
	var rest := moves.filter(func(a: Ability) -> bool: return not a.roles.has(Ability.Role.OPENER))
	moves.clear()
	moves.append_array(openers)
	moves.append_array(rest)


## A random assist. Any archetype can have any assist.
static func roll_assist(rng: RandomNumberGenerator) -> Ability:
	var pool := LeagueGenerator.all_assists()
	if pool.is_empty():
		return null
	var weights := PackedFloat32Array()
	for assist in pool:
		weights.append(1.0 if assist is BoostAssist else ATTACK_ASSIST_WEIGHT)
	return pool[rng.rand_weighted(weights)]


static func _pick_weighted(pool: Array, archetype: Ability.Archetype, rng: RandomNumberGenerator) -> Ability:
	pool = pool.filter(func(a: Ability) -> bool: return a.available_to(archetype))
	if pool.is_empty():
		return null
	var weights := PackedFloat32Array()
	for ability: Ability in pool:
		weights.append(weight_for(archetype, ability))
	return pool[rng.rand_weighted(weights)]

