class_name Ability
extends Resource

enum Role {OPENER, COMBO}
enum UserState {GROUNDED, AERIAL, ANYWHERE}
## What kind of attack a move is. NONE doesn't attack at all.
enum AttackType {STRIKE, AERIAL, WALL_SLAM, GRAB, PROJECTILE, NONE}
## A hero's type, which decides the moves they can have (see MoveRules).
enum Archetype {AERIAL, WALL_SLAMMER, GRAPPLER, ZONER, COMBO}

const ARCHETYPE_NAMES := {
	Archetype.AERIAL: "Aerialist",
	Archetype.WALL_SLAMMER: "Wall Slammer",
	Archetype.GRAPPLER: "Grappler",
	Archetype.ZONER: "Zoner",
	Archetype.COMBO: "Rushdown",
}

const GROUNDED_HEIGHT := 40.0

@export var ability_name := ""
## What an assist's tooltip says it does. Attacks are described from their
## numbers instead (MoveInfo.for_ability).
@export_multiline var description := ""
@export var attack_type: AttackType = AttackType.STRIKE
## The archetypes that can have this move. Empty: a basic move any hero can
## have.
@export var archetypes: Array[Archetype] = []
@export var roles: Array[Role] = [Role.OPENER]
## State scene instantiated under the entity's StateMachine at spawn.
@export var state_scene: PackedScene
## In the player's chains, the slowest move's is the whole chain's (see Chain).
@export var cooldown := 0.0
@export var combo_bonus: ComboBonus
## Added to the user's fatigue once the move is out. Below 0, it takes fatigue away.
@export var fatigue := 0
## How many times the player can use the move in a fight. 0: unlimited.
## After the last use it exhausts: it becomes `turns_into`, or leaves its
## chain if that's empty.
@export var uses := 0
@export var turns_into: Ability
## The next attack in the player's chain hits twice if this one lands.
@export var doubles_next := false
## Every use adds this to the damage of every move in its chain for the rest
## of the fight.
@export var chain_damage := 0
## Does twice the damage for every move the player has exhausted this fight.
@export var doubles_per_exhaust := false
## When the player's guard would break, their fatigue goes to 0 instead and
## this move exhausts.
@export var prevents_break := false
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

func available_to(archetype: Archetype) -> bool:
	return archetypes.is_empty() or archetypes.has(archetype)

static func archetype_name(archetype: Archetype) -> String:
	return ARCHETYPE_NAMES[archetype]

static func attack_type_name(type: AttackType) -> String:
	return AttackType.keys()[type].capitalize()

func get_hit_count() -> int:
	return 1

## What the move does with the player's chain, apart from its combo bonus.
func get_chain_text() -> String:
	if doubles_next:
		return "Next attack hits twice"
	if chain_damage > 0:
		return "+%d damage to every move in the chain, each time it's used" % chain_damage
	if doubles_per_exhaust:
		return "Doubles its damage each time a move exhausts"
	if prevents_break:
		return "When you would break, clears your fatigue and exhausts"
	return ""

func get_description() -> String:
	var hit := get_hit()
	var keywords := [AttackType.keys()[attack_type].capitalize()]
	keywords.append_array(roles.map(func(r): return Role.keys()[r].capitalize()))
	if user_state == UserState.AERIAL and attack_type != AttackType.AERIAL:
		keywords.append("Used in the air")
	if super_armor:
		keywords.append("Super Armor")
	if hit.kind == HitConfig.Kind.PROJECTILE and attack_type != AttackType.PROJECTILE:
		keywords.append("Ranged")
	var lines: Array[String] = [". ".join(keywords) + "."]
	if get_hit_count() > 1:
		lines.append("Deal %d damage %d times." % [hit.damage, get_hit_count()])
	else:
		lines.append("Deal %d damage." % hit.damage)
	if hits_aerial and not hits_grounded:
		lines.append("Only hits airborne targets.")
	elif hits_aerial:
		lines.append("Also hits airborne targets.")
	if hit.knocks_down:
		lines.append("Knocks down.")
	return "\n".join(lines)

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
	var to_target := target.global_position - user.global_position
	var band := get_range_band()
	var gap := absf(to_target.x)
	return (ignore_min_range or gap >= band.x) and gap <= band.y \
			and absf(to_target.y) <= IsometryUtils.Y_AXIS_HIT_RANGE
