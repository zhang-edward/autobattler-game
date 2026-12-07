class_name SkirmishState
extends State

@onready var e: SkirmishEntity = entity as SkirmishEntity

func movement_direction(delta: float) -> Vector2:
	var intent := e.brain.get_intent(delta)
	return intent.direction if intent != null else Vector2.ZERO

func _try_start_ability(intent: Intent) -> bool:
	if intent == null or intent.ability == null:
		return false
	var next_state: State = e.ability_to_state.get(intent.ability)
	if next_state == null or e.ability_cooldowns.get(intent.ability, 0.0) > 0.0:
		return false
	if is_instance_valid(intent.target) and not intent.ability.meets_condition(e, intent.target):
		return false
	if is_instance_valid(intent.target) \
			and not (intent.ability.can_use_from_state(e) and intent.ability.in_reach(e, intent.target)):
		if not MagnetState.can_reach(e, intent.target, intent.ability):
			return false
		e.ability_cooldowns[intent.ability] = intent.ability.cooldown
		state_machine.transition_to(e.magnet_state, {"ability": intent.ability, "target": intent.target, "is_counter": intent.is_counter})
		return true
	if not intent.ability.can_use_from_state(e):
		return false
	e.ability_cooldowns[intent.ability] = intent.ability.cooldown
	state_machine.transition_to(next_state, {"target": intent.target, "is_counter": intent.is_counter})
	return true
