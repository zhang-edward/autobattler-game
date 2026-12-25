class_name IdleBrainState
extends BrainState

const SPEED := 1.0
const TEAMMATE_DISTANCE := 200.0
const MIN_DIRECTION := 0.2

@export var attack_state: BrainState
@export var preferred_distance := 500.0
@export var deadzone := 200.0

var speed := SPEED

var _ability: Ability

func enter(_msg := {}) -> void:
	brain.pick_target(preferred_distance + deadzone)
	_ability = null

func _away_from_opponents() -> Vector2:
	var comfort_range := preferred_distance - deadzone
	var away := Vector2.ZERO
	for other in brain.opponents():
		var offset: Vector2 = brain.entity.global_position - other.global_position
		if offset != Vector2.ZERO and offset.length() < comfort_range:
			away += offset.normalized() * (1.0 - offset.length() / comfort_range)
	return away

# Mostly apart in depth, so a team doesn't end up in single file
func _away_from_teammates() -> Vector2:
	var away := Vector2.ZERO
	for other in brain.teammates():
		var offset: Vector2 = brain.entity.global_position - other.global_position
		offset.y /= IsometryUtils.DEPTH_SCALE
		if offset.length() >= TEAMMATE_DISTANCE:
			continue
		var side := signf(offset.y) if offset.y != 0.0 else signf(brain.entity.get_index() - other.get_index())
		away += Vector2(offset.x, side * TEAMMATE_DISTANCE).normalized() * (1.0 - offset.length() / TEAMMATE_DISTANCE)
	return away

func get_intent(_delta: float) -> Intent:
	var target := brain.nearest_opponent()
	if target == null:
		return null

	if _ability == null:
		var openers: Array[Ability] = []
		for ability in brain.entity.entity_config.abilities:
			if ability.roles.has(Ability.Role.OPENER):
				openers.append(ability)
		_ability = null if openers.is_empty() else openers.pick_random()
	if not brain.can_attack():
		pass
	elif _target_is_open(target):
		var ability := brain.draw_opener(target)
		if ability != null:
			state_machine.transition_to(attack_state, {"ability": ability})
	elif _ability != null and brain.entity.ability_cooldowns.get(_ability, 0.0) <= 0.0 and _target_is_hittable(target) \
		and _ability.can_target(target):
		state_machine.transition_to(attack_state, {"ability": _ability})

	var to_target := target.global_position - brain.entity.global_position
	# Face the target whatever else happens, so retreating doesn't turn the entity around
	var facing := _facing(to_target)
	var gap := absf(to_target.x)
	var direction := _y_direction(to_target) if brain.teammates().is_empty() else Vector2.ZERO
	if gap > preferred_distance + deadzone:
		direction.x = facing
	elif gap < preferred_distance - deadzone:
		direction.x = - facing
	direction = direction.normalized() + _away_from_opponents() + 2.0 * _away_from_teammates()
	if direction.length() < MIN_DIRECTION:
		direction = Vector2.ZERO
	return _movement(direction.limit_length(1.0) * speed, facing)
