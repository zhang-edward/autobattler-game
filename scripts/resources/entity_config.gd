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

enum EntityPowerType {
	ELEMENTAL,
	PHYSICAL,
	TRANSFORMATION,
	PSYCHIC,
	GOD
}

## Also used by Hero and PortraitConfig.
enum Gender {
	MALE,
	FEMALE
}

var gender: Gender
var entity_name: String = ""
var entity_type: EntityType
var entity_power_type: EntityPowerType # TODO: Does nothing currently

## The league hero this config was made from (null in standalone skirmishes).
var hero: Hero

## Combat stats. From a league hero: Strength, Agility and Defense carry
## over, Skill becomes Recovery, and Vitality sets health.
var strength: int = 0
var agility: int = 0
var defense: int = 0
var recovery: int = 0

## League stats, copied from the hero
var skill: int = 0
var vitality: int = 0

var level := 1
var abilities: Array[Ability] = []
var tag_in_ability: Ability
var tag_out_ability: Ability
var portrait_config: PortraitConfig
var power_type: Hero.PowerType = Hero.PowerType.PHYSICAL

# In-round state
var curr_health := 0
var num_assists := 0
var damage_dealt := 0
var damage_taken := 0
var healing := 0
## Most hits this fighter landed in one combo.
var best_combo := 0

## Timed boosts from supers (Power Up): name -> {left, total, damage,
## speed, taken, drain} (seconds, then multipliers).
var _boosts := {}

const BASE_HEALTH := 180
const HEALTH_PER_LEVEL := 20


static func from_hero(hero_: Hero) -> EntityConfig:
	var config := EntityConfig.new()
	config.hero = hero_
	config.entity_name = hero_.hero_name
	config.gender = hero_.gender
	config.portrait_config = hero_.portrait_config
	config.level = hero_.level
	# Injured heroes who have to play fight with nerfed stats.
	config.strength = League.fight_stat(hero_, Hero.Stat.STRENGTH)
	config.skill = League.fight_stat(hero_, Hero.Stat.SKILL)
	config.agility = League.fight_stat(hero_, Hero.Stat.AGILITY)
	config.vitality = League.fight_stat(hero_, Hero.Stat.VITALITY)
	config.defense = League.fight_stat(hero_, Hero.Stat.DEFENSE)
	config.recovery = config.skill
	config.abilities = hero_.moves.duplicate()
	config.power_type = hero_.power_type
	config.tag_in_ability = hero_.tag_in_move
	config.tag_out_ability = hero_.tag_out_move
	config.curr_health = config.get_max_health()
	return config


func reset_all_in_round_vars() -> void:
	num_assists = 0
	damage_dealt = 0
	damage_taken = 0
	healing = 0
	best_combo = 0
	_boosts.clear()


func get_max_health() -> int:
	if hero != null:
		return CombatStats.max_health(vitality)
	return BASE_HEALTH + HEALTH_PER_LEVEL * (level - 1)


func super_name() -> String:
	return Hero.SUPER_NAMES[power_type]


# ----- boosts -----

## Adds (or refreshes) a timed boost. `block_drain` scales how much of the
## block bar a blocked hit drains.
func add_boost(boost_name: String, seconds: float, damage := 1.0, speed := 1.0, damage_taken_ := 1.0, block_drain := 1.0) -> void:
	_boosts[boost_name] = {
		"left": seconds, "total": seconds,
		"damage": damage, "speed": speed, "taken": damage_taken_, "drain": block_drain,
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


func damage_multiplier() -> float:
	return _product("damage")


func speed_multiplier() -> float:
	return _product("speed")


func damage_taken_multiplier() -> float:
	return _product("taken")


func block_drain_multiplier() -> float:
	return _product("drain")


func _product(key: String) -> float:
	var result := 1.0
	for boost in _boosts.values():
		result *= boost[key]
	return result
