class_name MoveInfo
extends RefCounted

## What the UI says about a hero's moves: a tag, the name, a one-line
## description and the move's power with this hero's stats. Movesets list
## attacks, then the super, then the tag assist.

enum Kind { STRIKE, PROJECTILE, SUPER, ASSIST }

const TAGS := {
	Kind.STRIKE: "STRIKE",
	Kind.PROJECTILE: "PROJ",
	Kind.SUPER: "SUPER",
	Kind.ASSIST: "ASSIST",
}

## A strike that moves the hero at least this fast is described as a lunge
## (or a step back, if it moves them backwards).
const LUNGE_SPEED := 200.0

const TIER_NAMES := {
	Ability.Tier.LIGHT: "Light",
	Ability.Tier.MEDIUM: "Medium",
	Ability.Tier.HEAVY: "Heavy",
}

const SUPER_DESCRIPTIONS := {
	Hero.PowerType.ELEMENTAL: "A huge, fast energy beam that launches.",
	Hero.PowerType.PHYSICAL: "A lunging rush that launches on contact.",
	Hero.PowerType.PSYCHIC: "Heals the team and blasts the opponent from anywhere.",
	Hero.PowerType.TRANSFORMATION: "Hits harder, attacks faster and takes less damage for a while.",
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
	if kind == Kind.ASSIST:
		return power.replace(" of team health", "").replace("Heals", "Heal")
	return power


static func tag(kind_: Kind) -> String:
	return TAGS[kind_]


static func color(kind_: Kind) -> Color:
	match kind_:
		Kind.STRIKE:
			return UIStyle.LOSS
		Kind.PROJECTILE:
			return UIStyle.PSYCHIC
		Kind.SUPER:
			return UIStyle.GOLD
	return UIStyle.OPPONENT


## A hero's full moveset: attacks, then super, then assist.
static func moveset(hero: Hero) -> Array[MoveInfo]:
	var config := EntityConfig.from_hero(hero)
	var result: Array[MoveInfo] = []
	for ability in hero.moves:
		if ability != null:
			result.append(for_ability(ability, config))
	result.append(for_super(hero, config))
	result.append(for_assist(hero, config))
	return result


static func for_ability(ability: Ability, config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.move_name = ability.ability_name
	var tier: String = TIER_NAMES.get(ability.tier, "")
	if ability is RapidJabAbility:
		var jab := ability as RapidJabAbility
		info.kind = Kind.STRIKE
		info.description = "A flurry of %d quick jabs. Once the first lands, the rest follow." % jab.jab_count
		if jab.hitbox != null and jab.hitbox.hit != null:
			info.power = "%d × %d dmg" % [jab.jab_count, CombatStats.hit_damage(jab.hitbox.hit, config)]
	elif ability is ProjectileAbility:
		var shot := ability as ProjectileAbility
		info.kind = Kind.PROJECTILE
		info.description = "%s projectile. Only one on screen at a time, so a miss can be punished." % tier
		info.power = _damage_text(shot.hit, config)
	else:
		info.kind = Kind.STRIKE
		var hit: HitConfig = null
		if ability is MeleeAbility and (ability as MeleeAbility).hitbox != null:
			hit = (ability as MeleeAbility).hitbox.hit
		info.description = "%s strike." % tier
		if ability is MeleeAbility:
			var push := (ability as MeleeAbility).velocity.x
			if push >= LUNGE_SPEED:
				info.description += " Lunges forward to close the gap."
			elif push <= -LUNGE_SPEED:
				info.description += " Steps back while striking."
		if hit != null and hit.is_launcher:
			info.description += " Launches the opponent into the air."
		info.power = _damage_text(hit, config)
	return info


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


static func for_assist(hero: Hero, _config: EntityConfig) -> MoveInfo:
	var info := MoveInfo.new()
	info.kind = Kind.ASSIST
	info.move_name = Hero.assist_name(hero.assist)
	var recharge := " Fires on tag-in, after %ds resting on the bench." % Skirmish.ASSIST_RECHARGE_SECONDS
	match hero.assist:
		Hero.Assist.HEAL:
			info.description = "Heals the team." + recharge
			info.power = "Heals %d%% of team health" % roundi(Skirmish.ASSIST_HEAL_FRACTION * 100)
		Hero.Assist.STRIKE_BOOST:
			info.description = "The hero tagging in hits harder for a while." + recharge
			info.power = "+%d%% dmg for %ds" % [roundi((Skirmish.STRIKE_BOOST_DAMAGE - 1.0) * 100), Skirmish.STRIKE_BOOST_SECONDS]
		Hero.Assist.GUARD_BOOST:
			info.description = "Refills the block bar and fixes a broken guard." + recharge
			info.power = "−%d%% block drain for %ds" % [roundi((1.0 - Skirmish.GUARD_BOOST_DRAIN) * 100), Skirmish.GUARD_BOOST_SECONDS]
	return info


static func _damage_text(hit: HitConfig, config: EntityConfig) -> String:
	return "%d dmg" % CombatStats.hit_damage(hit, config) if hit != null else ""


static func _super_damage(base: int, config: EntityConfig) -> int:
	return CombatStats.hit_damage(HitConfig.create(base, Vector2.ZERO, true, 0.1, HitConfig.Kind.SUPER), config)
