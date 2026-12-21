class_name MasteryRules
extends RefCounted

## Hands out a match's mastery: every hero in the box score adds the points
## their moves earned in it (BoxScore.Line.mastery), times their star rate
## (Mastery.star_rate), and ranks up as far as the league allows
## (LeagueRules.rank_cap). AI heroes left out of the lineup get
## PRACTICE_POINTS on every move, so AI benches develop over a career; the
## player's bench gets nothing.
##
## Every rank-up also teaches the hero a random new attack while they have
## room for one (Hero.learn_attacks).

# TUNE: mastery points per move (before the star rate) for an AI hero who
# sat a match out.
const PRACTICE_POINTS := 4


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

	func ranks_gained() -> int:
		return rank_after - rank_before

	func ranked_up() -> bool:
		return rank_after > rank_before

	func points_after() -> int:
		return points_before + gained


## Gives out the mastery in the match's box score and stores the awards on
## the match, in each hero's move order.
static func award_match(match_: LeagueMatch, rank_cap: int, rng: RandomNumberGenerator) -> void:
	match_.mastery_awards.clear()
	match_.learned_attacks.clear()
	var box := match_.box_score
	if box == null:
		return
	for line in box.lines:
		var hero := line.hero
		for key in hero.mastery_keys():
			var earned: int = line.mastery.get(key, 0)
			if earned <= 0:
				continue
			var gained := maxi(roundi(earned * Mastery.star_rate(hero.stars)), 1)
			var award := Award.new()
			award.hero = hero
			award.key = key
			award.points_before = hero.points_of(key)
			award.rank_before = hero.rank_of(key)
			award.gained = gained
			award.rank_after = hero.add_mastery(key, gained, rank_cap)
			match_.mastery_awards.append(award)
	# Learning waits until every move has its points, so a new attack doesn't
	# earn from a match it wasn't in.
	for line in box.lines:
		var ups := 0
		for award in awards_for(match_, line.hero):
			ups += award.ranks_gained()
		var learned := line.hero.learn_attacks(ups, rng)
		if not learned.is_empty():
			match_.learned_attacks[line.hero] = learned
	var played := {}
	for line in box.lines:
		played[line.hero] = true
	for team in [match_.team_a, match_.team_b]:
		if team.is_player:
			continue
		for hero: Hero in team.roster:
			if played.has(hero):
				continue
			var ups := 0
			for key in hero.mastery_keys():
				var before: int = hero.rank_of(key)
				ups += hero.add_mastery(key, maxi(roundi(PRACTICE_POINTS * Mastery.star_rate(hero.stars)), 1), rank_cap) - before
			hero.learn_attacks(ups, rng)


## The attacks `hero` learned from the match's rank-ups.
static func learned_for(match_: LeagueMatch, hero: Hero) -> Array:
	return match_.learned_attacks.get(hero, [])


## `hero`'s awards from the match.
static func awards_for(match_: LeagueMatch, hero: Hero) -> Array:
	return match_.mastery_awards.filter(func(a: Award) -> bool: return a.hero == hero)
