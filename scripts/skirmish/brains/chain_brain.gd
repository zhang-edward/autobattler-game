class_name ChainBrain
extends Node

## Does the moves of its first ready chain in order. What it does between chains and how
## it gets in reach are up to the brains that extend it.

signal chain_ended(chain: Chain, was_interrupted: bool)
signal ability_used(ability: Ability, was_empowered: bool)
signal exhaustion_recovered(ability: Ability)

# How close to a wall counts as being against it
const WALL_DISTANCE := 10.0
const SPEED := 2.5
# TUNE: how much closer than needed it gets before it stops, so it doesn't
# start again as soon as the target moves
const STOP_MARGIN := 40.0
const FACING_DEADZONE := 8.0

var entity: SkirmishEntity
# Copies, as moves can leave them during the fight
var chains: Array[Chain] = []
# The place in the current chain of the next move
var ability_index := 0
# Types of the moves landed in a row in the current chain. A miss clears it.
var landed_types: Array[Ability.AttackType] = []
# Null between chains
var _chain: Chain
# Every move used or not this fight, with the ones they turned into
var moves: Array[Ability] = []
var times_used: Dictionary[Ability, int] = {}
# Moves spent this fight
var spent := 0
# For the move in use
var extra_damage := 0
var damage_scale := 1.0
# The move that makes this one hit twice, or null
var doubler: Ability
var _next_doubler: Ability
var _closing_in := false

func configure(chains_: Array[Chain]) -> void:
	for chain in chains_:
		var copy := Chain.new()
		copy.abilities = chain.abilities.duplicate()
		chains.append(copy)
		moves.append_array(copy.abilities)

# Virtual. Where to go while every chain is on cooldown.
func _move_between_chains(_to_target: float) -> Vector2:
	return Vector2.ZERO

# Virtual. Whether it can start the ability on the target from here.
func _can_reach(ability: Ability, target: SkirmishEntity) -> bool:
	return ability.in_reach(entity, target, true)

func _physics_process(delta: float) -> void:
	# Speed boosts recharge chains faster too
	var recharge := delta * entity.hitstop_scale * entity.entity_config.speed_multiplier()
	for chain in chains:
		chain.cooldown_left = maxf(chain.cooldown_left - recharge, 0.0)
	var state: State = entity.state_machine.state
	if _chain != null and (state == entity.hurt_state or state == entity.ragdoll_state or entity.is_exhausted()):
		_end_chain()

## The current chain, or the first ready one. Null if there is none.
func next_chain() -> Chain:
	if _chain != null:
		return _chain
	for chain in chains:
		if chain.cooldown_left <= 0.0 and not chain.abilities.is_empty():
			return chain
	return null

# Null when no chain is ready, or the last move of the current one is still going
func next_ability() -> Ability:
	var chain := next_chain()
	return null if chain == null or _is_chain_over() else chain.abilities[ability_index]

func _is_chain_over() -> bool:
	return _chain != null and ability_index >= _chain.abilities.size()

func is_between_chains() -> bool:
	return _chain == null or _is_chain_over()

func _end_chain() -> void:
	var chain := _chain
	var was_interrupted := not _is_chain_over()
	chain.cooldown_left = chain.cooldown() * entity.entity_config.cooldown_scale
	_chain = null
	ability_index = 0
	landed_types.clear()
	_next_doubler = null
	chain_ended.emit(chain, was_interrupted)

func _attacks(ability: Ability) -> bool:
	return ability.attack_type != Ability.AttackType.NONE

func _has_attacks() -> bool:
	return chains.any(func(chain: Chain) -> bool: return chain.abilities.any(_attacks))

# Only asked for when the fighter can act, so the last move of a chain is over by then
func get_intent(_delta: float) -> Intent:
	if _is_chain_over():
		_end_chain()
	var target := opponent()
	if target == null or not _has_attacks() or entity.is_exhausted():
		return null
	var ability := next_ability()
	var intent := Intent.new()
	if ability != null and not _attacks(ability):
		intent.ability = ability
		return intent
	var to_target := target.global_position.x - entity.global_position.x
	intent.facing = signf(to_target) if absf(to_target) > FACING_DEADZONE else entity.facing()
	if ability == null:
		intent.direction = _move_between_chains(to_target)
		return intent
	# It only hits enemies in the air and they're on the ground, so it misses and the chain goes on
	var has_no_target := not ability.can_target(target) and not ability.hits_grounded
	if has_no_target or _can_reach(ability, target):
		intent.ability = ability
		intent.target = null if has_no_target else target
		return intent
	intent.direction = _approach(ability, to_target)
	return intent

# Only as close as the move needs, so a ranged one keeps its distance
func _approach(ability: Ability, to_target: float) -> Vector2:
	var reach := ability.get_range_band().y
	_closing_in = absf(to_target) > (reach - STOP_MARGIN if _closing_in else reach)
	return Vector2(signf(to_target) * SPEED, 0.0) if _closing_in else Vector2.ZERO

func active_effects(ability: Ability) -> Array[AbilityEffect]:
	return ability.effects.filter(func(effect: AbilityEffect) -> bool: return effect.is_active(self))

func is_next_empowered() -> bool:
	var ability := next_ability()
	if ability == null or not _attacks(ability):
		return false
	return _next_doubler != null or active_effects(ability).any(func(effect: AbilityEffect) -> bool: return effect.burns())

func ability_started(ability: Ability) -> void:
	var was_empowered := is_next_empowered()
	_chain = next_chain()
	_chain.extra_damage += ability.chain_damage()
	extra_damage = _chain.extra_damage + _chain.neighbor_damage(ability_index)
	damage_scale = 1.0
	for effect in active_effects(ability):
		extra_damage += effect.extra_damage(self)
		damage_scale *= effect.damage_scale(self)
	doubler = null
	if _attacks(ability):
		doubler = _next_doubler
		_next_doubler = null
	ability_index += 1
	ability_used.emit(ability, was_empowered)
	for effect in ability.effects:
		effect.on_used(self, ability)

func ability_landed(ability: Ability) -> void:
	landed_types.append(ability.attack_type)

func ability_missed(_ability: Ability) -> void:
	landed_types.clear()

func double_next(by: Ability) -> void:
	_next_doubler = by

## The move leaves its chain
func spend(ability: Ability) -> void:
	spent += 1
	var chain := _chain_of(ability)
	var index := chain.abilities.find(ability)
	chain.abilities.remove_at(index)
	if chain == _chain and index < ability_index:
		ability_index -= 1

func replace(ability: Ability, next: Ability) -> void:
	next = next.duplicate()
	var chain := _chain_of(ability)
	chain.abilities[chain.abilities.find(ability)] = next
	moves.insert(moves.find(ability) + 1, next)
	entity.add_ability(next)

func _chain_of(ability: Ability) -> Chain:
	return chains[chains.find_custom(func(chain: Chain) -> bool: return chain.abilities.has(ability))]

func uses_left(ability: Ability) -> int:
	return ability.effects.reduce(func(left: int, e: AbilityEffect) -> int: return maxi(left, e.uses_left(self, ability)), -1)

## Whether one of its moves gets the fighter up at once
func recovers_from_exhaustion() -> bool:
	for chain in chains:
		for ability in chain.abilities:
			if ability.effects.any(func(effect: AbilityEffect) -> bool: return effect.on_exhausted(self, ability)):
				exhaustion_recovered.emit(ability)
				return true
	return false

func opponents() -> Array[SkirmishEntity]:
	var found: Array[SkirmishEntity] = []
	for node in entity.get_parent().get_children():
		var other := node as SkirmishEntity
		if other != null and other.is_active and not other.is_dead and other.entity_type != entity.entity_type:
			found.append(other)
	return found

## Who they're fighting, or null
func opponent() -> SkirmishEntity:
	var others := opponents()
	return null if others.is_empty() else others[0]

## Whether there's a wall right next to them on that side (-1 or 1)
func is_against_wall(side: float) -> bool:
	return entity.test_move(entity.global_transform, Vector2(side * WALL_DISTANCE, 0.0))
