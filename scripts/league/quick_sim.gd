class_name QuickSim
extends RefCounted

## Decides matches nobody watches. Each team fields its best heroes (as
## many as the tier's fight size), and every round is played out by
## PaperFight, a quick model of a real skirmish, so results and box scores
## come from the heroes' actual stats and moves.
##
## The ratings below are a rough guide only: they pick AI lineups and give
## the season tester its odds. They don't decide matches. (The weights are
## placeholders; every stat counts equally.)

# TUNE: how much each stat counts toward a hero's rating. Equal for now.
const STAT_WEIGHTS := {
	Hero.Stat.LAUNCH: 1.0,
	Hero.Stat.HITSTUN: 1.0,
	Hero.Stat.DASH: 1.0,
	Hero.Stat.DEFENSE: 1.0,
	Hero.Stat.RECOVERY: 1.0,
	Hero.Stat.VITALITY: 1.0,
}

# TUNE: the rating gap that gives the stronger team a 73% chance to win a
# round (it's the scale of a logistic curve). Smaller means more predictable.
const ROUND_RATING_SCALE := 1.5


## A hero's weighted average stat.
static func hero_rating(hero: Hero) -> float:
	var total := 0.0
	var weight_sum := 0.0
	for stat in Hero.Stat.values():
		total += League.fight_stat(hero, stat) * STAT_WEIGHTS[stat]
		weight_sum += STAT_WEIGHTS[stat]
	return total / weight_sum


## The heroes a team fields: its highest-rated healthy heroes, as many as
## the tier's fight size (injured ones only if it's short). The first one is
## the lead.
static func pick_lineup(team: Team, tier: LeagueTier.Tier) -> Array[Hero]:
	var heroes: Array[Hero] = team.roster.duplicate()
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool:
		var a_hurt := League.is_injured(a)
		if a_hurt != League.is_injured(b):
			return not a_hurt
		return hero_rating(a) > hero_rating(b))
	return heroes.slice(0, LeagueTier.fight_size(tier))


## Average rating of the team's best lineup. 0 for an empty roster.
static func team_rating(team: Team, tier: LeagueTier.Tier) -> float:
	return lineup_rating(pick_lineup(team, tier))


## Average rating of the heroes in a lineup. 0 for an empty one.
static func lineup_rating(lineup: Array[Hero]) -> float:
	if lineup.is_empty():
		return 0.0
	var total := 0.0
	for hero in lineup:
		total += hero_rating(hero)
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
static func team_a_win_chance(match_: LeagueMatch, tier: LeagueTier.Tier) -> float:
	return match_win_chance(round_win_chance(team_rating(match_.team_a, tier), team_rating(match_.team_b, tier)), match_.rounds_to_win)


## Plays the match out round by round with PaperFight, and records the
## result with the box score from those rounds. Each team fields the lineup
## given (lead first), or its best heroes if none is given.
static func simulate(match_: LeagueMatch, tier: LeagueTier.Tier, rng: RandomNumberGenerator,
		lineup_a: Array[Hero] = [], lineup_b: Array[Hero] = []) -> void:
	if lineup_a.is_empty():
		lineup_a = pick_lineup(match_.team_a, tier)
	if lineup_b.is_empty():
		lineup_b = pick_lineup(match_.team_b, tier)
	var box := BoxScore.new()
	var rounds_a := 0
	var rounds_b := 0
	while not match_.is_decided(rounds_a, rounds_b):
		var result := PaperFight.play_round(lineup_a, lineup_b, rng)
		if result.winner == PaperFight.Side.A:
			rounds_a += 1
		else:
			rounds_b += 1
		for f: PaperFight.Fighter in result.fighters:
			var line := box.line_for(f.hero, match_.team_a if f.side == PaperFight.Side.A else match_.team_b)
			line.damage_dealt += f.dealt
			line.damage_taken += f.taken
			line.healing += f.healing
			line.best_combo = maxi(line.best_combo, f.best_combo)
	box.pick_mvp(match_.team_a if rounds_a > rounds_b else match_.team_b)
	match_.record_result(rounds_a, rounds_b, box)
