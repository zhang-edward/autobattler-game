class_name HeroSeasonStats
extends RefCounted

## A hero's totals for the current season, from every match they fought in
## (fought or quick-simmed). Reset when a new season starts.

## Their impact per fight last season (impact_per_fight), or -1 if they
## didn't fight then. For Most Improved.
var last_impact := -1.0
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


## Damage dealt plus healing per fight (what BoxScore.Line.impact judges
## the MVP on).
func impact_per_fight() -> float:
	return float(damage_dealt + healing) / fights if fights > 0 else 0.0


## How much their impact per fight rose on last season's; 0 if they didn't
## fight in both.
func improvement() -> float:
	if last_impact < 0.0 or fights == 0:
		return 0.0
	return impact_per_fight() - last_impact


func avg_damage_dealt() -> int:
	return roundi(float(damage_dealt) / fights) if fights > 0 else 0


func avg_damage_taken() -> int:
	return roundi(float(damage_taken) / fights) if fights > 0 else 0


func avg_damage_taken_as_lead() -> int:
	return roundi(float(lead_damage_taken) / lead_fights) if lead_fights > 0 else 0


func avg_healing() -> int:
	return roundi(float(healing) / fights) if fights > 0 else 0
