class_name HeroSeasonStats
extends RefCounted

## A hero's totals for the current season, from every match they fought in
## (fought or quick-simmed). Reset when a new season starts.

## The hero's level when the season started (for Most Improved).
var start_level := 1
var fights := 0
var wins := 0
var losses := 0
var mvps := 0
## Most hits in one combo this season.
var best_combo := 0
var damage_dealt := 0
var damage_taken := 0
var healing := 0
## Rounds they ended by knockout, and rounds they led and won at full
## health (see BoxScore.Line).
var knockouts := 0
var flawless := 0
## What their assists and reactions were worth, in points of damage
## (EntityConfig.assist_utility), for Assister of the Year.
var assist_utility := 0.0
## The fights they led, and the damage they took in them (for Defender
## of the Year: nobody can hit the bench).
var lead_fights := 0
var lead_damage_taken := 0


func record(line: BoxScore.Line, won: bool, was_mvp: bool) -> void:
	fights += 1
	if won:
		wins += 1
	else:
		losses += 1
	if was_mvp:
		mvps += 1
	best_combo = maxi(best_combo, line.best_combo)
	damage_dealt += line.damage_dealt
	damage_taken += line.damage_taken
	healing += line.healing
	knockouts += line.knockouts
	flawless += line.flawless
	assist_utility += line.assist_utility
	if line.was_lead:
		lead_fights += 1
		lead_damage_taken += line.damage_taken


func avg_damage_dealt() -> int:
	return roundi(float(damage_dealt) / fights) if fights > 0 else 0


func avg_damage_taken() -> int:
	return roundi(float(damage_taken) / fights) if fights > 0 else 0


func avg_damage_taken_as_lead() -> int:
	return roundi(float(lead_damage_taken) / lead_fights) if lead_fights > 0 else 0


func avg_healing() -> int:
	return roundi(float(healing) / fights) if fights > 0 else 0
