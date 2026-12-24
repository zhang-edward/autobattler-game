class_name PlayerBrain
extends Brain

const SPEED := 2.5
# TUNE: how long a press waits for the entity to be able to act on it
const BUFFER_SECONDS := 0.2

var ability_index := 0
var _attack_buffer := 0.0
var _block_buffer := 0.0
var _jump_buffer := 0.0

func _physics_process(delta: float) -> void:
	delta *= entity.hitstop_scale
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)
	_block_buffer = maxf(_block_buffer - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("attack") and next_ability().can_use_from_state(entity):
		_attack_buffer = BUFFER_SECONDS
	if Input.is_action_just_pressed("block"):
		_block_buffer = BUFFER_SECONDS
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = BUFFER_SECONDS

func next_ability() -> Ability:
	return entity.entity_config.abilities[ability_index]

func get_intent(_delta: float) -> Intent:
	var intent := Intent.new()
	intent.direction = Input.get_vector("move_left", "move_right", "move_up", "move_down") * SPEED
	intent.facing = signf(intent.direction.x)
	intent.jump = _jump_buffer > 0.0
	intent.block = _block_buffer > 0.0
	if _attack_buffer > 0.0:
		intent.ability = next_ability()
		intent.target = _magnet_target(intent.ability, intent.facing if intent.facing != 0.0 else entity.facing())
	return intent

# The nearest opponent on the side the player is facing
func _magnet_target(ability: Ability, facing: float) -> SkirmishEntity:
	var nearest: SkirmishEntity = null
	for other in opponents():
		var to_other := other.global_position - entity.global_position
		if to_other.x * facing < 0.0 or not MagnetState.can_reach(entity, other, ability):
			continue
		if nearest == null or to_other.length() < entity.global_position.distance_to(nearest.global_position):
			nearest = other
	return nearest

func ability_started(_ability: Ability) -> void:
	_attack_buffer = 0.0
	ability_index = (ability_index + 1) % entity.entity_config.abilities.size()
