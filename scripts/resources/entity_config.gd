class_name EntityConfig
extends RefCounted

## A fighter's state for one skirmish. League heroes are converted with
## from_hero(), which snapshots their kit and ranks so the league Hero is
## never changed mid-fight. Standalone skirmish testing builds these directly.

enum EntityType {
	HERO,
	VILLAIN,
	MOB
}

## Also used by Hero and PortraitConfig.
enum Gender {
	MALE,
	FEMALE
}

var gender: Gender
var entity_name: String = ""
var entity_type: EntityType

## The league hero this config was made from (null in standalone skirmishes).
const UNSTOPPABLE := "unstoppable"

var hero: Hero
## Sets their health and poise (CombatStats).
var archetype: Ability.Archetype = Ability.Archetype.COMBO
## Sets health and poise with the archetype (CombatStats).
var level := 1
## An injured hero who has to play: deals and brings League.INJURY_MULTIPLIER
## of their damage and health.
var injured := false

var abilities: Array[Ability] = []
## Replaces the archetype's health, if above 0.
var max_health_override := 0
## Hits that do less damage than this are light: they don't stagger them.
var flinch_damage := 0
## No hit staggers them. Knockdowns still work.
var is_stagger_immune := false
## How much less damage those same light hits do, 0 to 1. Grabs are never light.
var light_resistance := 0.0
## Light hits that knock down can't stop an attack it has started.
var has_attack_armor := false
## Damage an attacker takes for each hit they land on this fighter.
var thorns_damage := 0
## How much less damage the type of the last move that hit them does, 0 to 1.
## Those hits don't make them flinch or fall either.
var type_resistance := 0.0
## Damage an attacker takes for hitting with that same type.
var repeat_damage := 0
var cooldown_scale := 1.0
## Takes far less damage (SkirmishEntity.GUARDED_DAMAGE).
var is_guarded := false
## How much less damage they take while what they called in is alive, 0 to 1.
var summon_protection := 0.0
var tint := Color.TRANSPARENT
var size := 1.0
## Attacks take at least this long to wind up.
var min_startup := 0.0
var startup_scale := 1.0
## Multiplies how long a dash into an attack takes (MagnetState), not how far it goes.
var dash_time_scale := 1.0
## Multiplies the damage of all their hits
var damage_scale := 1.0
## Used from the bench (see ReactionAbility).
var reaction: ReactionAbility
## The move used for the assist (see AssistState). Not one of `abilities`.
var assist_move: Ability
var portrait_config: PortraitConfig
var power_type: Hero.PowerType = Hero.PowerType.PHYSICAL
## Mastery ranks, a snapshot of Hero.ranks (see Mastery). Missing means rank I.
var ranks: Dictionary[String, int] = {}

# In-round state
var curr_health := 0
var damage_dealt := 0
var damage_taken := 0
var healing := 0
## Times this fighter broke an opponent's poise.
var poise_breaks := 0
## Whether this fighter landed the hit that emptied the other team's health.
var knockout := false
## Whether this fighter led their team to a win with its health full.
var flawless := false
## Most hits this fighter landed in one combo.
var best_combo := 0
## Whether this fighter came in for an assist.
var assisted := false
## Mastery points earned this round, by rank key (Mastery).
var mastery_points := {}
## What their assists and reactions were worth, in points of damage (see
## the assist utility section).
var assist_utility := 0.0

## Timed boosts from supers (Power Up) and assists (BoostAssist): name ->
## {left, total, damage, speed, taken, drain, move} (seconds, then
## multipliers), armor (hits don't stagger) and by (the benched hero who
## gave it, or null).
var _boosts := {}


static func from_hero(hero_: Hero) -> EntityConfig:
	var config := EntityConfig.new()
	config.hero = hero_
	config.entity_name = hero_.hero_name
	config.gender = hero_.gender
	config.portrait_config = hero_.portrait_config
	config.archetype = hero_.archetype
	config.level = hero_.level
	config.injured = League.is_injured(hero_)
	config.abilities = hero_.moves.duplicate()
	config.power_type = hero_.power_type
	config.reaction = hero_.reaction
	config.assist_move = hero_.assist_move
	config.ranks = hero_.ranks.duplicate()
	config.curr_health = config.get_max_health()
	return config


func reset_all_in_round_vars() -> void:
	damage_dealt = 0
	damage_taken = 0
	healing = 0
	poise_breaks = 0
	knockout = false
	flawless = false
	best_combo = 0
	assisted = false
	mastery_points.clear()
	assist_utility = 0.0
	_boosts.clear()


func get_max_health() -> int:
	if max_health_override > 0:
		return max_health_override
	return roundi(CombatStats.max_health(archetype, level) * _injury_scale())


## The size of their poise bar as the lead.
func max_poise() -> float:
	return CombatStats.max_poise(archetype, level)


func _injury_scale() -> float:
	return League.INJURY_MULTIPLIER if injured else 1.0


func super_name() -> String:
	return Hero.SUPER_NAMES[power_type]


# ----- mastery -----

## Counts a use of the move under `key` toward its mastery (Mastery.*_POINTS).
func add_mastery(key: String, points: int) -> void:
	mastery_points[key] = mastery_points.get(key, 0) + points

func rank_of(key: String) -> int:
	return ranks.get(key, Mastery.MIN_RANK)


## The rank key for `ability`: their assist's, or one of their attacks'.
func key_for(ability: Ability) -> String:
	return Mastery.ASSIST if ability != null and ability == assist_move else Mastery.move_key(ability)


## The rank of `ability` (an attack or their assist).
func rank_for(ability: Ability) -> int:
	return rank_of(key_for(ability))


## How much harder `ability`'s hits land for its rank.
func power_of(ability: Ability) -> float:
	return Mastery.damage_scale(rank_for(ability)) if ability != null else 1.0


## `ability`'s cooldown at its rank. An injured hero's assist takes longer
## to recharge (support_scale).
func cooldown_of(ability: Ability) -> float:
	var cooldown := ability.cooldown * Mastery.cooldown_scale_for(ability, rank_for(ability))
	return cooldown / support_scale() if ability == assist_move else cooldown * cooldown_scale


## A boost assist's heal multiplier for its rank, less if injured.
func boost_strength() -> float:
	return Mastery.boost_strength(rank_of(Mastery.ASSIST)) * support_scale()


## How well an injured hero helps from the bench: their assist and reaction
## recharge this much slower and boosts are this much weaker (their hits are
## already weaker, damage_multiplier). 1 when healthy.
func support_scale() -> float:
	return _injury_scale()


func reaction_power() -> float:
	return Mastery.damage_scale(rank_of(Mastery.REACTION))


func reaction_cooldown() -> float:
	return reaction.cooldown * Mastery.cooldown_scale(rank_of(Mastery.REACTION)) / support_scale() if reaction != null else 0.0


## How much harder (or longer, or more healing) their super is for its rank.
func super_power() -> float:
	return Mastery.damage_scale(rank_of(Mastery.SUPER))


## How much more their super heals or lasts for its mastery.
func super_effect() -> float:
	return Mastery.super_effect_scale(rank_of(Mastery.SUPER))


# ----- boosts -----

## Adds (or refreshes) a timed boost. `block_drain` scales how much of the
## block bar a blocked hit drains; `armor` gives super armor while it lasts.
## `speed` is for attacks, `move_speed` for walking, running and how far
## they can dash into a move.
func add_boost(boost_name: String, seconds: float, damage := 1.0, speed := 1.0, damage_taken_ := 1.0, block_drain := 1.0, armor := false, move_speed := 1.0, by: EntityConfig = null) -> void:
	_boosts[boost_name] = {
		"left": seconds, "total": seconds,
		"damage": damage, "speed": speed, "taken": damage_taken_, "drain": block_drain, "armor": armor, "move": move_speed,
		"by": by,
	}


func tick_boosts(delta: float) -> void:
	for boost_name in _boosts.keys():
		_boosts[boost_name].left -= delta
		if _boosts[boost_name].left <= 0.0:
			_boosts.erase(boost_name)


func is_boosted() -> bool:
	return not _boosts.is_empty()


## Names of the boosts active now.
func boost_names() -> Array:
	return _boosts.keys()


## How much of a boost is left, 1.0 (just started) to 0.0.
func boost_fraction(boost_name: String) -> float:
	var boost: Dictionary = _boosts.get(boost_name, {})
	return boost.left / boost.total if not boost.is_empty() and boost.total > 0.0 else 0.0


## Nothing makes them flinch, knocks them down or holds them. Always comes with armor.
func is_unstoppable() -> bool:
	return _boosts.has(UNSTOPPABLE)


## Whether a boost gives super armor: hits still hurt but don't stagger.
func has_armor() -> bool:
	for boost in _boosts.values():
		if boost.get("armor", false):
			return true
	return false


func damage_multiplier() -> float:
	return boost_damage_multiplier() * _injury_scale() * damage_scale


## For poise damage (blocked hits).
func pressure_multiplier() -> float:
	return boost_damage_multiplier() * _injury_scale()


func boost_damage_multiplier() -> float:
	return _product("damage")


func speed_multiplier() -> float:
	return _product("speed")


func move_speed_multiplier() -> float:
	return _product("move")


func damage_taken_multiplier() -> float:
	return _product("taken")


## Whether a boost blocks all damage (Invulnerability): hits do nothing at
## all, to health or poise, and don't knock back.
func negates_hits() -> bool:
	return damage_taken_multiplier() <= 0.0


func block_drain_multiplier() -> float:
	return _product("drain")


# ----- assist utility -----
# How much a benched hero helped, all in points of damage to health (damage
# to poise counts for POISE_UTILITY of that):
#   - damage from their own assist and reaction hits
#   - the extra damage their boost got out of the lead
#   - what the lead adds to a combo they set up
#   - damage they stopped (Invulnerability, reactions), plus
#     COMBO_BREAK_UTILITY for ending a combo
#   - health they healed
#   - the cooldowns they reset (Refresh)
# Skirmish and PaperFight both add it up with these.

# TUNE: what ending a combo is worth on top of the hit it stopped: about
# the two hits that would have come next.
const COMBO_BREAK_UTILITY := 20.0
# TUNE: what a point of poise damage is worth. Less than health, as poise
# refills by itself.
const POISE_UTILITY := 0.25
# TUNE: what each second of cooldown taken off the lead's moves is worth.
const REFRESH_UTILITY := 2.0
## Hits the lead must have taken already for a reaction to count as ending
## a combo.
const COMBO_BREAK_HITS := 2


## This fighter, as the lead, did `amount` damage: whoever boosted them gets
## the part that wouldn't have happened without the boost. A speed boost
## counts as that many more attacks.
func credit_boosts(amount: float) -> void:
	for boost in _boosts.values():
		if boost.by != null:
			boost.by.assist_utility += amount * maxf(1.0 - 1.0 / (boost.damage * boost.speed), 0.0)


## A hit worth `amount` did nothing to this fighter: whoever made them
## invulnerable stopped it.
func credit_guards(amount: float) -> void:
	for boost in _boosts.values():
		if boost.by != null and boost.taken <= 0.0:
			boost.by.assist_utility += amount


## This fighter's reaction stopped a hit worth `stopped`, after their lead
## had taken `combo` hits in a row.
func credit_reaction(stopped: float, combo: int) -> void:
	assist_utility += stopped + (COMBO_BREAK_UTILITY if combo >= COMBO_BREAK_HITS else 0.0)


func _product(key: String) -> float:
	var result := 1.0
	for boost in _boosts.values():
		result *= boost[key]
	return result
