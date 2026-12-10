class_name BlockState
extends SkirmishState

var block_timer := 0.0

func enter(msg := {}) -> void:
	var dir: Vector2 = msg.get("dir", Vector2.ZERO)
	if dir.x != 0.0:
		e.rig_wrapper.scale.x = - dir.x
	block_timer = msg.get("hitstun", HurtState.HITSTUN_SECONDS)
	e.rig.anim_player.play_section_with_markers("male-rig/block", "active")
	e.absolute_velocity = Vector2(e.facing() * -msg.get("pushback", 0.0), 0)

func physics_update(delta: float) -> void:
	# Block pushback friction
	e.absolute_velocity *= 0.9

	block_timer -= delta
	if block_timer <= 0.0:
		state_machine.transition_to(e.move_state)

## Called by take_hit for a hit that would be blocked. Starts a Counter move
## against `source` instead.
func try_counter(source: SkirmishEntity) -> bool:
	var brain := e.brain as AIBrain
	if brain == null:
		return false
	var counter := brain.draw_counter(source)
	if counter == null:
		return false
	var dx := source.global_position.x - e.global_position.x
	if absf(dx) > 1.0:
		e.rig_wrapper.scale.x = signf(dx)
	var intent := Intent.new()
	intent.ability = counter
	intent.target = source
	intent.is_counter = true
	if source.is_airborne() and e.counters_aerial():
		# Strikes at the attacker in the air where it stands, without dashing to them
		e.ability_cooldowns[counter] = counter.cooldown
		state_machine.transition_to(e.ability_to_state[counter], {"target": source, "is_counter": true})
	elif not _try_start_ability(intent):
		return false
	brain.state_machine.transition_to(brain.follow_up_state)
	return true
