class_name IdleBrainState
extends BrainState

const SPEED := 1.0

@export var attack_state: BrainState
@export var preferred_distance := 500.0
@export var deadzone := 200.0
@export var dash_back_range := 120.0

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
	if _target_is_open(target):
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
	var direction := _y_direction(to_target)
	var dash := 0.0
	if gap > preferred_distance + deadzone:
		direction.x = facing
	elif gap < preferred_distance - deadzone:
		direction.x = - facing
		if gap < dash_back_range and preferred_distance - gap > DASH_MIN_DISTANCE and not brain.entity.is_on_wall():
			dash = - facing
	direction = direction.normalized() + _away_from_opponents()
	return _movement(direction.normalized() * SPEED, facing, dash)
