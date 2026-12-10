class_name Ability
extends Resource

## COUNTER: can be used out of a block, cutting the block short.
## FINISHER: follows up a hit like COMBO, but nothing can cancel out of it.
enum Role {OPENER, COMBO, COUNTER, FINISHER}
enum UserState {GROUNDED, AERIAL, ANYWHERE}

const GROUNDED_HEIGHT := 40.0

@export var ability_name := ""
@export var roles: Array[Role] = [Role.OPENER]
## The learn sets this move is in. Empty: a basic move any hero can learn.
@export var archetypes: Array[EntityConfig.EntityPowerType] = []
## The move can only be used once the target has taken this many hits in the current combo.
@export var min_combo_hits := 0
## Adds this many full segments to the user's team pressure bar when the move starts.
## The move can't be used unless they fit without going over the max.
@export var overload := 0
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
@export var hit_smear_ramp: GradientTexture1D
@export var hit_smear_texture: Texture2D
@export var hit_smear_flip := false

func get_hit() -> HitConfig:
	return null

func get_hit_count() -> int:
	return 1

func get_description() -> String:
	var hit := get_hit()
	var keywords := roles.map(func(r): return Role.keys()[r].capitalize())
	if user_state == UserState.AERIAL:
		keywords.append("Aerial")
	if super_armor:
		keywords.append("Super Armor")
	if hit.kind == HitConfig.Kind.PROJECTILE:
		keywords.append("Ranged")
	if overload > 0:
		keywords.append("Overload %d" % overload)
	var lines: Array[String] = [". ".join(keywords) + "."]
	if min_combo_hits > 0:
		lines.append("Only at %d+ combo hits." % min_combo_hits)
	if get_hit_count() > 1:
		lines.append("Deal %d damage %d times." % [hit.damage, get_hit_count()])
	else:
		lines.append("Deal %d damage." % hit.damage)
	if hit.damage_per_combo_hit > 0:
		lines.append("+%d damage per combo hit." % hit.damage_per_combo_hit)
	if hit.damage_vs_broken > 0:
		lines.append("+%d damage during a Pressure Break." % hit.damage_vs_broken)
	if hit.pressure_scale != 1.0:
		lines.append("Blocked: fills %s× pressure." % String.num(hit.pressure_scale))
	if hit.consumes != null:
		lines.append("Use up all %s. Each stack adds launch." % hit.consumes.status_name)
	if hits_aerial and not hits_grounded:
		lines.append("Only hits airborne targets.")
	elif hits_aerial:
		lines.append("Also hits airborne targets.")
	if hit.is_launcher:
		lines.append("Launch.")
	if hit.status != null:
		lines.append("Apply %d %s." % [hit.status_stacks, hit.status.status_name])
		lines.append("")
		lines.append(hit.status.get_description())
	return "\n".join(lines)

func learnable_by(archetype: EntityConfig.EntityPowerType) -> bool:
	return archetypes.is_empty() or archetypes.has(archetype)

func get_range_band() -> Vector2:
	return Vector2(min_range, ability_range)

# Determines whether this entity can use an ability, based on their current grounded or aerial state
func can_use_from_state(user: SkirmishEntity) -> bool:
	match user_state:
		UserState.GROUNDED:
			return not user.is_airborne()
		UserState.AERIAL:
			return user.is_airborne()
	return true

func meets_condition(user: SkirmishEntity, target: SkirmishEntity) -> bool:
	if overload > 0 and user.skirmish != null:
		var bar := user.skirmish.pressure_bar_for(user.side)
		if bar != null and not bar.has_room(overload):
			return false
	return target.combo_hits >= min_combo_hits

# Determines whether this ability can target the entity, based on the target's grounded or aerial state
func can_target(target: SkirmishEntity) -> bool:
	if target.z >= -GROUNDED_HEIGHT:
		return hits_grounded
	return hits_aerial

# Determines whether the ability is in range
func in_reach(user: SkirmishEntity, target: SkirmishEntity) -> bool:
	if not can_target(target):
		return false
	var to_target := target.global_position - user.global_position
	var band := get_range_band()
	var gap := absf(to_target.x)
	return gap >= band.x and gap <= band.y \
			and absf(to_target.y) <= IsometryUtils.Y_AXIS_HIT_RANGE
