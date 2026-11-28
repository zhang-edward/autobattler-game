class_name MagnetState
extends SkirmishState

const SECONDS := 0.2
const BASE_SPEED := 400.0
const SPEED_PER_AGILITY := 50.0

var _ability: Ability
var _target: SkirmishEntity
var _timer := 0.0

static func max_travel(user: SkirmishEntity) -> float:
	return (BASE_SPEED + SPEED_PER_AGILITY * user.entity_config.agility) * SECONDS

static func travel(user: SkirmishEntity, target: SkirmishEntity, ability: Ability) -> Vector3:
	var predicted := target.global_position + IsometryUtils.scale_velocity(target.absolute_velocity) * SECONDS
	var predicted_z := target.z
	if target.is_airborne() or target.z_velocity != 0.0:
		predicted_z = minf(target.z + target.z_velocity * SECONDS + 0.5 * SkirmishEntity.GRAVITY * SECONDS * SECONDS, 0.0)
	var side := signf(user.global_position.x - predicted.x)
	if side == 0.0:
		side = - user.facing()
	var gap := clampf(absf(user.global_position.x - predicted.x), ability.min_range, ability.ability_range)
	var dz := 0.0
	if ability.user_state == Ability.UserState.AERIAL and predicted_z < 0.0:
		dz = predicted_z - user.z
	return Vector3(predicted.x + side * gap - user.global_position.x, predicted.y - user.global_position.y, dz)

func enter(msg := {}) -> void:
	_ability = msg["ability"]
	_target = msg["target"]
	var offset := travel(e, _target, _ability)
	e.absolute_velocity = Vector2(offset.x / SECONDS, offset.y / (SECONDS * IsometryUtils.DEPTH_SCALE))
	if offset.z != 0.0:
		e.z_velocity = offset.z / SECONDS - 0.5 * SkirmishEntity.GRAVITY * SECONDS
	_timer = SECONDS
	_face_target()
	e.rig.play_animation("male-rig/dash_forward")

func physics_update(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	e.absolute_velocity = Vector2.ZERO
	if e.is_airborne() and is_instance_valid(_target):
		e.z_velocity = _target.z_velocity
	_face_target()
	var next_state: State = e.ability_to_state.get(_ability)
	if next_state == null or not _ability.can_use_from(e):
		state_machine.transition_to(e.fall_state if e.is_airborne() else e.move_state)
		return
	state_machine.transition_to(next_state)

func _face_target() -> void:
	if not is_instance_valid(_target):
		return
	var dx := _target.global_position.x - e.global_position.x
	if absf(dx) > 1.0:
		e.rig_wrapper.scale.x = signf(dx)
