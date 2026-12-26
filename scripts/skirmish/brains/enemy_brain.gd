class_name EnemyBrain
extends ChainBrain

## Fights with an EnemyType's chains. It walks into reach, and stays around a set distance
## while every chain is on cooldown.

const WALK_SPEED := 1.0

var _distance := 500.0
var _deadzone := 200.0
var _speed := WALK_SPEED

## How far to stay from the target between chains, and how fast to get there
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
