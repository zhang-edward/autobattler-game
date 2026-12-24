class_name PlayerBrain
extends Brain

const SPEED := 2.5
# TUNE: how long a press waits for the entity to be able to act on it
const BUFFER_SECONDS := 0.2
const MAX_STAMINA := 100.0
# TUNE: how long after the last attack stamina starts to refill
const STAMINA_REFILL_DELAY := 0.8
const STAMINA_REFILL_PER_SECOND := 50.0

var ability_index := 0
var stamina := MAX_STAMINA
# Types of the moves landed in a row. A miss or getting hit clears it.
var landed_types: Array[Ability.AttackType] = []
var _refill_delay := 0.0
var _attack_buffer := 0.0
var _block_buffer := 0.0
var _jump_buffer := 0.0

func _ready() -> void:
	entity.took_hit.connect(func(_combo_hits: int, _is_punish: bool) -> void: landed_types.clear())

func _physics_process(delta: float) -> void:
	delta *= entity.hitstop_scale
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)
	_block_buffer = maxf(_block_buffer - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_refill_stamina(delta)
	if Input.is_action_just_pressed("attack") and next_ability().can_use_from_state(entity) and stamina >= next_ability().stamina_cost:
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

func _refill_stamina(delta: float) -> void:
	var state := entity.state_machine.state
	if state is AbilityState or state == entity.magnet_state:
		_refill_delay = STAMINA_REFILL_DELAY
	elif _refill_delay > 0.0:
		_refill_delay -= delta
	else:
		stamina = minf(stamina + STAMINA_REFILL_PER_SECOND * delta, MAX_STAMINA)

func ability_started(ability: Ability) -> void:
	_attack_buffer = 0.0
	stamina -= ability.stamina_cost
	ability_index = (ability_index + 1) % entity.entity_config.abilities.size()

# A move can't charge itself, so a sequence has to be longer than the bonus needs
func bonus_progress(ability: Ability) -> int:
	if ability.combo_bonus == null or entity.entity_config.abilities.size() <= ability.combo_bonus.count:
		return 0
	return ability.combo_bonus.progress(landed_types)

func charged_bonus(ability: Ability) -> ComboBonus:
	if ability.combo_bonus == null or bonus_progress(ability) < ability.combo_bonus.count:
		return null
	return ability.combo_bonus

func ability_landed(ability: Ability) -> void:
	landed_types.append(ability.attack_type)

func ability_missed(_ability: Ability) -> void:
	landed_types.clear()
