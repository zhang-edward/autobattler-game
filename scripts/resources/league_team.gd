class_name LeagueTeam
extends RefCounted

var team_name: String
var heroes: Array[EntityConfig] = []
var wins := 0
var losses := 0

func _init(n: String, h: Array[EntityConfig]) -> void:
	team_name = n
	heroes = h

func get_stat_total() -> int:
	var total := 0
	for hero in heroes:
		for stat in EntityGenerator.ALL_STAT_KEYS:
			total += hero[stat]
	return total

func heal_all() -> void:
	for hero in heroes:
		hero.curr_health = hero.get_max_health()
