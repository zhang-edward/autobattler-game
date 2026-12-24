class_name AssistState
extends SkirmishState

## A benched hero's assist, called by the player (or the AI): dashes in
## within reach of the opponent, does their assist move (see
## Hero.assist_move), then dashes back to the bench. Can't be hit or targeted
## throughout. The move itself plays in its own AbilityState, which comes
## back here (leave) when it ends. A BoostAssist plays here instead: they
## dash in behind their lead and heal or boost them. Added in code, like
## SuperState.

const DASH_IN_SECONDS := 0.12
const BOOST_SECONDS := 0.4
const DASH_OUT_SECONDS := 0.3
const DASH_DISTANCE := 120.0
## How far behind the lead a hero stands to boost them.
const BOOST_STAND_OFF := 80.0 * SkirmishEntity.BODY_SCALE

enum Phase {DASH_IN, BOOST, DASH_OUT}

var _target: SkirmishEntity
var _phase := Phase.DASH_IN
var _t := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _from_z := 0.0


## msg: {target} to come in, or {leave = true} to go back to the bench.
func enter(msg := {}) -> void:
	_t = 0.0
	if msg.get("leave", false):
		_from = e.position
		_from_z = e.z
		_to = _clamped(_from - Vector2(e.facing() * DASH_DISTANCE, 0.0))
		e.absolute_velocity = Vector2.ZERO
		e.z_velocity = 0.0
		e.rig.play_animation("male-rig/dash_back")
		_phase = Phase.DASH_OUT
		return
	_target = msg["target"]
	var ability := e.entity_config.assist_move
	e.is_helping = true
	e.hurtbox.set_deferred("monitorable", false)
	e.hurtbox.set_deferred("monitoring", false)
	var side := signf(e.skirmish.active_for(e.side).position.x - _target.position.x) if e.skirmish != null else -1.0
	if side == 0.0:
		side = -1.0
	if ability is BoostAssist and e.skirmish != null:
		_to = _clamped(e.skirmish.active_for(e.side).position + Vector2(side * BOOST_STAND_OFF, 0.0))
		_from = _clamped(_to + Vector2(side * DASH_DISTANCE, 0.0))
	else:
		var band := ability.get_range_band()
		_to = _clamped(_target.position + Vector2(side * clampf(band.y * 0.8, band.x, band.y), 0.0))
		_from = _clamped(_target.position + Vector2(side * (band.y + DASH_DISTANCE), 0.0))
	e.position = _from
	e.z = 0.0
	e.z_velocity = 0.0
	e.absolute_velocity = Vector2.ZERO
	e.modulate.a = 0.0
	e.rig_wrapper.scale.x = -side
	e.rig.play_animation("male-rig/dash_forward")
	_phase = Phase.DASH_IN


func physics_update(delta: float) -> void:
	_t += delta
	match _phase:
		Phase.DASH_IN:
			var k := clampf(_t / DASH_IN_SECONDS, 0.0, 1.0)
			e.position = _from.lerp(_to, k)
			e.modulate.a = k
			if k < 1.0:
				return
			e.modulate.a = 1.0
			if e.entity_config.assist_move is BoostAssist:
				_boost(e.entity_config.assist_move as BoostAssist)
				return
			# The move always comes out, even if the target is out of reach.
			var move_state: State = e.ability_to_state.get(e.entity_config.assist_move)
			if move_state != null:
				state_machine.transition_to(move_state, {"target": _target if is_instance_valid(_target) else null})
				return
			enter({"leave": true})
		Phase.BOOST:
			if _t >= BOOST_SECONDS:
				enter({"leave": true})
		Phase.DASH_OUT:
			var k := clampf(_t / DASH_OUT_SECONDS, 0.0, 1.0)
			e.position = _from.lerp(_to, k)
			e.z = lerpf(_from_z, 0.0, k)
			e.modulate.a = 1.0 - k
			if k >= 1.0:
				e.position = Skirmish.bench_for(e.side)
				e.z = 0.0
				e.is_helping = false
				e.set_active(false)


func exit() -> void:
	e.modulate.a = 1.0


func _boost(assist: BoostAssist) -> void:
	_phase = Phase.BOOST
	_t = 0.0
	e.rig.play_animation(assist.anim)
	apply_boost(assist)


## Heals, refreshes or boosts the lead. Skirmish.request_assist calls it
## straight from the bench: boost assists don't come onto the field.
func apply_boost(assist: BoostAssist) -> void:
	if e.skirmish == null or e.skirmish.is_finished():
		return
	if assist.heal > 0.0:
		e.skirmish.heal_team(e, roundi(e.skirmish.health_for(e.side).max_value * assist.heal_share(e.entity_config)))
	var lead := e.skirmish.active_for(e.side)
	if assist.refresh:
		lead.refresh_moves(e.entity_config)
		e.skirmish.show_refresh(lead)
	assist.boost(lead.entity_config, e.entity_config)


func _clamped(pos: Vector2) -> Vector2:
	return e.skirmish.clamp_to_arena(pos) if e.skirmish != null else pos
