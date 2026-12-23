class_name HeroCareer
extends RefCounted

## A hero's totals over every season they've played (HeroSeasonStats
## added up at the end of each season), for the Hall of Fame.

## Seasons they started on a team (League._start_season).
var seasons := 0
var fights := 0
var wins := 0
var mvps := 0
var knockouts := 0
var flawless := 0
var damage_dealt := 0
var healing := 0
var best_combo := 0
## Titles won with a team they were on.
var championships := 0


func add_season(stats: HeroSeasonStats) -> void:
	fights += stats.fights
	wins += stats.wins
	mvps += stats.mvps
	knockouts += stats.knockouts
	flawless += stats.flawless
	damage_dealt += stats.damage_dealt
	healing += stats.healing
	best_combo = maxi(best_combo, stats.best_combo)


func avg_damage_dealt() -> int:
	return roundi(float(damage_dealt) / fights) if fights > 0 else 0
