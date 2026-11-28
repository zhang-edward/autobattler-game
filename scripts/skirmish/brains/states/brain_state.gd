class_name BrainState
extends State

const Y_TOLERANCE := 0.2
const DASH_MIN_DISTANCE := 150.0
const FACING_DEADZONE := 8.0
const Y_ALIGN_STOP := 3.0

@onready var brain: AIBrain = entity as AIBrain

var _aligning_y := false

# Called by AIBrain in place of physics_update, so the intent is made on the entity's own tick.
func get_intent(_delta: float) -> Intent:
	return null

func _target_is_open(target: SkirmishEntity) -> bool:
	if not _target_is_hittable(target):
		return false
	if target.exhausted_time_left > 0.0:
		return true
	var target_state := target.state_machine.state
	# Target is hurt
	if target_state == target.hurt_state:
		return true
	# Target is ragdolled (but not in "recovering", when they're invulnerable)
	if target_state == target.ragdoll_state:
		return target.ragdoll_state.phase != RagdollState.Phase.RECOVERING
	# Target is still recovering from last attack
	var ability_state := target_state as AbilityState
	return ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY

func _target_is_hittable(target: SkirmishEntity) -> bool:
	return target.hurtbox.monitorable

func _target_is_attacking(target: SkirmishEntity) -> bool:
	var target_mode := (target.brain as AIBrain).state_machine.state
	return target_mode is AttackBrainState or target_mode is FollowUpBrainState

func _facing(to_target: Vector2) -> float:
	if absf(to_target.x) < FACING_DEADZONE:
		return brain.entity.facing()
	return signf(to_target.x)

func _y_direction(to_target: Vector2) -> Vector2:
	# Line up on the target's row, since hits only land within Y_AXIS_HIT_RANGE
	var gap := absf(to_target.y)
	if gap > IsometryUtils.Y_AXIS_HIT_RANGE * Y_TOLERANCE:
		_aligning_y = true
	elif gap < Y_ALIGN_STOP:
		_aligning_y = false
	if _aligning_y:
		return Vector2(0.0, signf(to_target.y))
	return Vector2.ZERO

func _movement(direction: Vector2, facing: float, dash := 0.0) -> Intent:
	var intent := Intent.new()
	intent.direction = direction
	intent.facing = facing
	intent.dash = dash
	return intent

func _action(ability: Ability, facing: float) -> Intent:
	var intent := Intent.new()
	intent.facing = facing
	intent.ability = ability
	return intent
