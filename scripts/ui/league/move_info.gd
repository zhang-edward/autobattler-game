class_name MoveInfo
extends RefCounted

## What the UI says about a hero's moves: a tag, the name, a one-line
## description and the move's power with this hero's stats. Movesets list
## attacks, then the super, then the tag-in and tag-out moves.

## Attacks are tagged by their role: OPENER starts an attack, COMBO only
## follows up a hit, FLEX does either.
enum Kind { OPENER, COMBO, FLEX, SUPER, TAG }

const TAGS := {
	Kind.OPENER: "OPENER",
	Kind.COMBO: "COMBO",
	Kind.FLEX: "OPEN/COMBO",
	Kind.SUPER: "SUPER",
	Kind.TAG: "TAG",
}

## A strike that moves the hero at least this fast is described as a lunge
## (or a step back, if it moves them backwards).
const LUNGE_SPEED := 200.0

const SUPER_DESCRIPTIONS := {
	Hero.PowerType.ELEMENTAL: "A huge, fast energy beam that launches.",
	Hero.PowerType.PHYSICAL: "A lunging rush that launches on contact.",
	Hero.PowerType.PSYCHIC: "Heals the team and blasts the opponent from anywhere.",
	Hero.PowerType.TRANSFORMATION: "Hits harder, attacks faster, takes less damage and can't be staggered for a while.",
}

var kind: Kind
var move_name := ""
var description := ""
## e.g. "21 dmg", "6 × 5 dmg", "Heals 15".
var power := ""


## A shorter power for tight spaces (match preview rows): just the headline
## number, e.g. "+40% dmg · 8s" instead of the full Power Up line.
func short_power() -> String:
	if kind == Kind.SUPER and move_name == Hero.SUPER_NAMES[Hero.PowerType.TRANSFORMATION]:
		return "+%d%% dmg · %ds" % [roundi((SuperState.POWER_UP_DAMAGE - 1.0) * 100), SuperState.POWER_UP_SECONDS]
	return power


static func tag(kind_: Kind) -> String:
	return TAGS[kind_]


static func color(kind_: Kind) -> Color:
	match kind_:
		Kind.OPENER:
			return UIStyle.LOSS
		Kind.COMBO:
			return UIStyle.PSYCHIC
		Kind.FLEX:
			return UIStyle.EXP
		Kind.SUPER:
			return UIStyle.GOLD
	return UIStyle.OPPONENT


## A hero's full moveset: attacks, then super, then tag moves.
static func moveset(hero: Hero) -> Array[MoveInfo]:
	var config := EntityConfig.from_hero(hero)
	var result: Array[MoveInfo] = []
	for ability in hero.moves:
		if ability != null:
			result.append(for_ability(ability, config))
	result.append(for_super(hero, config))
	if hero.tag_in_move != null:
		result.append(for_tag_in(hero.tag_in_move, config))
	if hero.tag_out_move != null:
		result.append(for_tag_out(hero.tag_out_move))
	return result


static func for_ability(ability: Ability, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.move_name = ability.ability_name
	var role := role_text(ability)
	var hit := ability.get_hit()
	info.kind = role_kind(ability)
	if ability is RapidJabAbility:
		info.description = "%s flurry of %d quick jabs. Once the first lands, the rest follow." % [role, ability.get_hit_count()]
		if hit != null:
			info.power = "%d × %d dmg" % [ability.get_hit_count(), hit.damage]
	elif ability is ProjectileAbility:
		info.description = "%s projectile." % role
		info.power = _damage_text(hit, config)
	else:
		info.description = "%s strike." % role
		if ability is MeleeAbility:
			var push := (ability as MeleeAbility).velocity.x
			if push >= LUNGE_SPEED:
				info.description += " Lunges forward to close the gap."
			elif push <= -LUNGE_SPEED:
				info.description += " Steps back while striking."
		if hit != null and hit.is_launcher:
			info.description += " Launches the opponent into the air."
		info.power = _damage_text(hit, config)
	if ability.super_armor:
		info.description += " Can't be interrupted."
	if hit != null and hit.status != null:
		info.description += " Applies %d %s." % [hit.status_stacks, hit.status.status_name]
	return info


## The tag for an attack: what it's for in a fight.
static func role_kind(ability: Ability) -> Kind:
	var opener := ability.roles.has(Ability.Role.OPENER)
	var combo := ability.roles.has(Ability.Role.COMBO)
	if opener and combo:
		return Kind.FLEX
	return Kind.COMBO if combo else Kind.OPENER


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
	info.description = SUPER_DESCRIPTIONS[hero.power_type] + " Uses a full super meter."
	match hero.power_type:
		Hero.PowerType.ELEMENTAL:
			info.power = "%d dmg" % _super_damage(SuperState.NOVA_BEAM_DAMAGE, config)
		Hero.PowerType.PHYSICAL:
			info.power = "%d dmg" % _super_damage(SuperState.RUSH_DAMAGE, config)
		Hero.PowerType.PSYCHIC:
			info.power = "%d dmg · heals %d%%" % [_super_damage(SuperState.MIND_SURGE_DAMAGE, config), roundi(SuperState.MIND_SURGE_HEAL * 100)]
		Hero.PowerType.TRANSFORMATION:
			info.power = "%ds of +%d%% dmg, +%d%% speed, −%d%% dmg taken" % [
				SuperState.POWER_UP_SECONDS, roundi((SuperState.POWER_UP_DAMAGE - 1.0) * 100),
				roundi((SuperState.POWER_UP_SPEED - 1.0) * 100), roundi((1.0 - SuperState.POWER_UP_DAMAGE_TAKEN) * 100)]
	return info


## The attack a hero leaps in with when they tag in.
static func for_tag_in(ability: Ability, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.TAG
	info.move_name = ability.ability_name
	info.description = "Tag-in. Leaps at the opponent with this %s as they come in." % ("projectile" if ability is ProjectileAbility else "strike")
	info.power = _damage_text(ability.get_hit(), config)
	return info


## What a hero gives the teammate replacing them when they tag out.
static func for_tag_out(ability: Ability) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.TAG
	info.move_name = ability.ability_name
	var buff := ability as BuffAbility
	if buff != null and buff.status != null:
		info.description = "Tag-out. The hero tagging in gets %d %s. %s" % [buff.status_stacks, buff.status.status_name, buff.status.get_description()]
		info.power = "+%d %s" % [buff.status_stacks, buff.status.status_name]
	else:
		info.description = "Tag-out."
	return info


static func _damage_text(hit: HitConfig, _config: EntityConfig) -> String:
	return "%d dmg" % hit.damage if hit != null else ""


static func _super_damage(base: int, config: EntityConfig) -> int:
	return CombatStats.hit_damage(HitConfig.create(base, Vector2.ZERO, true, 0.1, HitConfig.Kind.SUPER), config)
