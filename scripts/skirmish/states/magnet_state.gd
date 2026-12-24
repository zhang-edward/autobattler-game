class_name MagnetState
extends SkirmishState

const SECONDS := 0.2
const LEAP_HEIGHT := 100.0
const SPEED_LINE_MIN_DISTANCE := 150.0
const SPEED_LINE_AIR_MIN_DISTANCE := 50.0
const SPEED_LINE_BASE_SPEED := 600.0
const SPEED_LINE_MIN_STRETCH := 0.5
const SPEED_LINE_MAX_STRETCH := 1.5

@export var speed_lines: CPUParticles2D

var _ability: Ability
var _target: SkirmishEntity
var _timer := 0.0
var _speed_line_stretch: Array[float] = []

func _ready() -> void:
	speed_lines.scale_curve_x = speed_lines.scale_curve_x.duplicate()
	for i in speed_lines.scale_curve_x.point_count:
		_speed_line_stretch.append(speed_lines.scale_curve_x.get_point_position(i).y)

static func max_travel(user: SkirmishEntity) -> float:
	return CombatStats.LUNGE_SPEED * user.entity_config.move_speed_multiplier() * SECONDS

static func dash_seconds(user: SkirmishEntity) -> float:
	return SECONDS * user.entity_config.dash_time_scale

static func can_reach(user: SkirmishEntity, target: SkirmishEntity, ability: Ability) -> bool:
	if ability.can_use_from_state(user) and ability.in_reach(user, target):
		return true
	if not ability.can_target(target) or user.exhausted_time_left > 0.0:
		return false
	if ability.user_state == Ability.UserState.GROUNDED and user.is_airborne():
		return false
	var offset := travel(user, target, ability)
	if ability.user_state == Ability.UserState.AERIAL and user.z + offset.z >= 0.0:
		return false
	var height := offset.z if predicted_z(target, dash_seconds(user)) < 0.0 else 0.0
	return Vector3(offset.x, offset.y, height).length() <= max_travel(user)

static func predicted_z(target: SkirmishEntity, seconds: float) -> float:
	if target.is_airborne() or target.z_velocity != 0.0:
		return minf(target.z + target.z_velocity * seconds + 0.5 * SkirmishEntity.GRAVITY * seconds * seconds, 0.0)
	return target.z

static func travel(user: SkirmishEntity, target: SkirmishEntity, ability: Ability) -> Vector3:
	var predicted := target.global_position + IsometryUtils.scale_velocity(target.absolute_velocity) * dash_seconds(user)
	var target_z := predicted_z(target, dash_seconds(user))
	var side := signf(user.global_position.x - predicted.x)
	if side == 0.0:
		side = - user.facing()
	var band := ability.get_range_band()
	var gap := clampf(absf(user.global_position.x - predicted.x), band.x, band.y)
	var dz := 0.0
	if ability.user_state == Ability.UserState.AERIAL:
		if target_z < 0.0:
			dz = target_z - user.z
		elif not user.is_airborne():
			dz = - LEAP_HEIGHT
	return Vector3(predicted.x + side * gap - user.global_position.x, predicted.y - user.global_position.y, dz)

func enter(msg := {}) -> void:
	_ability = msg["ability"]
	_target = msg["target"]
	var seconds := dash_seconds(e)
	var offset := travel(e, _target, _ability) if is_instance_valid(_target) else Vector3(0.0, 0.0, - LEAP_HEIGHT)
	e.absolute_velocity = Vector2(offset.x / seconds, offset.y / (seconds * IsometryUtils.DEPTH_SCALE))
	if offset.z != 0.0:
		e.z_velocity = offset.z / seconds - 0.5 * SkirmishEntity.GRAVITY * seconds
	_timer = seconds
	_face_target()
	if -offset.z > Vector2(offset.x, offset.y).length():
		e.rig.play_animation("male-rig/jump")
		_spawn_dash_dust(1.0)
		_spawn_dash_dust(-1.0)
	elif offset.x * e.facing() < 0.0:
		e.rig.play_animation("male-rig/dash_back")
		_spawn_dash_dust(-e.facing())
	else:
		e.rig.play_animation("male-rig/dash_forward")
		_spawn_dash_dust(e.facing())
	var dash_direction := Vector2(offset.x, offset.y + offset.z)
	speed_lines.angle_min = - rad_to_deg(dash_direction.angle())
	speed_lines.angle_max = speed_lines.angle_min
	speed_lines.direction = speed_lines.global_transform.basis_xform_inv(-dash_direction)
	var stretch := clampf(offset.length() / seconds / SPEED_LINE_BASE_SPEED, SPEED_LINE_MIN_STRETCH, SPEED_LINE_MAX_STRETCH)
	for i in _speed_line_stretch.size():
		speed_lines.scale_curve_x.set_point_value(i, _speed_line_stretch[i] * stretch)
	var distance := offset.length()
	if is_instance_valid(_target):
		var to_target := _target.global_position - e.global_position
		distance = Vector3(to_target.x, to_target.y, _target.z - e.z).length()
	var min_distance := SPEED_LINE_AIR_MIN_DISTANCE if e.is_airborne() or offset.z != 0.0 else SPEED_LINE_MIN_DISTANCE
	speed_lines.emitting = distance >= min_distance

func exit() -> void:
	speed_lines.emitting = false

func _spawn_dash_dust(direction: float) -> void:
	if not e.is_airborne():
		EffectManager.spawn_dash_dust(e.global_position, direction)

func physics_update(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	e.absolute_velocity = Vector2.ZERO
	if e.is_airborne():
		e.z_velocity = _target.z_velocity if is_instance_valid(_target) else 0.0
	_face_target()
	var next_state: State = e.ability_to_state.get(_ability)
	if next_state == null or not _ability.can_use_from_state(e):
		if e.is_helping:
			state_machine.transition_to(e.assist_state, {"leave": true})
		else:
			state_machine.transition_to(e.fall_state if e.is_airborne() else e.move_state)
		return
	state_machine.transition_to(next_state, {"target": _target})

func _face_target() -> void:
	if not is_instance_valid(_target):
		return
	var dx := _target.global_position.x - e.global_position.x
	if absf(dx) > 1.0:
		e.rig_wrapper.scale.x = signf(dx)
