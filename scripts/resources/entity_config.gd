class_name EntityConfig
extends RefCounted

## A fighter's state for one skirmish. League heroes are converted with
## from_hero(), which snapshots their stats and kit so the league Hero is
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
var hero: Hero
## CombatStats.AVERAGE_STAT each unless set.
var stats: Dictionary[Hero.Stat, int] = {}

var abilities: Array[Ability] = []
## Used from the bench (see ReactionAbility).
var reaction: ReactionAbility
## The move used for the assist (see AssistState). Not one of `abilities`.
var assist_move: Ability
var portrait_config: PortraitConfig
var power_type: Hero.PowerType = Hero.PowerType.PHYSICAL

# In-round state
var curr_health := 0
var damage_dealt := 0
var damage_taken := 0
var healing := 0
## Times this fighter broke an opponent's poise.
var poise_breaks := 0
## Most hits this fighter landed in one combo.
var best_combo := 0
## Whether this fighter came in for an assist.
var assisted := false

## Timed boosts from supers (Power Up) and assists (BoostAssist): name ->
## {left, total, damage, speed, taken, drain, move} (seconds, then
## multipliers) and armor (hits don't stagger).
var _boosts := {}


func _init() -> void:
	for stat in Hero.Stat.values():
		stats[stat] = CombatStats.AVERAGE_STAT


static func from_hero(hero_: Hero) -> EntityConfig:
	var config := EntityConfig.new()
	config.hero = hero_
	config.entity_name = hero_.hero_name
	config.gender = hero_.gender
	config.portrait_config = hero_.portrait_config
	# Injured heroes who have to play fight with nerfed stats.
	for stat in Hero.Stat.values():
		config.stats[stat] = League.fight_stat(hero_, stat)
	config.abilities = hero_.moves.duplicate()
	config.power_type = hero_.power_type
	config.reaction = hero_.reaction
	config.assist_move = hero_.assist_move
	config.curr_health = config.get_max_health()
	return config


func reset_all_in_round_vars() -> void:
	damage_dealt = 0
	damage_taken = 0
	healing = 0
	poise_breaks = 0
	best_combo = 0
	assisted = false
	_boosts.clear()


func get_max_health() -> int:
	return CombatStats.max_health(stats[Hero.Stat.VITALITY])


func super_name() -> String:
	return Hero.SUPER_NAMES[power_type]


# ----- boosts -----

## Adds (or refreshes) a timed boost. `block_drain` scales how much of the
## block bar a blocked hit drains; `armor` gives super armor while it lasts.
## `speed` is for attacks, `move_speed` for walking, running and how far
## they can dash into a move.
func add_boost(boost_name: String, seconds: float, damage := 1.0, speed := 1.0, damage_taken_ := 1.0, block_drain := 1.0, armor := false, move_speed := 1.0) -> void:
	_boosts[boost_name] = {
		"left": seconds, "total": seconds,
		"damage": damage, "speed": speed, "taken": damage_taken_, "drain": block_drain, "armor": armor, "move": move_speed,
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


## Whether a boost gives super armor: hits still hurt but don't stagger.
func has_armor() -> bool:
	for boost in _boosts.values():
		if boost.get("armor", false):
			return true
	return false


func damage_multiplier() -> float:
	return boost_damage_multiplier() * CombatStats.damage_scale(stats[Hero.Stat.STRENGTH])


## For poise damage (blocked hits).
func pressure_multiplier() -> float:
	return boost_damage_multiplier() * CombatStats.damage_scale(stats[Hero.Stat.PRESSURE])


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


func _product(key: String) -> float:
	var result := 1.0
	for boost in _boosts.values():
		result *= boost[key]
	return result
