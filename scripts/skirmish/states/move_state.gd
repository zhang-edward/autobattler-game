class_name MoveState
extends SkirmishState

@export var jump_state: JumpState

func physics_update(delta: float) -> void:
	# Flinching from a hit (SkirmishEntity._flinch): hold still while the
	# hurt animation plays.
	if e.flinch_time_left > 0.0:
		e.absolute_velocity = Vector2.ZERO
		return
	var intent := e.brain.get_intent(delta)
	if intent != null and intent.facing != 0.0:
		e.rig_wrapper.scale.x = -1.0 if intent.facing < 0.0 else 1.0
	elif e.absolute_velocity.x != 0.0:
		e.rig_wrapper.scale.x = -1.0 if e.absolute_velocity.x < 0.0 else 1.0

	if _try_start_ability(intent):
		return

	var direction := intent.direction if intent != null else Vector2.ZERO
	var speed := e.move_speed * e.entity_config.move_speed_multiplier()
	if e.exhausted_time_left > 0.0:
		direction = direction.limit_length(IdleBrainState.SPEED)
		speed *= SkirmishEntity.EXHAUSTED_SPEED_SCALE

	e.absolute_velocity = direction * speed
	if e.absolute_velocity == Vector2.ZERO:
		if e.rig.anim_player.current_animation != "male-rig/idle":
			e.rig.play_animation("male-rig/idle")
	else:
		var anim := "male-rig/run" if direction.length() > IdleBrainState.SPEED else "male-rig/walk"
		if e.rig.anim_player.current_animation != anim:
			e.rig.play_animation(anim)

	if e.z == 0 and intent != null and intent.jump:
		state_machine.transition_to(jump_state)
