class_name MoveRules
extends RefCounted

## Rolls a hero's attacks. Moves come from the hero's archetype
## (Ability.archetypes) plus the basic moves any hero can have, with their
## archetype's moves more likely.
##
## Every hero starts with STARTING_ATTACKS, at least one of them their
## archetype's own. At teaching levels (LevelRules)
## they learn another, until they know as many as their stars allow
## (ATTACKS_BY_STARS): the player picks one of attack_choices, AI heroes
## get a random one (Hero.learn_attack). Known attacks are never replaced.
##
## Every move is an opener (starts an attack from neutral), a combo (only
## follows up a hit) or both (Ability.roles). A hero always has at least
## one opener, or they'd never start an attack, and is never given a
## combo-only move that nothing they know can set up (can_trigger).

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
# TUNE: the knockdown chance a move needs to count as setting up combo
# moves that only hit airborne targets (Air Jab and the like).
const LAUNCHER_KNOCKDOWN := 0.3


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
			if i > 0 and not can_trigger(a, moves):
				return false
			return i >= FIRST_ROLES.size() or a.roles.has(FIRST_ROLES[i]))
		var pick := _pick_weighted(pool, archetype, rng)
		if pick == null:
			pick = _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return not moves.has(a)), archetype, rng)
		if pick != null:
			moves.append(pick)
	_ensure_archetype_move(moves, archetype, rng)
	sort_attacks(moves)
	return moves


## Swaps a starting move for one of the archetype's own if none of them is:
## the combo slot first (any role if the archetype has no combo moves that
## fit), else the opener (never a projectile).
static func _ensure_archetype_move(moves: Array[Ability], archetype: Ability.Archetype, rng: RandomNumberGenerator) -> void:
	if moves.is_empty() or moves.any(func(a: Ability) -> bool: return a.archetypes.has(archetype)):
		return
	var own := LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool: return a.archetypes.has(archetype) and not moves.has(a))
	if moves.size() >= 2:
		var opener: Array[Ability] = [moves[0]]
		var combos := own.filter(func(a: Ability) -> bool: return a.roles.has(Ability.Role.COMBO) and can_trigger(a, opener))
		var pick := _pick_weighted(combos if not combos.is_empty() else own.filter(func(a: Ability) -> bool: return can_trigger(a, opener)), archetype, rng)
		if pick != null:
			moves[1] = pick
			return
	var pick := _pick_weighted(own.filter(func(a: Ability) -> bool:
		return a.roles.has(Ability.Role.OPENER) and a.attack_type != Ability.AttackType.PROJECTILE), archetype, rng)
	if pick != null:
		moves[0] = pick


## A random move for a hero of `archetype` to learn (learnable), or null if
## there's none left.
static func roll_new_attack(archetype: Ability.Archetype, known: Array[Ability], rng: RandomNumberGenerator) -> Ability:
	return _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
		return learnable(a, archetype, known)), archetype, rng)


## Whether a hero of `archetype` who knows `known` can learn `ability`: a
## move open to their archetype (its own, or a basic move any hero can have)
## they don't know, that something they know can set up.
static func learnable(ability: Ability, archetype: Ability.Archetype, known: Array[Ability]) -> bool:
	return ability.available_to(archetype) and not known.has(ability) and can_trigger(ability, known)


## Up to `count` different attacks a hero of `archetype` who knows `known`
## could learn, for the player to pick from (LevelRules.CHOICES).
static func attack_choices(archetype: Ability.Archetype, known: Array[Ability], rng: RandomNumberGenerator, count: int) -> Array[Ability]:
	var picked: Array[Ability] = []
	for i in count:
		var ability := _pick_weighted(LeagueGenerator.all_abilities().filter(func(a: Ability) -> bool:
			return not picked.has(a) and learnable(a, archetype, known)), archetype, rng)
		if ability == null:
			break
		picked.append(ability)
	return picked


## Whether `move` would ever get used alongside `known`: openers always do;
## a combo-only move needs something in the kit that can set it up.
static func can_trigger(move: Ability, known: Array) -> bool:
	if move.roles.has(Ability.Role.OPENER):
		return true
	var reached: Array = known.filter(func(a: Ability) -> bool: return a.roles.has(Ability.Role.OPENER))
	var waiting: Array = known.filter(func(a: Ability) -> bool: return not reached.has(a))
	waiting.append(move)
	var grew := true
	while grew:
		grew = false
		for m: Ability in waiting.duplicate():
			if reached.any(func(r: Ability) -> bool: return sets_up(r, m)):
				if m == move:
					return true
				reached.append(m)
				waiting.erase(m)
				grew = true
	return false


## Whether landing `first` can leave the target where combo move `next`
## can hit it: projectiles let anything follow; an airborne-only move needs
## a launch; a grounded-only one needs a hit that doesn't always knock down.
static func sets_up(first: Ability, next: Ability) -> bool:
	if first == next:
		return false
	if first is ProjectileAbility:
		return true
	var hit := first.get_hit()
	var knockdown := hit.knockdown_chance if hit != null else 0.0
	if not next.hits_grounded:
		return knockdown >= LAUNCHER_KNOCKDOWN
	if not next.hits_aerial:
		return knockdown < 1.0
	return true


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

