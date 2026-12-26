class_name AbilityState
extends SkirmishState

enum Phase {STARTUP, ACTIVE, RECOVERY}

# TUNE: between a hit's freeze and its second hit (Brain.hits_twice)
const SECOND_HIT_DELAY := 0.06
const HIT_SMEAR_EFFECT := preload("res://prefabs/hit_smear_effect.tscn")

var ability: Ability
var phase: Phase
var phase_timer := 0.0
var hit_connected := false
var bonus: ComboBonus
var _damage_dealt := 0
var _hitbox: Hitbox
var _hit_smear: HitSmearEffect

func init(ability_: Ability) -> void:
	ability = ability_

func can_cancel_into(other: Ability) -> bool:
	return e.brain is PlayerBrain or other.roles.has(Ability.Role.COMBO)

func enter(_msg := {}) -> void:
	hit_connected = false
	bonus = e.brain.charged_bonus(ability)
	_damage_dealt = 0
	_hit_smear = null
	e.absolute_velocity = Vector2.ZERO
	_enter_phase(Phase.STARTUP)

func physics_update(delta: float) -> void:
	if phase == Phase.RECOVERY and hit_connected and not e.is_helping:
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
			var startup := maxf(ability.startup.duration * e.entity_config.startup_scale, e.entity_config.min_startup)
			if startup <= 0.0:
				_enter_phase(Phase.ACTIVE)
				return
			_start_timed_phase(ability.startup, startup / e.entity_config.speed_multiplier(), &"", &"active")
		Phase.ACTIVE:
			_spawn_hit_smear()
			_active_entered()
		Phase.RECOVERY:
			e.add_fatigue(ability.fatigue)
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
		# Covers the same share of their body at any size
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
	# An assist is one move, then back to the bench.
	if e.is_helping:
		state_machine.transition_to(e.assist_state, {"leave": true})
		return
	state_machine.transition_to(e.fall_state if e.is_airborne() else e.move_state)

func _spawn_hitbox(config: HitboxConfig) -> void:
	_hitbox = e.spawn_hitbox(config, ability.hit_smear_ramp, ability.attack_type, _power(config.hit), e.entity_config.rank_for(ability))
	_hitbox.hit_connected.connect(_handle_hit_connected)
	if e.brain.hits_twice():
		_hitbox.hit_connected.connect(_queue_second_hit.bind(_hitbox, config.hit, _power(config.hit), bonus, e.move_use))

func _power(hit: HitConfig) -> float:
	var extra := float(e.brain.extra_damage()) / hit.damage if hit.damage > 0 else 0.0
	return e.entity_config.power_of(ability) * (1.0 + extra) * e.brain.damage_scale() * (bonus.damage_scale() if bonus != null else 1.0)

func _queue_second_hit(target: SkirmishEntity, _damage: int, hitbox: Hitbox, hit: HitConfig, power: float, bonus_: ComboBonus, use: int) -> void:
	var offset := hitbox.global_position - target.global_position
	get_tree().create_timer(hit.hitstop + SECOND_HIT_DELAY, true, true).timeout.connect(_second_hit.bind(target, offset, hit, power, bonus_, use))

func _second_hit(target: SkirmishEntity, offset: Vector2, hit: HitConfig, power: float, bonus_: ComboBonus, use: int) -> void:
	var dealt_before := e.entity_config.damage_dealt
	if not target.take_hit(hit, e, ability.attack_type, power, use, true):
		return
	var damage := e.entity_config.damage_dealt - dealt_before
	if damage > 0:
		EffectManager.spawn_hit_spark(target.global_position + offset, target.global_position - e.global_position, ability.hit_smear_ramp)
	if bonus_ != null:
		bonus_.on_hit(e, target, damage, _damage_dealt)
	_damage_dealt += damage

func _handle_hit_connected(target: SkirmishEntity, damage: int) -> void:
	# A move earns its mastery once per use, on its first hit. An assist
	# earns it when it's called (Skirmish.request_assist).
	if not hit_connected and not e.is_helping:
		e.entity_config.add_mastery(Mastery.move_key(ability), Mastery.ATTACK_POINTS)
	var is_first_hit := not hit_connected
	hit_connected = true
	if is_first_hit:
		e.brain.ability_landed(ability)
	if bonus != null:
		if is_first_hit:
			bonus.on_landed(e, target)
		bonus.on_hit(e, target, damage, _damage_dealt)
	_damage_dealt += damage

func _active_entered() -> void:
	pass

func _active_update(_delta: float) -> void:
	pass
