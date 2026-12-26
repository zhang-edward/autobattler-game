class_name IdleBrainState
extends BrainState

const SPEED := 1.0

@export var attack_state: BrainState
@export var preferred_distance := 500.0
@export var deadzone := 200.0

var speed := SPEED

var _ability: Ability

func enter(_msg := {}) -> void:
	_ability = null

func get_intent(_delta: float) -> Intent:
	var target := brain.opponent()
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
	var direction := Vector2.ZERO
	if gap > preferred_distance + deadzone:
		direction.x = facing
	elif gap < preferred_distance - deadzone and not brain.is_against_wall(-facing):
		direction.x = - facing
	return _movement(direction * speed, facing)
