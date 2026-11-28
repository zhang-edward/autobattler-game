class_name SkirmishState
extends State

@onready var e: SkirmishEntity = entity as SkirmishEntity

func movement_direction(delta: float) -> Vector2:
	var intent := e.brain.get_intent(delta)
	return intent.direction if intent != null else Vector2.ZERO

func _try_start_ability(intent: Intent) -> bool:
	if intent == null or intent.ability == null or not intent.ability.can_use_from(e):
		return false
	var next_state: State = e.ability_to_state.get(intent.ability)
	if next_state == null or e.ability_cooldowns.get(intent.ability, 0.0) > 0.0:
		return false
	e.ability_cooldowns[intent.ability] = intent.ability.cooldown
	state_machine.transition_to(next_state)
	return true
