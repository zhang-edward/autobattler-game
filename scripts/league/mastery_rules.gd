class_name MasteryRules
extends RefCounted

## Hands out a match's mastery: every hero in the box score adds the points
## their moves earned in it (BoxScore.Line.mastery) and ranks up as far as
## the league allows (LeagueRules.rank_cap). Heroes left out of the lineup
## earn nothing.


## One move's mastery from a match.
class Award:
	extends RefCounted

	var hero: Hero
	## The move's rank key (Mastery).
	var key := ""
	var points_before := 0
	var gained := 0
	var rank_before := Mastery.MIN_RANK
	var rank_after := Mastery.MIN_RANK

	func ranked_up() -> bool:
		return rank_after > rank_before

	func points_after() -> int:
		return points_before + gained


## Gives out the mastery in the match's box score and stores the awards on
## the match, in each hero's move order.
static func award_match(match_: LeagueMatch, rank_cap: int) -> void:
	match_.mastery_awards.clear()
	var box := match_.box_score
	if box == null:
		return
	for line in box.lines:
		var hero := line.hero
		for key in hero.mastery_keys():
			var gained: int = line.mastery.get(key, 0)
			if gained <= 0:
				continue
			var award := Award.new()
			award.hero = hero
			award.key = key
			award.points_before = hero.points_of(key)
			award.rank_before = hero.rank_of(key)
			award.gained = gained
			award.rank_after = hero.add_mastery(key, gained, rank_cap)
			match_.mastery_awards.append(award)


## `hero`'s awards from the match.
static func awards_for(match_: LeagueMatch, hero: Hero) -> Array:
	return match_.mastery_awards.filter(func(a: Award) -> bool: return a.hero == hero)
