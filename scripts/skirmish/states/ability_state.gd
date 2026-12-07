class_name AbilityState
extends SkirmishState

enum Phase {STARTUP, ACTIVE, RECOVERY}

const HIT_SMEAR_EFFECT := preload("res://prefabs/hit_smear_effect.tscn")

var ability: Ability
var phase: Phase
var phase_timer := 0.0
var hit_connected := false
## Started as a counter out of a block: its hits can't be blocked
var is_counter := false
# An aerial move drifts with its target until the strike, so the gap from the magnet dash holds
var _carried_velocity := false
var _hit_smear: HitSmearEffect

func init(ability_: Ability) -> void:
	ability = ability_

func can_cancel_into(other: Ability) -> bool:
	if ability.roles.has(Ability.Role.FINISHER):
		return false
	return other.roles.has(Ability.Role.COMBO) or other.roles.has(Ability.Role.FINISHER)

func enter(msg := {}) -> void:
	hit_connected = false
	is_counter = msg.get("is_counter", false)
	_hit_smear = null
	var target = msg.get("target")
	_carried_velocity = ability.user_state == Ability.UserState.AERIAL and is_instance_valid(target)
	e.absolute_velocity = (target as SkirmishEntity).absolute_velocity if _carried_velocity else Vector2.ZERO
	if ability.overload > 0 and e.skirmish != null:
		var bar := e.skirmish.pressure_bar_for(e.side)
		if bar != null:
			bar.add_segments(ability.overload)
	_enter_phase(Phase.STARTUP)

func physics_update(delta: float) -> void:
	if phase == Phase.RECOVERY and hit_connected:
		var intent := e.brain.get_intent(delta)
		if intent != null and intent.ability != null and can_cancel_into(intent.ability) and _try_start_ability(intent):
			return

	if phase == Phase.ACTIVE:
		_active_update(delta)
		return

	var config := ability.startup if phase == Phase.STARTUP else ability.recovery
	e.absolute_velocity *= 1.0 - config.friction

	phase_timer -= delta
	if phase == Phase.STARTUP and phase_timer <= HitSmearEffect.LEAD_SECONDS:
		_spawn_hit_smear()
	if phase_timer > 0.0:
		return
	if phase == Phase.STARTUP:
		_enter_phase(Phase.ACTIVE)
	else:
		_end_move()

func _enter_phase(next_phase: Phase) -> void:
	phase = next_phase
	match phase:
		Phase.STARTUP:
			if ability.startup.duration <= 0.0:
				_enter_phase(Phase.ACTIVE)
				return
			_start_timed_phase(ability.startup, ability.startup.duration / e.entity_config.speed_multiplier(), &"", &"active")
		Phase.ACTIVE:
			if _carried_velocity:
				e.absolute_velocity = Vector2.ZERO
			_spawn_hit_smear()
			_active_entered()
		Phase.RECOVERY:
			if ability.recovery.duration <= 0.0:
				_end_move()
				return
			_start_timed_phase(ability.recovery, ability.recovery.duration / e.entity_config.speed_multiplier(), &"recovery", &"")

func _start_timed_phase(config: PhaseConfig, duration: float, start_marker: StringName, end_marker: StringName) -> void:
	phase_timer = duration
	_apply_velocity(config.velocity)
	var anim := _phase_anim()
	if anim.is_empty():
		return
	var animation: Animation = e.rig.anim_player.get_animation(anim)
	var start_time: float = 0.0 if start_marker.is_empty() else animation.get_marker_time(start_marker)
	var end_time: float = animation.length if end_marker.is_empty() else animation.get_marker_time(end_marker)
	var speed: float = (end_time - start_time) / duration
	e.rig.anim_player.play_section_with_markers(anim, start_marker, end_marker, -1, speed)

func _phase_anim() -> String:
	return ability.anim

func _apply_velocity(velocity: Vector2) -> void:
	if velocity.x != 0.0:
		e.absolute_velocity = Vector2(e.facing() * velocity.x, 0.0)
	if velocity.y != 0.0:
		e.z_velocity = velocity.y

func exit() -> void:
	if phase == Phase.STARTUP and is_instance_valid(_hit_smear):
		_hit_smear.queue_free()

func _spawn_hit_smear() -> void:
	if ability.hit_smear_ramp == null or _hit_smear != null:
		return
	_hit_smear = HIT_SMEAR_EFFECT.instantiate() as HitSmearEffect
	var lead_left := clampf(phase_timer, 0.0, HitSmearEffect.LEAD_SECONDS) if phase == Phase.STARTUP else 0.0
	_hit_smear.init(e, ability.hit_smear_ramp, ability.hit_smear_texture, ability.hit_smear_flip, HitSmearEffect.LEAD_SECONDS - lead_left)
	e.rig_wrapper.add_child(_hit_smear)

func _end_move() -> void:
	state_machine.transition_to(e.fall_state if e.is_airborne() else e.move_state)

func _spawn_hitbox(config: HitboxConfig) -> void:
	e.spawn_hitbox(config, ability.hit_smear_ramp).hit_connected.connect(_handle_hit_connected)

func _handle_hit_connected() -> void:
	hit_connected = true

func _active_entered() -> void:
	pass

func _active_update(_delta: float) -> void:
	pass
