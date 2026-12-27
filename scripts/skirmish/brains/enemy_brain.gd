class_name EnemyBrain
extends ChainBrain

const WALK_SPEED := 1.0
# TUNE: how close it stays while its chains recharge
const DISTANCE := 250.0
const DEADZONE := 75.0
# TUNE: how long its moves wind up while it punishes
const PUNISH_STARTUP := 0.15

var _distance := DISTANCE
var _deadzone := DEADZONE
var _speed := WALK_SPEED
var _punish_chain: Chain
var _is_punishing := false
var _usual_startup := 0.0

func _ready() -> void:
	chain_ended.connect(_on_chain_ended)

## Drops what it's doing for this chain
func punish(chain: Chain) -> void:
	if _is_punishing or entity.is_dead:
		return
	if _chain != null:
		_end_chain()
	_punish_chain = chain.duplicate()
	for ability in _punish_chain.abilities:
		entity.add_ability(ability)
	_is_punishing = true
	_usual_startup = entity.entity_config.min_startup
	entity.entity_config.min_startup = PUNISH_STARTUP

func _on_chain_ended(chain: Chain, _was_interrupted: bool) -> void:
	if _is_punishing and chain == _punish_chain:
		_is_punishing = false
		entity.entity_config.min_startup = _usual_startup

func is_between_chains() -> bool:
	return not _is_punishing and super()

func next_chain() -> Chain:
	return _punish_chain if _is_punishing else super()

func keep_distance(distance: float, deadzone: float, speed: float) -> void:
	_distance = distance
	_deadzone = deadzone
	_speed = speed

func _move_between_chains(to_target: float) -> Vector2:
	var toward := signf(to_target) if to_target != 0.0 else entity.facing()
	if absf(to_target) > _distance + _deadzone:
		return Vector2(toward * _speed, 0.0)
	if absf(to_target) < _distance - _deadzone and not is_against_wall(-toward):
		return Vector2(-toward * _speed, 0.0)
	return Vector2.ZERO
