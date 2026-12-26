class_name BrainState
extends State

const FACING_DEADZONE := 8.0

@onready var brain: AIBrain = entity as AIBrain

# Called by AIBrain in place of physics_update, so the intent is made on the entity's own tick.
func get_intent(_delta: float) -> Intent:
	return null

func _target_is_open(target: SkirmishEntity) -> bool:
	if not _target_is_hittable(target):
		return false
	# Exhausted, or their team's guard is broken: every hit lands
	if not target.can_block():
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

func _facing(to_target: Vector2) -> float:
	if absf(to_target.x) < FACING_DEADZONE:
		return brain.entity.facing()
	return signf(to_target.x)

func _movement(direction: Vector2, facing: float) -> Intent:
	var intent := Intent.new()
	intent.direction = direction
	intent.facing = facing
	return intent

func _action(ability: Ability, facing: float) -> Intent:
	var intent := Intent.new()
	intent.facing = facing
	intent.ability = ability
	return intent
