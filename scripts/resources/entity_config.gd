class_name EntityConfig
extends RefCounted

## A fighter's stats, traits and boosts for one fight.

enum EntityType {HERO, VILLAIN}

const UNSTOPPABLE := "unstoppable"

var entity_name := ""
var entity_type: EntityType
var abilities: Array[Ability] = []
var max_health := 0
var curr_health := 0
var damage_dealt := 0
var damage_scale := 1.0
var cooldown_scale := 1.0
var tint := Color.TRANSPARENT
var size := 1.0
## Attacks take at least this long to wind up.
var min_startup := 0.0
var startup_scale := 1.0
## Changes how long a dash into an attack takes, not how far it goes.
var dash_time_scale := 1.0

## Hits that do less damage than this are light: they don't stagger them.
var flinch_damage := 0
## No hit staggers them. Knockdowns still work.
var is_stagger_immune := false
## How much less damage light hits do, 0 to 1. Grabs are never light.
var light_resistance := 0.0
## Damage an attacker takes for each hit they land on this fighter.
var thorns_damage := 0
## How much less damage the type of the last move that hit them does, 0 to 1.
## Those hits don't make them flinch or fall either.
var type_resistance := 0.0

# Name -> {left, total, speed}
var _boosts := {}

## Replaces the boost if they already have it
func add_boost(boost_name: String, seconds: float, speed := 1.0) -> void:
	_boosts[boost_name] = {"left": seconds, "total": seconds, "speed": speed}

func tick_boosts(delta: float) -> void:
	for boost_name in _boosts.keys():
		_boosts[boost_name].left -= delta
		if _boosts[boost_name].left <= 0.0:
			_boosts.erase(boost_name)

func is_boosted() -> bool:
	return not _boosts.is_empty()

func boost_names() -> Array:
	return _boosts.keys()

## 1 when it starts, 0 when it's over
func boost_fraction(boost_name: String) -> float:
	var boost: Dictionary = _boosts.get(boost_name, {})
	return 0.0 if boost.is_empty() else boost.left / boost.total

## Nothing makes them flinch, knocks them down or holds them.
func is_unstoppable() -> bool:
	return _boosts.has(UNSTOPPABLE)

## For moving, attacking and recharging chains
func speed_multiplier() -> float:
	var speed := 1.0
	for boost in _boosts.values():
		speed *= boost.speed
	return speed
