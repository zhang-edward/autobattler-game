class_name MoveInfo
extends RefCounted

## What the UI says about a hero's moves: the name, a muted line under it,
## a description and the move's power at this hero's ranks. Movesets list
## attacks, then the super, the assist and the reaction, which get a tag.

enum Kind { ATTACK, SUPER, ASSIST, REACTION }

## A strike that moves the hero at least this fast is described as a lunge
## (or a step back, if it moves them backwards).
const LUNGE_SPEED := 200.0

const SUPER_DESCRIPTIONS := {
	Hero.PowerType.ELEMENTAL: "A huge, fast energy beam that launches.",
	Hero.PowerType.PHYSICAL: "A lunging rush that launches on contact.",
	Hero.PowerType.PSYCHIC: "Heals the team and blasts the opponent from anywhere.",
	Hero.PowerType.TRANSFORMATION: "Hits twice as hard, moves and attacks faster, takes less damage and can't be staggered for a while.",
}

var kind: Kind
var move_name := ""
## Mastery (Mastery). Shown after the name from mastery 2.
var rank := Mastery.MIN_RANK
## The move's rank key (Mastery).
var key := ""
## What mastery 4 adds to the attack, once it has it (Mastery.rank_iv_text).
var rank_iv := ""
## Under the name: an attack's roles ("Opener · Combo"), a reaction's trigger.
var subline := ""
var description := ""
## e.g. "21 dmg", "6 × 5 dmg", "Heals 15".
var power := ""
## Seconds before an assist or reaction is ready again. 0 for other moves.
var cooldown := 0.0


## The name with its mastery, e.g. "Big Punch M2".
func display_name() -> String:
	return Mastery.label(move_name, rank)


## A shorter power for tight spaces (match preview rows): just the headline
## numbers, e.g. "+100% dmg · +50% speed · 8s" instead of the full Power Up
## line.
func short_power() -> String:
	if kind == Kind.SUPER and move_name == Hero.SUPER_NAMES[Hero.PowerType.TRANSFORMATION]:
		return "+%d%% dmg · +%d%% speed · %ds" % [roundi((SuperState.POWER_UP_DAMAGE - 1.0) * 100),
			roundi((SuperState.POWER_UP_SPEED - 1.0) * 100), roundi(SuperState.POWER_UP_SECONDS * Mastery.super_effect_scale(rank))]
	return power


## The tag's text, or "" for an attack with no tag.
func tag() -> String:
	match kind:
		Kind.SUPER:
			return "SUPER"
		Kind.ASSIST:
			return "ASSIST"
		Kind.REACTION:
			return "REACTION"
	return ""


func tag_color() -> Color:
	match kind:
		Kind.SUPER:
			return UIStyle.GOLD
		Kind.REACTION:
			return UIStyle.PLAYER
	return UIStyle.EXP


## A hero's full moveset: attacks, then super, assist and reaction.
static func moveset(hero: Hero) -> Array[MoveInfo]:
	var config := EntityConfig.from_hero(hero)
	var result: Array[MoveInfo] = []
	for ability in hero.moves:
		if ability != null:
			result.append(for_ability(ability, config))
	result.append(for_super(hero, config))
	if hero.assist_move != null:
		result.append(for_assist(hero.assist_move, config))
	if hero.reaction != null:
		result.append(for_reaction(hero.reaction, config))
	return result


static func for_ability(ability: Ability, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.move_name = ability.ability_name
	var role := role_text(ability)
	var hit := ability.get_hit()
	info.kind = Kind.ATTACK
	info.key = Mastery.move_key(ability)
	info.rank = config.rank_for(ability) if config != null else Mastery.MIN_RANK
	var scale := Mastery.damage_scale(info.rank)
	info.subline = roles_text(ability)
	if ability is RapidJabAbility:
		info.description = "%s flurry of %d quick jabs. Once the first lands, the rest follow." % [role, ability.get_hit_count()]
		if hit != null:
			info.power = "%d × %d dmg" % [ability.get_hit_count(), _hit_damage(hit, config, scale)]
	elif ability is ProjectileAbility:
		info.description = "%s projectile." % role
		info.power = _damage_text(hit, config, scale)
	else:
		info.description = "%s %s." % [role, type_noun(ability)]
		if ability is MeleeAbility:
			var push := (ability as MeleeAbility).velocity.x
			if push >= LUNGE_SPEED:
				info.description += " Lunges forward to close the gap."
			elif push <= -LUNGE_SPEED:
				info.description += " Steps back while striking."
		if hit != null and hit.knockdown_chance > 0.0:
			info.description += " %d%% chance to knock the opponent down." % roundi(hit.knockdown_chance * 100.0)
		info.power = _damage_text(hit, config, scale)
	if ability.super_armor:
		info.description += " Can't be interrupted."
	if info.rank >= Mastery.MAX_RANK:
		info.rank_iv = Mastery.rank_iv_text(ability.attack_type)
		info.description += " Mastery 4: %s%s." % [info.rank_iv.left(1).to_lower(), info.rank_iv.substr(1)]
	return info


## What the move is, by attack type: "strike", "wall slam", "grab"...
## Aerial moves used from the ground read "aerial strike" (moves used in the
## air already say "Aerial" in role_text).
static func type_noun(ability: Ability) -> String:
	match ability.attack_type:
		Ability.AttackType.AERIAL:
			return "strike" if ability.user_state == Ability.UserState.AERIAL else "aerial strike"
		Ability.AttackType.WALL_SLAM:
			return "wall slam"
		Ability.AttackType.GRAB:
			return "grab"
		Ability.AttackType.PROJECTILE:
			return "projectile"
	return "strike"


## "Opener", "Combo" or "Opener · Combo".
static func roles_text(ability: Ability) -> String:
	var roles: Array[String] = []
	if ability.roles.has(Ability.Role.OPENER):
		roles.append("Opener")
	if ability.roles.has(Ability.Role.COMBO):
		roles.append("Combo")
	return " · ".join(roles)


## "Opener", "Combo" or "Opener or combo", with "Aerial" in front for moves
## used in the air. Openers start an attack; combos only follow up a hit.
static func role_text(ability: Ability) -> String:
	var opener := ability.roles.has(Ability.Role.OPENER)
	var combo := ability.roles.has(Ability.Role.COMBO)
	var text := "Opener or combo" if opener and combo else ("Combo" if combo else "Opener")
	if ability.user_state == Ability.UserState.AERIAL:
		text = "Aerial " + text.to_lower()
	return text


static func for_super(hero: Hero, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.SUPER
	info.move_name = hero.super_name()
	info.key = Mastery.SUPER
	info.rank = config.rank_of(Mastery.SUPER)
	var scale := config.super_power()
	info.description = SUPER_DESCRIPTIONS[hero.power_type] + " Uses a full super meter."
	match hero.power_type:
		Hero.PowerType.ELEMENTAL:
			info.power = "%d dmg" % _super_damage(SuperState.NOVA_BEAM_DAMAGE, config, scale)
		Hero.PowerType.PHYSICAL:
			info.power = "%d dmg" % _super_damage(SuperState.RUSH_DAMAGE, config, scale)
		Hero.PowerType.PSYCHIC:
			info.power = "%d dmg · heals %d%%" % [_super_damage(SuperState.MIND_SURGE_DAMAGE, config, scale), roundi(SuperState.MIND_SURGE_HEAL * config.super_effect() * 100)]
		Hero.PowerType.TRANSFORMATION:
			info.power = "%ds of +%d%% dmg, +%d%% speed, −%d%% dmg taken" % [
				roundi(SuperState.POWER_UP_SECONDS * config.super_effect()), roundi((SuperState.POWER_UP_DAMAGE - 1.0) * 100),
				roundi((SuperState.POWER_UP_SPEED - 1.0) * 100), roundi((1.0 - SuperState.POWER_UP_DAMAGE_TAKEN) * 100)]
	return info


static func for_assist(ability: Ability, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.ASSIST
	info.move_name = ability.ability_name
	info.description = ability.description
	if config == null:
		info.power = (ability as BoostAssist).power_text() if ability is BoostAssist else _damage_text(ability.get_hit(), config)
		info.cooldown = ability.cooldown
		return info
	info.key = Mastery.ASSIST
	info.rank = config.rank_of(Mastery.ASSIST)
	info.power = (ability as BoostAssist).power_text(config.rank_of(Mastery.ASSIST)) if ability is BoostAssist \
		else _damage_text(ability.get_hit(), config, config.power_of(ability))
	info.cooldown = config.cooldown_of(ability)
	return info


static func for_reaction(reaction: ReactionAbility, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.REACTION
	info.move_name = reaction.reaction_name
	info.subline = reaction.trigger_text()
	info.description = reaction.get_description()
	if config == null:
		info.power = _damage_text(reaction.hit, config)
		info.cooldown = reaction.cooldown
		return info
	info.key = Mastery.REACTION
	info.rank = config.rank_of(Mastery.REACTION)
	info.power = _damage_text(reaction.hit, config, config.reaction_power())
	info.cooldown = config.reaction_cooldown()
	return info


static func _damage_text(hit: HitConfig, config: EntityConfig, scale := 1.0) -> String:
	return "%d dmg" % _hit_damage(hit, config, scale) if hit != null else ""


## With no hero (`config` is null), what the move lists.
static func _hit_damage(hit: HitConfig, config: EntityConfig, scale := 1.0) -> int:
	return CombatStats.hit_damage(hit, config, scale) if config != null else hit.damage


static func _super_damage(base: int, config: EntityConfig, scale := 1.0) -> int:
	return CombatStats.hit_damage(HitConfig.create(base, Vector2.ZERO, 1.0, 0.1, HitConfig.Kind.SUPER), config, scale)
