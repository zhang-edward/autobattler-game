class_name FallState
extends SkirmishState

@export var move_state: MoveState

func enter(_msg := {}) -> void:
	e.rig.play_animation("male-rig/fall")

func physics_update(delta: float) -> void:
	var intent := e.brain.get_intent(delta)
	if intent != null and intent.facing != 0.0:
		e.rig_wrapper.scale.x = -1.0 if intent.facing < 0.0 else 1.0
	if _try_start_ability(intent):
		return
	_steer_in_air(intent)

	if not e.is_airborne():
		state_machine.transition_to(move_state)
