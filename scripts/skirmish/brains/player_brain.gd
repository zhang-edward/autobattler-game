class_name PlayerBrain
extends Brain

## Fights for the player: does the moves of their first ready chain in order,
## each on the nearest enemy it can hit. Keeps away from enemies while every
## chain is on cooldown.

signal ability_used(ability: Ability, was_empowered: bool)
signal chain_ended(chain: Chain, was_interrupted: bool)
signal break_prevented(ability: Ability)

const SPEED := 2.5
# TUNE: how much closer than needed it gets before it stops, so it doesn't
# start again as soon as the target moves
const STOP_MARGIN := 40.0
const Y_STOP := 5.0
const FACING_DEADZONE := 8.0
# How much closer another enemy has to be to become the target
const TARGET_SWITCH_DISTANCE := 60.0
# TUNE: while no chain is ready, how far away enemies stop mattering
const KEEP_AWAY_DISTANCE := 450.0
const KEEP_AWAY_SPEED := 0.95
const BACK_OFF_START := 0.3
const BACK_OFF_STOP := 0.1
const WALL_DISTANCE := 10.0

# Copies, as moves can leave them during the fight
var chains: Array[Chain] = []
# The place in the current chain of the next move
var ability_index := 0
# Types of the moves landed in a row in the current chain. A miss clears it.
var landed_types: Array[Ability.AttackType] = []
# Null between chains
var _chain: Chain
var _times_used: Dictionary[Ability, int] = {}
# Whether the next move is doubled by the one before it
var _next_doubled := false
# The same, for the move in use
var _extra_damage := 0
var _hits_twice := false
var _damage_scale := 1.0
# Moves exhausted this fight
var _exhausts := 0
var _target: SkirmishEntity
var _closing_in := false
var _aligning_y := false
var _backing_off := false

func configure(chains_: Array[Chain]) -> void:
	for chain in chains_:
		var copy := Chain.new()
		copy.abilities = chain.abilities.duplicate()
		chains.append(copy)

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

func _end_chain() -> void:
	var chain := _chain
	var was_interrupted := not _is_chain_over()
	chain.cooldown_left = chain.cooldown()
	_chain = null
	ability_index = 0
	landed_types.clear()
	_next_doubled = false
	chain_ended.emit(chain, was_interrupted)

func _attacks(ability: Ability) -> bool:
	return ability.attack_type != Ability.AttackType.NONE

func _has_attacks() -> bool:
	return chains.any(func(chain: Chain) -> bool: return chain.abilities.any(_attacks))

func uses_left(ability: Ability) -> int:
	return ability.uses - _times_used.get(ability, 0)

# Only asked for when the hero can act, so the last move of a chain is over by then
func get_intent(_delta: float) -> Intent:
	if _is_chain_over():
		_end_chain()
	if opponents().is_empty() or not _has_attacks() or entity.is_poise_broken():
		return null
	var ability := next_ability()
	var intent := Intent.new()
	if ability != null and not _attacks(ability):
		intent.ability = ability
		return intent
	var target := _nearest(opponents()) if ability == null else _pick_target(ability)
	var to_target := target.global_position - entity.global_position
	intent.facing = signf(to_target.x) if absf(to_target.x) > FACING_DEADZONE else entity.facing()
	if ability == null:
		intent.direction = _keep_away()
		return intent
	# It only hits enemies in the air and there are none, so it misses and the chain goes on
	var has_no_target := not ability.can_target(target) and not ability.hits_grounded
	if has_no_target or ability.in_reach(entity, target, true) or MagnetState.can_reach(entity, target, ability):
		intent.ability = ability
		intent.target = null if has_no_target else target
		return intent
	intent.direction = _approach(ability, to_target)
	return intent

# The nearest one the move can hit now, or just the nearest. It stays the same
# until another is clearly closer.
func _pick_target(ability: Ability) -> SkirmishEntity:
	var others := opponents()
	var hittable := others.filter(func(other: SkirmishEntity) -> bool: return ability.can_target(other))
	if not hittable.is_empty():
		others = hittable
	var nearest := _nearest(others)
	if not is_instance_valid(_target) or not others.has(_target) or _distance_to(nearest) < _distance_to(_target) - TARGET_SWITCH_DISTANCE:
		_target = nearest
	return _target

func _distance_to(other: SkirmishEntity) -> float:
	return entity.global_position.distance_to(other.global_position)

func _nearest(others: Array) -> SkirmishEntity:
	var nearest: SkirmishEntity = null
	var nearest_distance := INF
	for other: SkirmishEntity in others:
		var distance := _distance_to(other)
		if distance < nearest_distance:
			nearest = other
			nearest_distance = distance
	return nearest

# Only as close as the move needs, so a ranged one keeps its distance
func _approach(ability: Ability, to_target: Vector2) -> Vector2:
	var reach := ability.get_range_band().y
	var gap := to_target.abs()
	_closing_in = gap.x > (reach - STOP_MARGIN if _closing_in else reach)
	_aligning_y = gap.y > (Y_STOP if _aligning_y else IsometryUtils.Y_AXIS_HIT_RANGE * 0.5)
	var direction := Vector2.ZERO
	if _closing_in:
		direction.x = to_target.x
	if _aligning_y:
		direction.y = to_target.y / IsometryUtils.DEPTH_SCALE
	return direction.normalized() * SPEED

# From every enemy nearby, the closest ones most
func _keep_away() -> Vector2:
	var away := Vector2.ZERO
	for other in opponents():
		var offset := entity.global_position - other.global_position
		offset.y /= IsometryUtils.DEPTH_SCALE
		if offset.length() < KEEP_AWAY_DISTANCE:
			away += offset.normalized() * (1.0 - offset.length() / KEEP_AWAY_DISTANCE)
	if entity.test_move(entity.global_transform, Vector2(signf(away.x) * WALL_DISTANCE, 0.0)):
		away.x = 0.0
	if entity.test_move(entity.global_transform, Vector2(0.0, signf(away.y) * WALL_DISTANCE)):
		away.y = 0.0
	_backing_off = away.length() > (BACK_OFF_STOP if _backing_off else BACK_OFF_START)
	return away.normalized() * KEEP_AWAY_SPEED if _backing_off else Vector2.ZERO

func ability_started(ability: Ability) -> void:
	var was_empowered := is_next_empowered()
	_chain = next_chain()
	_chain.extra_damage += ability.chain_damage
	_extra_damage = _chain.extra_damage
	if ability.combo_bonus != null:
		_extra_damage += ability.combo_bonus.extra_damage(bonus_progress(ability))
	_hits_twice = _next_doubled and _attacks(ability)
	_next_doubled = _next_doubled and not _attacks(ability)
	_damage_scale = pow(2.0, _exhausts) if ability.doubles_per_exhaust else 1.0
	ability_used.emit(ability, was_empowered)
	_times_used[ability] = _times_used.get(ability, 0) + 1
	ability_index += 1
	if ability.uses > 0 and uses_left(ability) <= 0:
		_exhaust(_chain, ability_index - 1)

# It becomes a junk move or leaves its chain
func _exhaust(chain: Chain, index: int) -> void:
	_exhausts += 1
	if chain.abilities[index].turns_into != null:
		chain.abilities[index] = chain.abilities[index].turns_into
		return
	chain.abilities.remove_at(index)
	if chain == _chain and index < ability_index:
		ability_index -= 1

func prevents_break() -> bool:
	for chain in chains:
		var index := chain.abilities.find_custom(func(a: Ability) -> bool: return a.prevents_break)
		if index != -1:
			break_prevented.emit(chain.abilities[index])
			_exhaust(chain, index)
			return true
	return false

func damage_scale() -> float:
	return _damage_scale

func extra_damage() -> int:
	return _extra_damage

func hits_twice() -> bool:
	return _hits_twice

func is_next_empowered() -> bool:
	var ability := next_ability()
	return ability != null and _attacks(ability) \
			and (_next_doubled or charged_bonus(ability) != null or (ability.doubles_per_exhaust and _exhausts > 0))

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
