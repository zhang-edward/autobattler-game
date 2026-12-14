class_name MultiHitState
extends AbilityState

var multi_hit: MultiHitAbility
var step_index := 0
var _hitbox_left := 0.0
var _hitbox_spawned := false

func init(ability_: Ability) -> void:
	super.init(ability_)
	multi_hit = ability as MultiHitAbility

func _active_entered() -> void:
	step_index = 0
	_start_step()

func _active_update(delta: float) -> void:
	phase_timer -= delta
	_hitbox_left -= delta
	if not _hitbox_spawned and _hitbox_left <= 0.0:
		_hitbox_spawned = true
		var step := multi_hit.steps[step_index]
		_apply_velocity(step.velocity)
		_spawn_hitbox(step.hitbox)
	if phase_timer > 0.0:
		return
	step_index += 1
	if step_index == multi_hit.steps.size():
		_enter_phase(Phase.RECOVERY)
	else:
		_start_step()

# The first step's windup plays during startup. Later steps play their own windup here.
func _start_step() -> void:
	var step := multi_hit.steps[step_index]
	var animation: Animation = e.rig.anim_player.get_animation(step.anim)
	var start_marker: StringName = &"active" if step_index == 0 else &""
	var start_time := animation.get_marker_time(&"active") if step_index == 0 else 0.0
	e.rig.anim_player.play_section_with_markers(step.anim, start_marker, &"recovery")
	_hitbox_left = animation.get_marker_time(&"active") - start_time
	_hitbox_spawned = false
	phase_timer = animation.get_marker_time(&"recovery") - start_time

func _phase_anim() -> String:
	return multi_hit.steps[0 if phase == Phase.STARTUP else -1].anim
