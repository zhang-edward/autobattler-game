class_name PlayerBrain
extends ChainBrain

## Fights for the player with their chains. It dashes into reach, keeps away from the
## enemy while every chain is on cooldown, and its moves can have limited uses.

signal ability_used(ability: Ability, was_empowered: bool)
signal exhaustion_recovered(ability: Ability)

# TUNE: while no chain is ready, it backs off when the enemy is closer than the first,
# until they're as far as the second
const BACK_OFF_START := 315.0
const BACK_OFF_STOP := 405.0
const KEEP_AWAY_SPEED := 0.95

# Every move used or not this fight, with the ones they turned into
var moves: Array[Ability] = []
var _times_used: Dictionary[Ability, int] = {}
var _damage_scale := 1.0
# Moves spent this fight
var _spent := 0
var _backing_off := false

func configure(chains_: Array[Chain]) -> void:
	super(chains_)
	for chain in chains:
		moves.append_array(chain.abilities)

func uses_left(ability: Ability) -> int:
	return ability.uses - _times_used.get(ability, 0)

func _can_reach(ability: Ability, target: SkirmishEntity) -> bool:
	return super(ability, target) or MagnetState.can_reach(entity, target, ability)

func _move_between_chains(to_target: float) -> Vector2:
	var away := -signf(to_target) if to_target != 0.0 else -entity.facing()
	_backing_off = absf(to_target) < (BACK_OFF_STOP if _backing_off else BACK_OFF_START) and not is_against_wall(away)
	return Vector2(away * KEEP_AWAY_SPEED, 0.0) if _backing_off else Vector2.ZERO

func ability_started(ability: Ability) -> void:
	var was_empowered := is_next_empowered()
	super(ability)
	_damage_scale = pow(2.0, _spent) if ability.doubles_per_spent else 1.0
	ability_used.emit(ability, was_empowered)
	if not ability.recovers_from_exhaustion:
		_count_use(_chain, ability_index - 1)

# After the last one it turns into another move, or is spent and leaves its chain
func _count_use(chain: Chain, index: int) -> void:
	var ability := chain.abilities[index]
	_times_used[ability] = _times_used.get(ability, 0) + 1
	if ability.uses == 0 or uses_left(ability) > 0:
		return
	if ability.turns_into != null:
		chain.abilities[index] = ability.turns_into.duplicate()
		entity.add_ability(chain.abilities[index])
		moves.insert(moves.find(ability) + 1, chain.abilities[index])
		return
	_spent += 1
	chain.abilities.remove_at(index)
	if chain == _chain and index < ability_index:
		ability_index -= 1

func recovers_from_exhaustion() -> bool:
	for chain in chains:
		var index := chain.abilities.find_custom(func(a: Ability) -> bool: return a.recovers_from_exhaustion)
		if index != -1:
			exhaustion_recovered.emit(chain.abilities[index])
			_count_use(chain, index)
			return true
	return false

func damage_scale() -> float:
	return _damage_scale

func is_next_empowered() -> bool:
	var ability := next_ability()
	return ability != null and _attacks(ability) \
			and (_next_doubled or charged_bonus(ability) != null or (ability.doubles_per_spent and _spent > 0) \
			or (ability.full_fatigue_damage > 0 and entity.is_fatigue_full()))
