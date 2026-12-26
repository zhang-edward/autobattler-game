class_name MoveState
extends SkirmishState

# Faster than this, they run
const WALK_SPEED := 1.0

func physics_update(delta: float) -> void:
	var intent := e.brain.get_intent(delta)
	if intent != null and intent.facing != 0.0:
		e.rig_wrapper.scale.x = -1.0 if intent.facing < 0.0 else 1.0
	elif e.absolute_velocity.x != 0.0:
		e.rig_wrapper.scale.x = -1.0 if e.absolute_velocity.x < 0.0 else 1.0

	if _try_start_ability(intent):
		return

	var direction := intent.direction if intent != null else Vector2.ZERO

	e.absolute_velocity = direction * e.move_speed * e.entity_config.speed_multiplier()
	if e.absolute_velocity == Vector2.ZERO:
		if e.rig.anim_player.current_animation != "male-rig/idle":
			e.rig.play_animation("male-rig/idle")
	else:
		var anim := "male-rig/run" if direction.length() > WALK_SPEED else "male-rig/walk"
		if e.rig.anim_player.current_animation != anim:
			e.rig.play_animation(anim)
