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
	var target := brain.nearest_opponent()
	if target == null:
		return null
	if not _target_is_hittable(target):
		state_machine.transition_to(idle_state)
		return null

	var to_target := target.global_position - brain.entity.global_position
	var facing := _facing(to_target)
	if _ability == null or brain.entity.ability_cooldowns.get(_ability, 0.0) > 0.0 or not _ability.can_target(target) \
			or not _ability.meets_condition(brain.entity, target):
		_ability = brain.draw_opener(target)
		if _ability == null:
			state_machine.transition_to(idle_state)
			return null

	if MagnetState.can_reach(brain.entity, target, _ability):
		state_machine.transition_to(follow_up_state)
		var action := _action(_ability, facing)
		action.target = target
		return action
	if brain.entity.is_airborne():
		return _movement(Vector2.ZERO, facing)

	var band := _ability.get_range_band()
	# Aerial moves used to walk to a jump-in band, jump, and fire once in reach.
	# They now magnet-leap from the ground like any other move, so the jump-in is turned off.
	# const JUMP_IN_MARGIN := 30.0
	# const JUMP_IN_OFFSET := -100.0
	# var is_aerial := _ability.user_state == Ability.UserState.AERIAL
	# if is_aerial:
	# 	var jump_in := _ability.ability_range + JumpState.AIR_SPEED * JumpState.JUMP_VELOCITY / SkirmishEntity.GRAVITY \
	# 		+ JUMP_IN_OFFSET
	# 	band = Vector2(jump_in - JUMP_IN_MARGIN, jump_in + JUMP_IN_MARGIN)
	var gap := absf(to_target.x)
	# if is_aerial and gap >= band.x and gap <= band.y \
	# 		and absf(to_target.y) <= IsometryUtils.Y_AXIS_HIT_RANGE * Y_TOLERANCE:
	# 	var jump := _movement(Vector2.ZERO, facing)
	# 	jump.jump = true
	# 	return jump
	if gap > band.y:
		_closing_in = true
	elif gap < band.y - BAND_MARGIN:
		_closing_in = false
	if gap < band.x:
		_backing_off = true
	elif gap > band.x + BAND_MARGIN:
		_backing_off = false

	var direction := _y_direction(to_target)
	var speed := SPEED
	if _closing_in:
		direction.x = facing
	elif _backing_off:
		if brain.entity.is_on_wall():
			state_machine.transition_to(idle_state)
			return null
		direction.x = - facing
		speed = IdleBrainState.SPEED

	return _movement(direction.normalized() * speed, facing)
