class_name AttackBrainState
extends BrainState

const SPEED := 2.5
const BAND_MARGIN := 15.0

@export var idle_state: BrainState
@export var follow_up_state: BrainState

var _ability: Ability
var _closing_in := false
var _backing_off := false

func enter(msg := {}) -> void:
	_ability = msg.get("ability")
	_closing_in = false
	_backing_off = false

func get_intent(_delta: float) -> Intent:
	var target := brain.opponent()
	if target == null:
		return null
	if not _target_is_hittable(target):
		state_machine.transition_to(idle_state)
		return null

	var to_target := target.global_position - brain.entity.global_position
	var facing := _facing(to_target)
	if _ability == null or brain.entity.ability_cooldowns.get(_ability, 0.0) > 0.0 or not _ability.can_target(target):
		_ability = brain.draw_opener(target)
		if _ability == null:
			state_machine.transition_to(idle_state)
			return null

	if _ability.can_use_from_state(brain.entity) and _ability.in_reach(brain.entity, target):
		state_machine.transition_to(follow_up_state)
		var action := _action(_ability, facing)
		action.target = target
		return action
	if brain.entity.is_airborne():
		return _movement(Vector2.ZERO, facing)

	var band := _ability.get_range_band()
	var gap := absf(to_target.x)
	if gap > band.y:
		_closing_in = true
	elif gap < band.y - BAND_MARGIN:
		_closing_in = false
	if gap < band.x:
		_backing_off = true
	elif gap > band.x + BAND_MARGIN:
		_backing_off = false

	var direction := Vector2.ZERO
	var speed := SPEED
	if _closing_in:
		direction.x = facing
	elif _backing_off:
		if brain.entity.is_on_wall():
			state_machine.transition_to(idle_state)
			return null
		direction.x = - facing
		speed = IdleBrainState.SPEED

	return _movement(direction * speed, facing)
