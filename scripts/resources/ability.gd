class_name Ability
extends Resource

enum UserState {GROUNDED, AERIAL, ANYWHERE}
## What kind of attack a move is. NONE doesn't attack at all.
enum AttackType {STRIKE, AERIAL, WALL_SLAM, GRAB, PROJECTILE, NONE}
const GROUNDED_HEIGHT := 40.0

@export var ability_name := ""
@export var attack_type: AttackType = AttackType.STRIKE
## State scene instantiated under the entity's StateMachine at spawn.
@export var state_scene: PackedScene
## Added to the cooldown of its chain (see Chain)
@export var chain_cooldown := 0.0
@export var effects: Array[AbilityEffect] = []
@export var user_state: UserState = UserState.GROUNDED
@export var min_range := 0.0
@export var ability_range := 150.0
@export var hits_grounded := true
@export var hits_aerial := false
@export var anim := ""
@export var startup: PhaseConfig = PhaseConfig.create(0.0)
@export var recovery: PhaseConfig = PhaseConfig.create(0.0)
@export var hit_smear_ramp: GradientTexture1D
@export var hit_smear_texture: Texture2D
@export var hit_smear_flip := false

func get_hit() -> HitConfig:
	return null

static func attack_type_name(type: AttackType) -> String:
	return AttackType.keys()[type].capitalize()

func get_hit_count() -> int:
	return 1

func get_text() -> String:
	return _join(effects.map(func(e: AbilityEffect) -> String: return e.get_text()))

func get_uses_text() -> String:
	return _join(effects.map(func(e: AbilityEffect) -> String: return e.get_uses_text()))

func get_pill_text() -> String:
	return _join(effects.map(func(e: AbilityEffect) -> String: return e.get_pill_text()))

func get_preview_text() -> String:
	return _join(effects.map(func(e: AbilityEffect) -> String: return e.get_preview_text()))

func get_stats_text(stats: MoveStats) -> String:
	return _join(effects.map(func(e: AbilityEffect) -> String: return e.get_stats_text(stats)))

func _join(texts: Array) -> String:
	return "\n".join(texts.filter(func(text: String) -> bool: return text != ""))

## Null if it has none
func get_combo_bonus() -> ComboBonus:
	for effect in effects:
		if effect is ComboBonus:
			return effect
	return null

func chain_damage() -> int:
	return effects.reduce(func(total: int, e: AbilityEffect) -> int: return total + e.chain_damage(), 0)

func neighbor_damage() -> int:
	return effects.reduce(func(total: int, e: AbilityEffect) -> int: return total + e.neighbor_damage(), 0)

## How close and how far the move can be used from, for fighters of
## SkirmishEntity.BODY_SCALE. Projectiles fly the same distance whatever
## their size.
func get_range_band() -> Vector2:
	var band := Vector2(min_range, ability_range)
	return band if self is ProjectileAbility else band * SkirmishEntity.BODY_SCALE

# Determines whether this entity can use an ability, based on their current grounded or aerial state
func can_use_from_state(user: SkirmishEntity) -> bool:
	return user_state != UserState.GROUNDED or not user.is_airborne()

# Determines whether this ability can target the entity, based on the target's grounded or aerial state
func can_target(target: SkirmishEntity) -> bool:
	if target.z >= -GROUNDED_HEIGHT:
		return hits_grounded
	return hits_aerial

# Determines whether the ability is in range
func in_reach(user: SkirmishEntity, target: SkirmishEntity, ignore_min_range := false) -> bool:
	if not can_target(target):
		return false
	var band := get_range_band()
	var gap := absf(target.global_position.x - user.global_position.x)
	return (ignore_min_range or gap >= band.x) and gap <= band.y
