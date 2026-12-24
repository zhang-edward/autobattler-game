class_name BoxScore
extends RefCounted

## One match's numbers for every hero who fought, summed over its rounds,
## plus the match MVP. Fought matches fill it from combat; quick-simmed
## matches get a plausible one from QuickSim.


## One hero's line.
class Line:
	extends RefCounted

	var hero: Hero
	var team: Team
	var damage_dealt := 0
	var damage_taken := 0
	var healing := 0
	## Times they broke an opponent's poise.
	var poise_breaks := 0
	## Rounds they ended by emptying the other team's health.
	var knockouts := 0
	## Rounds they led and won with their team's health full.
	var flawless := 0
	## Most hits in one combo.
	var best_combo := 0
	## Whether they came in for an assist (a boost leaves no other numbers).
	var assisted := false
	## See EntityConfig.assist_utility.
	var assist_utility := 0.0
	## Whether they led their team, rather than waiting on the bench.
	var was_lead := false
	## Mastery points earned, by rank key (Mastery).
	var mastery := {}

	## Adds one round's numbers.
	func add_round(config: EntityConfig) -> void:
		damage_dealt += config.damage_dealt
		damage_taken += config.damage_taken
		healing += config.healing
		poise_breaks += config.poise_breaks
		knockouts += int(config.knockout)
		flawless += int(config.flawless)
		best_combo = maxi(best_combo, config.best_combo)
		assisted = assisted or config.assisted
		assist_utility += config.assist_utility
		add_mastery(config.mastery_points)

	## Adds a round's mastery points (rank key -> points).
	func add_mastery(points: Dictionary) -> void:
		for key in points:
			mastery[key] = mastery.get(key, 0) + points[key]

	## What the MVP is judged on.
	func impact() -> int:
		return damage_dealt + healing


var lines: Array[Line] = []
var mvp: Hero


## The hero's line, created if this is their first round.
func line_for(hero: Hero, team: Team) -> Line:
	for line in lines:
		if line.hero == hero:
			return line
	var line := Line.new()
	line.hero = hero
	line.team = team
	lines.append(line)
	return line


func lines_for(team: Team) -> Array[Line]:
	var result: Array[Line] = []
	for line in lines:
		if line.team == team:
			result.append(line)
	return result


## MVP: the winning team's hero with the most damage dealt plus healing.
func pick_mvp(winner: Team) -> void:
	mvp = null
	var best := -1
	for line in lines_for(winner):
		if line.impact() > best:
			best = line.impact()
			mvp = line.hero
