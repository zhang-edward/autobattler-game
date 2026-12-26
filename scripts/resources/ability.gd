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
## For the league. Chains use `chain_cooldown`.
@export var cooldown := 0.0
## Added to the cooldown of its chain (see Chain)
@export var chain_cooldown := 0.0
@export var combo_bonus: ComboBonus
## Added to the user's fatigue once the move is out. Below 0, it takes fatigue away.
@export var fatigue := 0
## How many times the player can use the move in a fight. 0: unlimited.
## After the last use it becomes `turns_into`. If that's empty, it's spent
## and leaves its chain.
@export var uses := 0
@export var turns_into: Ability
## The next attack in the player's chain hits twice if this one lands.
@export var doubles_next := false
## Every use adds this to the damage of every move in its chain for the rest
## of the fight.
@export var chain_damage := 0
## Adds this to every hit of the moves right before and after it in its chain.
@export var neighbor_damage := 0
## Added to every hit while the player's fatigue is full
@export var full_fatigue_damage := 0
## Does twice the damage for every move the player has spent this fight.
@export var doubles_per_spent := false
## When the player is exhausted, they get up at once. That's what counts as
## a use, not attacking with it.
@export var recovers_from_exhaustion := false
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
	if neighbor_damage > 0:
		return "+%d damage per hit to the moves on both sides" % neighbor_damage
	if full_fatigue_damage > 0:
		return "+%d damage while your fatigue is full" % full_fatigue_damage
	if doubles_per_spent:
		return "Doubles its damage for each move you've spent"
	if recovers_from_exhaustion:
		return "When you're exhausted, you get up at once"
	return ""

func get_uses_text() -> String:
	if uses == 0:
		return ""
	if turns_into == null:
		return "Limited %d" % uses
	var names: Array[String] = []
	var next := turns_into
	while next != null:
		names.append(next.ability_name)
		next = next.turns_into
	return ("Turns into %s" if uses == 1 else "After %d uses, turns into %%s" % uses) % ", then ".join(names)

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
	var band := get_range_band()
	var gap := absf(target.global_position.x - user.global_position.x)
	return (ignore_min_range or gap >= band.x) and gap <= band.y
