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
	if not intent.ability.can_use_from_state(e):
		return false
	var is_player := e.brain is PlayerBrain
	var out_of_reach := is_instance_valid(intent.target) and not intent.ability.in_reach(e, intent.target, is_player)
	if out_of_reach and not is_player:
		return false
	if intent.facing != 0.0:
		e.rig_wrapper.scale.x = intent.facing
	if out_of_reach or (intent.ability.user_state == Ability.UserState.AERIAL and not e.is_airborne()):
		next_state = e.magnet_state
	state_machine.transition_to(next_state, {"ability": intent.ability, "target": intent.target})
	e.brain.ability_started(intent.ability)
	return true

func _try_block(intent: Intent) -> bool:
	if intent == null or not intent.block or e.block_cooldown > 0.0 or e.is_airborne():
		return false
	state_machine.transition_to(e.block_state)
	return true

func _steer_in_air(intent: Intent) -> void:
	if intent != null and e.brain is PlayerBrain:
		e.absolute_velocity = intent.direction * e.move_speed * e.entity_config.move_speed_multiplier()
