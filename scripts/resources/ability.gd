class_name Ability
extends Resource

enum Role {OPENER, COMBO}
enum UserState {GROUNDED, AERIAL, ANYWHERE}

const GROUNDED_HEIGHT := 40.0

@export var ability_name := ""
@export var roles: Array[Role] = [Role.OPENER]
## State scene instantiated under the entity's StateMachine at spawn.
@export var state_scene: PackedScene
@export var cooldown := 0.0
@export var user_state: UserState = UserState.GROUNDED
@export var min_range := 0.0
@export var ability_range := 150.0
@export var hits_grounded := true
@export var hits_aerial := false
@export var super_armor := false
@export var anim := ""
@export var startup: PhaseConfig = PhaseConfig.create(0.0)
@export var recovery: PhaseConfig = PhaseConfig.create(0.0)

func get_range_band() -> Vector2:
	return Vector2(min_range, ability_range)

func can_use_from(user: SkirmishEntity) -> bool:
	match user_state:
		UserState.GROUNDED:
			return not user.is_airborne()
		UserState.AERIAL:
			return user.is_airborne()
	return true

func can_target(target: SkirmishEntity) -> bool:
	if target.z >= -GROUNDED_HEIGHT:
		return hits_grounded
	return hits_aerial

func in_reach(user: SkirmishEntity, target: SkirmishEntity) -> bool:
	if not can_target(target):
		return false
	var to_target := target.global_position - user.global_position
	var band := get_range_band()
	var gap := absf(to_target.x)
	return gap >= band.x and gap <= band.y \
			and absf(to_target.y) <= IsometryUtils.Y_AXIS_HIT_RANGE
