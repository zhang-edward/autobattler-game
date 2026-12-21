class_name QuickSim
extends RefCounted

## Decides matches nobody watches. Each team fields its best heroes (as
## many as the fight size), and every round is played out by
## PaperFight, a quick model of a real skirmish, so results and box scores
## come from the heroes' actual kits and ranks.
##
## The ratings below are a rough guide only: they pick AI lineups and give
## the season tester its odds. They don't decide matches.

# TUNE: the rating gap that gives the stronger team a 73% chance to win a
# round (it's the scale of a logistic curve). Smaller means more predictable.
const ROUND_RATING_SCALE := 1.7
## How good a hero is as the lead: their rating (Hero.overall_rating),
## less for an injury.
static func hero_rating(hero: Hero) -> float:
	return hero.overall_rating() * _injury_scale(hero)


## How good a hero is on the bench: their rating, judged on the ranks of the
## moves used from there (assist, reaction and super) more than attacks.
static func support_rating(hero: Hero) -> float:
	var bench := 0.0
	var keys := [Mastery.ASSIST, Mastery.REACTION, Mastery.SUPER]
	for key in keys:
		bench += hero.rank_of(key)
	bench /= keys.size()
	var rating := Hero.RATING_BASE + Hero.RATING_PER_RANK * (bench - Mastery.MIN_RANK) \
		+ Hero.RATING_PER_STAR * (hero.stars - Hero.MIN_STARS)
	return (rating + hero.overall_rating()) * 0.5 * _injury_scale(hero)


static func _injury_scale(hero: Hero) -> float:
	return League.INJURY_MULTIPLIER if League.is_injured(hero) else 1.0


## The heroes a team fields, lead first: its highest-rated healthy hero,
## then the best supports of the rest (injured ones only if it's short).
static func pick_lineup(team: Team) -> Array[Hero]:
	var heroes := _best_first(team.roster, hero_rating)
	if heroes.is_empty():
		return heroes
	var lineup: Array[Hero] = [heroes[0]]
	lineup.append_array(_best_first(heroes.slice(1), support_rating).slice(0, League.fight_size() - 1))
	return lineup


static func _best_first(roster: Array[Hero], rating: Callable) -> Array[Hero]:
	var heroes: Array[Hero] = roster.duplicate()
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool:
		var a_hurt := League.is_injured(a)
		if a_hurt != League.is_injured(b):
			return not a_hurt
		return rating.call(a) > rating.call(b))
	return heroes


## Average rating of the team's best lineup. 0 for an empty roster.
static func team_rating(team: Team) -> float:
	return lineup_rating(pick_lineup(team))


## Average rating of the heroes in a lineup (lead first), each in their slot. 0 for an empty one.
static func lineup_rating(lineup: Array[Hero]) -> float:
	if lineup.is_empty():
		return 0.0
	var total := hero_rating(lineup[0])
	for hero in lineup.slice(1):
		total += support_rating(hero)
	return total / lineup.size()


## Chance that the team rated `rating_a` wins a single round.
static func round_win_chance(rating_a: float, rating_b: float) -> float:
	return 1.0 / (1.0 + exp(-(rating_a - rating_b) / ROUND_RATING_SCALE))


## Chance of winning a match that takes `rounds_to_win` rounds, given the
## chance of winning each round.
static func match_win_chance(round_chance: float, rounds_to_win := LeagueMatch.ROUNDS_TO_WIN) -> float:
	# Win the last round after dropping `lost` of the rounds before it, for
	# each way the losses can fall.
	var p := round_chance
	var total := 0.0
	var ways := 1.0
	for lost in rounds_to_win:
		if lost > 0:
			ways = ways * (rounds_to_win - 1 + lost) / lost
		total += ways * pow(p, rounds_to_win) * pow(1.0 - p, lost)
	return total


## Team A's chance of winning the match.
static func team_a_win_chance(match_: LeagueMatch) -> float:
	return match_win_chance(round_win_chance(team_rating(match_.team_a), team_rating(match_.team_b)), match_.rounds_to_win)


## Plays the match out round by round with PaperFight, and records the
## result with the box score from those rounds. Each team fields the lineup
## given (lead first), or its best heroes if none is given. With
## `forced_winner` (debug), that team wins the match: the other side never
## gets the round that would decide it.
static func simulate(match_: LeagueMatch, rng: RandomNumberGenerator,
		lineup_a: Array[Hero] = [], lineup_b: Array[Hero] = [], forced_winner: Team = null) -> void:
	if lineup_a.is_empty():
		lineup_a = pick_lineup(match_.team_a)
	if lineup_b.is_empty():
		lineup_b = pick_lineup(match_.team_b)
	var box := BoxScore.new()
	var rounds_a := 0
	var rounds_b := 0
	while not match_.is_decided(rounds_a, rounds_b):
		var result := PaperFight.play_round(lineup_a, lineup_b, rng)
		var a_won := result.winner == PaperFight.Side.A
		var forced := false
		if forced_winner != null and a_won != (forced_winner == match_.team_a) \
				and (rounds_a if a_won else rounds_b) + 1 >= match_.rounds_to_win:
			a_won = not a_won
			forced = true
		if a_won:
			rounds_a += 1
		else:
			rounds_b += 1
		for f: PaperFight.Fighter in result.fighters:
			var line := box.line_for(f.hero, match_.team_a if f.side == PaperFight.Side.A else match_.team_b)
			line.damage_dealt += f.dealt
			line.damage_taken += f.taken
			line.healing += f.healing
			# A forced round didn't end the way it was fought.
			if not forced:
				line.knockouts += int(f.config.knockout)
				line.flawless += int(f.config.flawless)
			line.best_combo = maxi(line.best_combo, f.best_combo)
			line.assisted = line.assisted or f.config.assisted
			line.assist_utility += f.config.assist_utility
			line.add_mastery(f.config.mastery_points)
			line.was_lead = f.is_active
	box.pick_mvp(match_.team_a if rounds_a > rounds_b else match_.team_b)
	match_.record_result(rounds_a, rounds_b, box)
