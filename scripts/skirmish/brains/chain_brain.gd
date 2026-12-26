class_name ChainBrain
extends Brain

## Does the moves of its first ready chain in order. What it does between chains and how
## it gets in reach are up to the brains that extend it.

signal chain_ended(chain: Chain, was_interrupted: bool)

const SPEED := 2.5
# TUNE: how much closer than needed it gets before it stops, so it doesn't
# start again as soon as the target moves
const STOP_MARGIN := 40.0
const FACING_DEADZONE := 8.0

# Copies, as moves can leave them during the fight
var chains: Array[Chain] = []
# The place in the current chain of the next move
var ability_index := 0
# Types of the moves landed in a row in the current chain. A miss clears it.
var landed_types: Array[Ability.AttackType] = []
# Null between chains
var _chain: Chain
# Whether the next move is doubled by the one before it
var _next_doubled := false
# The same, for the move in use
var _extra_damage := 0
var _hits_twice := false
var _closing_in := false

func configure(chains_: Array[Chain]) -> void:
	for chain in chains_:
		var copy := Chain.new()
		copy.abilities = chain.abilities.duplicate()
		chains.append(copy)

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
	if _chain != null and (state == entity.hurt_state or state == entity.ragdoll_state or entity.is_poise_broken()):
		_end_chain()

## The current chain, or the first ready one. Null if there is none.
func next_chain() -> Chain:
	if _chain != null:
		return _chain
	for chain in chains:
		if chain.cooldown_left <= 0.0 and not chain.abilities.all(func(a: Ability) -> bool: return a is JunkAbility):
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
	_next_doubled = false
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
	if target == null or not _has_attacks() or entity.is_poise_broken():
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

func ability_started(ability: Ability) -> void:
	_chain = next_chain()
	_chain.extra_damage += ability.chain_damage
	_extra_damage = _chain.extra_damage + _chain.neighbor_damage(ability_index)
	if _is_fatigue_full():
		_extra_damage += ability.full_fatigue_damage
	if ability.combo_bonus != null:
		_extra_damage += ability.combo_bonus.extra_damage(bonus_progress(ability))
	_hits_twice = _next_doubled and _attacks(ability)
	_next_doubled = _next_doubled and not _attacks(ability)
	ability_index += 1

func _is_fatigue_full() -> bool:
	return entity.max_fatigue > 0 and entity.fatigue >= entity.max_fatigue

func extra_damage() -> int:
	return _extra_damage

func hits_twice() -> bool:
	return _hits_twice

func bonus_progress(ability: Ability) -> int:
	return 0 if ability.combo_bonus == null else ability.combo_bonus.progress(landed_types)

func charged_bonus(ability: Ability) -> ComboBonus:
	if ability.combo_bonus == null or not ability.combo_bonus.is_charged(bonus_progress(ability)):
		return null
	return ability.combo_bonus

func ability_landed(ability: Ability) -> void:
	landed_types.append(ability.attack_type)
	if ability.doubles_next:
		_next_doubled = true

func ability_missed(_ability: Ability) -> void:
	landed_types.clear()
