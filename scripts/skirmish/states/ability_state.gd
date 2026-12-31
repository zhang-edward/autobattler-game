class_name AbilityState
extends SkirmishState

enum Phase {STARTUP, ACTIVE, RECOVERY}

# TUNE: between a hit's freeze and its second hit
const SECOND_HIT_DELAY := 0.06
const HIT_SMEAR_EFFECT := preload("res://prefabs/hit_smear_effect.tscn")

var ability: Ability
var phase: Phase
var phase_timer := 0.0
var hit_connected := false
var _effects: Array[AbilityEffect] = []
var _hitbox: Hitbox
var _hit_smear: HitSmearEffect

func init(ability_: Ability) -> void:
	ability = ability_

# Virtual. Whether the next move can start before this one is over.
func _can_cancel() -> bool:
	return true

func enter(_msg := {}) -> void:
	hit_connected = false
	_effects = e.brain.active_effects(ability)
	_hit_smear = null
	e.absolute_velocity = Vector2.ZERO
	_enter_phase(Phase.STARTUP)

func physics_update(delta: float) -> void:
	if phase == Phase.RECOVERY and hit_connected:
		var intent := e.brain.get_intent(delta)
		if _can_cancel() and _try_start_ability(intent):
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
			var startup := maxf(ability.startup.duration * e.entity_config.startup_scale, e.entity_config.min_startup)
			if startup <= 0.0:
				_enter_phase(Phase.ACTIVE)
				return
			_start_timed_phase(ability.startup, startup / e.entity_config.speed_multiplier(), &"", &"active")
		Phase.ACTIVE:
			_spawn_hit_smear()
			_active_entered()
		Phase.RECOVERY:
			_attack_over()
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
		e.absolute_velocity = Vector2(e.facing() * velocity.x * SkirmishEntity.BODY_SCALE, 0.0)
	if velocity.y != 0.0:
		e.z_velocity = velocity.y

func exit() -> void:
	if phase == Phase.STARTUP and is_instance_valid(_hit_smear):
		_hit_smear.queue_free()
	if not hit_connected:
		e.brain.ability_missed(ability)

func _spawn_hit_smear() -> void:
	if ability.hit_smear_ramp == null or _hit_smear != null:
		return
	_hit_smear = HIT_SMEAR_EFFECT.instantiate() as HitSmearEffect
	var lead_left := clampf(phase_timer, 0.0, HitSmearEffect.LEAD_SECONDS) if phase == Phase.STARTUP else 0.0
	_hit_smear.init(e, ability.hit_smear_ramp, ability.hit_smear_texture, ability.hit_smear_flip, HitSmearEffect.LEAD_SECONDS - lead_left)
	_hit_smear.scale.y *= SkirmishEntity.BODY_SCALE
	e.rig_wrapper.add_child(_hit_smear)

func _end_move() -> void:
	state_machine.transition_to(e.fall_state if e.is_airborne() else e.move_state)

func _spawn_hitbox(config: HitboxConfig) -> void:
	_hitbox = e.spawn_hitbox(config, ability.hit_smear_ramp, ability.types, _power(config.hit))
	_hitbox.hit_connected.connect(_handle_hit_connected)
	if e.brain.doubler != null:
		_hitbox.hit_connected.connect(_queue_second_hit.bind(_hitbox, config.hit, _power(config.hit), e.move_use))

func _power(hit: HitConfig) -> float:
	var extra := float(e.brain.extra_damage) / hit.damage if hit.damage > 0 else 0.0
	return (1.0 + extra) * e.brain.damage_scale

# Only for the first hit that lands
func _queue_second_hit(target: SkirmishEntity, _damage: int, hitbox: Hitbox, hit: HitConfig, power: float, use: int) -> void:
	if e.brain.doubler == null:
		return
	e.brain.doubler = null
	var offset := hitbox.global_position - target.global_position
	get_tree().create_timer(hit.hitstop + SECOND_HIT_DELAY, true, true).timeout.connect(_second_hit.bind(target, offset, hit, power, use))

func _second_hit(target: SkirmishEntity, offset: Vector2, hit: HitConfig, power: float, use: int) -> void:
	var dealt_before := e.entity_config.damage_dealt
	if target.take_hit(hit, e, ability.types, power, use, true) and e.entity_config.damage_dealt > dealt_before:
		EffectManager.spawn_hit_spark(target.global_position + offset, target.global_position - e.global_position, ability.hit_smear_ramp)

func _handle_hit_connected(_target: SkirmishEntity, _damage: int) -> void:
	if hit_connected:
		return
	hit_connected = true
	e.brain.ability_landed(ability)
	for effect in _effects:
		effect.on_landed(e, ability)

func _attack_over() -> void:
	for effect in ability.effects:
		effect.on_over(e)

func _active_entered() -> void:
	pass

func _active_update(_delta: float) -> void:
	pass
