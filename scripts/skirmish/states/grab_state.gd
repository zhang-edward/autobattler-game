class_name GrabState
extends MeleeState

const ANIM_THROW := "male-rig/throw"
const ANIM_IS_GRABBED := "male-rig/is_grabbed"
const HOLD_SECONDS := 0.3
# Recovery left after the throw animation finishes, when combo moves can cancel in
const CANCEL_WINDOW := 0.0
# Where the held fighter sits: X ahead of the grabber's back fist, Y below it
const HOLD_OFFSET := Vector2(20.0, 160.0)

var _target: SkirmishEntity
var _held: SkirmishEntity
var _throw_dir := 1.0
var _hold_left := 0.0
var _release_left := 0.0
var _throwing := false

func enter(msg := {}) -> void:
	_target = msg.get("target")
	_held = null
	super.enter(msg)

func exit() -> void:
	_held = null
	super.exit()

func physics_update(delta: float) -> void:
	if _held == null:
		super.physics_update(delta)
		return
	if not is_instance_valid(_held) or _held.state_machine.state != _held.ragdoll_state:
		_held = null
		_enter_phase(Phase.RECOVERY)
		return
	_hold_in_fist()
	if _throwing:
		_release_left -= delta
		if _release_left <= 0.0:
			_release()
		return
	_hold_left -= delta
	if _hold_left <= 0.0:
		_throwing = true
		e.rig.play_animation(ANIM_THROW)
		_release_left = e.rig.anim_player.get_animation(ANIM_THROW).get_marker_time(&"active")

func _handle_hit_connected() -> void:
	super._handle_hit_connected()
	if not is_instance_valid(_target) or _target.state_machine.state != _target.ragdoll_state:
		return
	_held = _target
	_throwing = false
	_hold_left = HOLD_SECONDS
	_throw_dir = e.facing()
	if e.skirmish != null:
		_throw_dir = signf(e.skirmish.nearest_side_wall_x(_held.global_position.x) - _held.global_position.x)
	_held.rig_wrapper.scale.x = -e.facing()
	_held.rig.play_animation(ANIM_IS_GRABBED)
	_hold_in_fist()

func _hold_in_fist() -> void:
	var fist := e.rig.back_fist.global_position
	var x := fist.x + HOLD_OFFSET.x * e.facing()
	if e.skirmish != null:
		var wall_x := e.skirmish.nearest_side_wall_x(e.global_position.x)
		var inward := signf(e.global_position.x - wall_x)
		var limit := wall_x + inward * Skirmish.SIDE_WALL_THICKNESS
		if (x - limit) * inward < 0.0:
			x = limit
	_held.global_position = Vector2(x, e.global_position.y)
	# Kept off the floor, or the ragdoll lands and gets back up
	_held.z = minf(fist.y - e.global_position.y + HOLD_OFFSET.y, -1.0)
	_held.z_velocity = 0.0
	_held.absolute_velocity = Vector2.ZERO

func _release() -> void:
	if _held == null:
		return
	var hit := melee_ability.hitbox.hit
	var launch_x := hit.launch.x * (SkirmishEntity.LAUNCH_STAT_SCALE + e.entity_config.launch) / SkirmishEntity.LAUNCH_STAT_SCALE
	_held.launch_entity(Vector2(_throw_dir * launch_x, 0.0), hit.launch.y, e)
	_held = null
	_enter_phase(Phase.RECOVERY)

func can_cancel_into(other: Ability) -> bool:
	return not _throw_playing() and super.can_cancel_into(other)

func _throw_playing() -> bool:
	return e.rig.anim_player.is_playing() and e.rig.anim_player.current_animation == ANIM_THROW

# After a grab lands, the throw animation plays through recovery instead of the grab's own
func _start_timed_phase(config: PhaseConfig, duration: float, start_marker: StringName, end_marker: StringName) -> void:
	if phase != Phase.RECOVERY or not hit_connected:
		super._start_timed_phase(config, duration, start_marker, end_marker)
		return
	var anim_player := e.rig.anim_player
	var throw_left := anim_player.current_animation_length - anim_player.current_animation_position if _throw_playing() else 0.0
	print(throw_left)
	phase_timer = throw_left + CANCEL_WINDOW
	_apply_velocity(config.velocity)
