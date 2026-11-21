class_name ExhaustedState
extends SkirmishState

@export var move_state: MoveState

func enter(_msg := {}) -> void:
	if e.exhausted_time_left <= 0.0:
		e.exhausted_time_left = SkirmishEntity.EXHAUSTED_SECONDS
		e.rig.modulate *= SkirmishEntity.EXHAUSTED_TINT
	e.absolute_velocity = Vector2.ZERO
	e.z = 0.0
	e.z_velocity = 0.0
	e.rig.play_animation("male-rig/downed")

func physics_update(_delta: float) -> void:
	if e.exhausted_time_left <= SkirmishEntity.EXHAUSTED_SECONDS - SkirmishEntity.EXHAUSTED_DOWNED_SECONDS:
		state_machine.transition_to(move_state)
