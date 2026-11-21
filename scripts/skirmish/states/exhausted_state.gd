class_name ExhaustedState
extends SkirmishState

const EXHAUSTED_SECONDS := 5.0

@export var move_state: MoveState

func enter(_msg := {}) -> void:
	if e.exhausted_time_left <= 0.0:
		e.exhausted_time_left = EXHAUSTED_SECONDS
	e.absolute_velocity = Vector2.ZERO
	e.z = 0.0
	e.z_velocity = 0.0
	e.rig.play_animation("male-rig/downed")

func physics_update(_delta: float) -> void:
	if e.exhausted_time_left <= 0.0:
		state_machine.transition_to(move_state)
