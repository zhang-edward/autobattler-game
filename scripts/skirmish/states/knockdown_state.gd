class_name KnockdownState
extends SkirmishState

## On the floor after a hit that knocks down. Only moves with `hits_downed` go for them.

# TUNE: unless the hit says otherwise
const SECONDS := 1.5
const ANIM := "male-rig/downed"

@export var move_state: MoveState

var _time_left := 0.0

func enter(msg := {}) -> void:
	_time_left = msg.get("seconds", SECONDS)
	e.absolute_velocity = Vector2.ZERO
	e.rig.play_animation(ANIM)

func take_hit() -> void:
	e.hit_shake = SkirmishEntity.HitShake.HORIZONTAL

func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		state_machine.transition_to(move_state)
