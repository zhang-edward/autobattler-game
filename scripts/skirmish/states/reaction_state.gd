class_name ReactionState
extends SkirmishState

## A benched hero's reaction (see ReactionAbility): dashes in, answers, then
## dashes back to the bench. Can't be hit or targeted throughout. Added in
## code, like SuperState.

const DASH_IN_SECONDS := 0.12
const ANSWER_SECONDS := 0.4
const DASH_OUT_SECONDS := 0.3
const DASH_DISTANCE := 120.0
## How far the reacting hero stands from the teammate, toward the threat.
const STAND_OFF := 80.0 * SkirmishEntity.BODY_SCALE

enum Phase {DASH_IN, ANSWER, DASH_OUT}

var _reaction: ReactionAbility
var _target: SkirmishEntity
var _phase := Phase.DASH_IN
var _t := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO


## msg: {reaction, ally, target, toward}. `target` is who the answer hits.
## `toward` is the side of the ally the threat or target is on (-1 or 1).
func enter(msg := {}) -> void:
	_reaction = msg["reaction"]
	_target = msg.get("target")
	var ally: SkirmishEntity = msg["ally"]
	var toward: float = msg.get("toward", 0.0)
	if toward == 0.0:
		toward = ally.facing()
	_to = _clamped(ally.position + Vector2(toward * STAND_OFF, 0.0))
	_from = _clamped(_to - Vector2(toward * DASH_DISTANCE, 0.0))
	# An answer that hits comes in right next to the attacker, on the
	# teammate's side, so it lands where it's thrown (a Wall Return's
	# attacker is often across the arena).
	if _reaction.answer != ReactionAbility.Answer.REFLECT and is_instance_valid(_target):
		var side := signf(ally.position.x - _target.position.x)
		if side == 0.0:
			side = -toward
		_to = _clamped(_target.position + Vector2(side * STAND_OFF, 0.0))
		_from = _clamped(_to + Vector2(side * DASH_DISTANCE, 0.0))
		toward = -side
	e.is_helping = true
	e.position = _from
	e.z = 0.0
	e.z_velocity = 0.0
	e.absolute_velocity = Vector2.ZERO
	e.modulate.a = 0.0
	e.rig_wrapper.scale.x = toward
	e.hurtbox.set_deferred("monitorable", false)
	e.hurtbox.set_deferred("monitoring", false)
	e.rig.play_animation("male-rig/dash_forward")
	_phase = Phase.DASH_IN
	_t = 0.0


func physics_update(delta: float) -> void:
	_t += delta
	match _phase:
		Phase.DASH_IN:
			var k := clampf(_t / DASH_IN_SECONDS, 0.0, 1.0)
			e.position = _from.lerp(_to, k)
			e.modulate.a = k
			if k >= 1.0:
				_answer()
				_phase = Phase.ANSWER
				_t = 0.0
		Phase.ANSWER:
			if _t >= ANSWER_SECONDS:
				_from = e.position
				_to = _clamped(_from - Vector2(e.facing() * DASH_DISTANCE, 0.0))
				e.rig.play_animation("male-rig/dash_back")
				_phase = Phase.DASH_OUT
				_t = 0.0
		Phase.DASH_OUT:
			var k := clampf(_t / DASH_OUT_SECONDS, 0.0, 1.0)
			e.position = _from.lerp(_to, k)
			e.modulate.a = 1.0 - k
			if k >= 1.0:
				e.position = Skirmish.bench_for(e.side)
				e.is_helping = false
				e.set_active(false)


func exit() -> void:
	e.modulate.a = 1.0


func _answer() -> void:
	e.rig.play_animation(_reaction.animation)
	if _reaction.answer == ReactionAbility.Answer.REFLECT or _reaction.hit == null:
		return
	if not is_instance_valid(_target) or _target.is_dead or not _target.is_active:
		return
	var hit := _reaction.hit.duplicate() as HitConfig
	hit.kind = HitConfig.Kind.SUPER
	if not _target.take_hit(hit, e, -1, e.entity_config.reaction_power()):
		return
	ScreenShake.shake_horizontal(12, 0.1, 12)
	if _reaction.answer == ReactionAbility.Answer.STUN and _target.state_machine.state != _target.ragdoll_state \
			and not _target.is_dead:
		var dir := Vector2(signf(_target.position.x - e.position.x), 0.0)
		_target.state_machine.transition_to(_target.hurt_state, {"dir": dir, "hitstun": hit.hitstun, "pushback": hit.pushback})


func _clamped(pos: Vector2) -> Vector2:
	return e.skirmish.clamp_to_arena(pos) if e.skirmish != null else pos
