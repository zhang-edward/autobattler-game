class_name PlayerBrain
extends Brain

## Fights for the player: does the moves of their sequence in order, each on
## the nearest enemy it can hit.

signal ability_used(ability: Ability, was_empowered: bool)
signal looped
signal break_prevented(ability: Ability)

const SPEED := 2.5
# TUNE: how much closer than needed it gets before it stops, so it doesn't
# start again as soon as the target moves
const STOP_MARGIN := 40.0
const Y_STOP := 5.0
const FACING_DEADZONE := 8.0
# How much closer another enemy has to be to become the target
const TARGET_SWITCH_DISTANCE := 60.0

var ability_index := 0
# Types of the moves landed in a row. A miss clears it.
var landed_types: Array[Ability.AttackType] = []
# By place in the sequence
var _times_used: Array[int] = []
# Added to every hit. Grows each time the sequence loops.
var _loop_damage := 0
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

# Null once every move has left the sequence
func next_ability() -> Ability:
	var abilities := entity.entity_config.abilities
	return null if abilities.is_empty() else abilities[ability_index]

func _attacks(ability: Ability) -> bool:
	return ability.attack_type != Ability.AttackType.NONE

func configure() -> void:
	_times_used.resize(entity.entity_config.abilities.size())

func uses_left(index: int) -> int:
	return entity.entity_config.abilities[index].uses - _times_used[index]

func get_intent(_delta: float) -> Intent:
	if opponents().is_empty() or not entity.entity_config.abilities.any(_attacks) or entity.is_poise_broken():
		return null
	var ability := next_ability()
	var intent := Intent.new()
	if not _attacks(ability):
		intent.ability = ability
		return intent
	var target := _pick_target(ability)
	var to_target := target.global_position - entity.global_position
	intent.facing = signf(to_target.x) if absf(to_target.x) > FACING_DEADZONE else entity.facing()
	# It only hits enemies in the air and there are none, so it misses and the sequence goes on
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

func ability_started(ability: Ability) -> void:
	var was_empowered := is_next_empowered()
	_extra_damage = _loop_damage
	if ability.combo_bonus != null:
		_extra_damage += ability.combo_bonus.extra_damage(bonus_progress(ability))
	_hits_twice = _next_doubled and _attacks(ability)
	_next_doubled = _next_doubled and not _attacks(ability)
	_damage_scale = pow(2.0, _exhausts) if ability.doubles_per_exhaust else 1.0
	ability_used.emit(ability, was_empowered)
	var index := ability_index
	_times_used[index] += 1
	ability_index += 1
	if ability.uses > 0 and uses_left(index) <= 0:
		_exhaust(index)
	_end_loop_if_over()

# It becomes a junk move or leaves the sequence
func _exhaust(index: int) -> void:
	_exhausts += 1
	var abilities := entity.entity_config.abilities
	if abilities[index].turns_into != null:
		abilities[index] = abilities[index].turns_into
		return
	abilities.remove_at(index)
	_times_used.remove_at(index)
	if index < ability_index:
		ability_index -= 1

func _end_loop_if_over() -> void:
	var abilities := entity.entity_config.abilities
	if ability_index < abilities.size():
		return
	ability_index = 0
	for ability in abilities:
		_loop_damage += ability.loop_damage
	looped.emit()

func prevents_break() -> bool:
	var index := entity.entity_config.abilities.find_custom(func(a: Ability) -> bool: return a.prevents_break)
	if index == -1:
		return false
	break_prevented.emit(entity.entity_config.abilities[index])
	_exhaust(index)
	_end_loop_if_over()
	return true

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
	if ability.combo_bonus == null or not ability.combo_bonus.is_charged(bonus_progress(ability), entity.entity_config.abilities.filter(_attacks).size()):
		return null
	return ability.combo_bonus

func ability_landed(ability: Ability) -> void:
	landed_types.append(ability.attack_type)
	if ability.doubles_next:
		_next_doubled = true

func ability_missed(_ability: Ability) -> void:
	landed_types.clear()
