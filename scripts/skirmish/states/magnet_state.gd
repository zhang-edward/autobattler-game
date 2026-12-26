class_name MagnetState
extends SkirmishState

const SECONDS := 0.2
const LEAP_HEIGHT := 100.0
# TUNE: how far past a move's min range the player dashes back
const DASH_BACK_MARGIN := 10.0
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
	if ability.user_state == Ability.UserState.AERIAL and user.z + offset.y >= 0.0:
		return false
	var height := offset.y if predicted_z(target, dash_seconds(user)) < 0.0 else 0.0
	return Vector2(offset.x, height).length() <= max_travel(user)

static func predicted_z(target: SkirmishEntity, seconds: float) -> float:
	if target.is_airborne() or target.z_velocity != 0.0:
		return minf(target.z + target.z_velocity * seconds + 0.5 * SkirmishEntity.GRAVITY * seconds * seconds, 0.0)
	return target.z

# Along the floor, and up
static func travel(user: SkirmishEntity, target: SkirmishEntity, ability: Ability) -> Vector2:
	var predicted_x := target.global_position.x + target.absolute_velocity.x * dash_seconds(user)
	var target_z := predicted_z(target, dash_seconds(user))
	var side := signf(user.global_position.x - predicted_x)
	if side == 0.0:
		side = - user.facing()
	var band := ability.get_range_band()
	var distance := absf(user.global_position.x - predicted_x)
	var gap := clampf(distance, band.x, band.y)
	if distance < band.x and user.brain is PlayerBrain:
		gap = minf(band.x + DASH_BACK_MARGIN, band.y)
		# No room behind them, so past the target to the other side
		if user.test_move(user.global_transform, Vector2(predicted_x + side * gap - user.global_position.x, 0.0)):
			side = -side
	var dz := 0.0
	if ability.user_state == Ability.UserState.AERIAL:
		if target_z < 0.0:
			dz = target_z - user.z
		elif not user.is_airborne():
			dz = - LEAP_HEIGHT
	return Vector2(predicted_x + side * gap - user.global_position.x, dz)

func enter(msg := {}) -> void:
	_ability = msg["ability"]
	_target = msg["target"]
	var seconds := dash_seconds(e)
	var offset := travel(e, _target, _ability) if is_instance_valid(_target) else Vector2(0.0, - LEAP_HEIGHT)
	e.absolute_velocity = Vector2(offset.x / seconds, 0.0)
	if offset.y != 0.0:
		e.z_velocity = offset.y / seconds - 0.5 * SkirmishEntity.GRAVITY * seconds
	_timer = seconds
	_face_target()
	if -offset.y > absf(offset.x):
		e.rig.play_animation("male-rig/jump")
		_spawn_dash_dust(1.0)
		_spawn_dash_dust(-1.0)
	elif offset.x * e.facing() < 0.0:
		e.rig.play_animation("male-rig/dash_back")
		_spawn_dash_dust(-e.facing())
	else:
		e.rig.play_animation("male-rig/dash_forward")
		_spawn_dash_dust(e.facing())
	speed_lines.angle_min = - rad_to_deg(offset.angle())
	speed_lines.angle_max = speed_lines.angle_min
	speed_lines.direction = speed_lines.global_transform.basis_xform_inv(-offset)
	var stretch := clampf(offset.length() / seconds / SPEED_LINE_BASE_SPEED, SPEED_LINE_MIN_STRETCH, SPEED_LINE_MAX_STRETCH)
	for i in _speed_line_stretch.size():
		speed_lines.scale_curve_x.set_point_value(i, _speed_line_stretch[i] * stretch)
	var distance := offset.length()
	if is_instance_valid(_target):
		distance = Vector2(_target.global_position.x - e.global_position.x, _target.z - e.z).length()
	var min_distance := SPEED_LINE_AIR_MIN_DISTANCE if e.is_airborne() or offset.y != 0.0 else SPEED_LINE_MIN_DISTANCE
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
