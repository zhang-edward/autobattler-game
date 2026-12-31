class_name Ability
extends Resource

enum UserState {GROUNDED, AERIAL, ANYWHERE}
## Who a move can hit: anyone on the ground, in the air, or knocked down
enum Type {GROUNDED = 1, AERIAL = 2, DOWNED = 4}
enum Rarity {COMMON, UNCOMMON, RARE}
const GROUNDED_HEIGHT := 40.0

@export var ability_name := ""
## How often it's offered as a reward (Run.RARITY_ODDS)
@export var rarity: Rarity = Rarity.COMMON
## A move can have several. None: it's passive, and doesn't attack.
@export_flags("Grounded:1", "Aerial:2", "Downed:4") var types: int = Type.GROUNDED
@export var state_scene: PackedScene
@export var chain_cooldown := 0.0
@export var effects: Array[AbilityEffect] = []
@export var user_state: UserState = UserState.GROUNDED
@export var min_range := 0.0
@export var ability_range := 150.0
@export var anim := ""
@export var startup: PhaseConfig = PhaseConfig.create(0.0)
@export var recovery: PhaseConfig = PhaseConfig.create(0.0)
@export var hit_smear_ramp: GradientTexture1D
@export var hit_smear_texture: Texture2D
@export var hit_smear_flip := false
## Null: it can't be upgraded
@export var upgrade: MoveUpgrade
@export_storage var is_upgraded := false

func get_hit() -> HitConfig:
	return null

## Every different one it has
func get_hits() -> Array[HitConfig]:
	var hits: Array[HitConfig] = []
	if get_hit() != null:
		hits.append(get_hit())
	return hits

func can_upgrade() -> bool:
	return upgrade != null and not is_upgraded

## A copy with the upgrade. Copies share their hits and effects, so this one gets its own.
func upgraded() -> Ability:
	var copy := duplicate_deep() as Ability
	if not can_upgrade():
		return copy
	copy.is_upgraded = true
	copy.ability_name += "+"
	upgrade.apply(copy)
	for effect in copy.effects:
		effect.on_upgraded()
	return copy

func hits(type: Type) -> bool:
	return (types & type) != 0

func is_passive() -> bool:
	return types == 0

static func types_name(types_: int) -> String:
	var names: Array[String] = []
	for key: String in Type:
		if (types_ & int(Type[key])) != 0:
			names.append(key.capitalize())
	return "Passive" if names.is_empty() else " + ".join(names)

func get_hit_count() -> int:
	return 1

func get_text() -> String:
	var texts := effects.map(func(e: AbilityEffect) -> String: return e.get_text())
	if get_hit() != null and get_hit().ignores_block:
		texts.append("Can't be blocked")
	if hits(Type.AERIAL):
		texts.append("%s× damage vs airborne" % String.num(SkirmishEntity.AIRBORNE_AERIAL_DAMAGE_SCALE))
	return _join(texts)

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

func next_damage() -> int:
	return effects.reduce(func(total: int, e: AbilityEffect) -> int: return total + e.next_damage(), 0)

## Reach is for fighters of BODY_SCALE. Projectiles fly the same distance at any size.
func get_range_band() -> Vector2:
	var band := Vector2(min_range, ability_range)
	return band if self is ProjectileAbility else band * SkirmishEntity.BODY_SCALE

func can_use_from_state(user: SkirmishEntity) -> bool:
	return user_state != UserState.GROUNDED or not user.is_airborne()

func can_target(target: SkirmishEntity) -> bool:
	if target.is_knocked_down():
		return hits(Type.DOWNED)
	if target.is_knocked_airborne():
		return hits(Type.AERIAL)
	if target.z >= -GROUNDED_HEIGHT:
		return hits(Type.GROUNDED)
	return hits(Type.AERIAL)

func in_reach(user: SkirmishEntity, target: SkirmishEntity, ignore_min_range := false) -> bool:
	if not can_target(target):
		return false
	var band := get_range_band()
	var gap := absf(target.global_position.x - user.global_position.x)
	return (ignore_min_range or gap >= band.x) and gap <= band.y
