class_name QuickSim
extends RefCounted

## Decides matches nobody watches, from team stats.
##
## Each team fields its best heroes (as many as the tier's fight size). Their
## average rating is the team rating. The rating gap sets the chance of
## winning each round, and rounds are rolled until one team has won two.
##
## The numbers here are placeholders (every stat counts equally). TODO: tune
## them so quick-sim results match SkirmishRunner results. A first pass found
## +6 in one stat (6 -> 12) too small to show in 20 1v1 fights; measure with
## bigger gaps (+12) and more fights.

# TUNE: how much each stat counts toward a hero's rating. Equal for now.
const STAT_WEIGHTS := {
	Hero.Stat.STRENGTH: 1.0,
	Hero.Stat.SKILL: 1.0,
	Hero.Stat.AGILITY: 1.0,
	Hero.Stat.VITALITY: 1.0,
	Hero.Stat.DEFENSE: 1.0,
}

# TUNE: the rating gap that gives the stronger team a 73% chance to win a
# round (it's the scale of a logistic curve). Smaller means more predictable.
const ROUND_RATING_SCALE := 1.5


## A hero's weighted average stat.
static func hero_rating(hero: Hero) -> float:
	var total := 0.0
	var weight_sum := 0.0
	for stat in Hero.Stat.values():
		total += hero.get_stat(stat) * STAT_WEIGHTS[stat]
		weight_sum += STAT_WEIGHTS[stat]
	return total / weight_sum


## The heroes a team fields: its highest-rated heroes, as many as the
## tier's fight size. The first one is the lead.
static func pick_lineup(team: Team, tier: LeagueTier.Tier) -> Array[Hero]:
	var heroes: Array[Hero] = team.roster.duplicate()
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool: return hero_rating(a) > hero_rating(b))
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


## Plays the match out round by round and records the result, with a box
## score made up to fit it. Each team fields the lineup given (lead first),
## or its best heroes if none is given.
static func simulate(match_: LeagueMatch, tier: LeagueTier.Tier, rng: RandomNumberGenerator,
		lineup_a: Array[Hero] = [], lineup_b: Array[Hero] = []) -> void:
	if lineup_a.is_empty():
		lineup_a = pick_lineup(match_.team_a, tier)
	if lineup_b.is_empty():
		lineup_b = pick_lineup(match_.team_b, tier)
	var p := round_win_chance(lineup_rating(lineup_a), lineup_rating(lineup_b))
	var box := BoxScore.new()
	var rounds_a := 0
	var rounds_b := 0
	while not match_.is_decided(rounds_a, rounds_b):
		var a_won := rng.randf() < p
		if a_won:
			rounds_a += 1
		else:
			rounds_b += 1
		_sim_round_box_score(box, match_.team_a, lineup_a, match_.team_b, lineup_b, a_won, rng)
	box.pick_mvp(match_.team_a if rounds_a > rounds_b else match_.team_b)
	match_.record_result(rounds_a, rounds_b, box)


# ----- made-up box scores -----

# TUNE: the losing team deals this share of the winner's health in a round.
const LOSER_DAMAGE_SHARE := Vector2(0.35, 0.9)
# TUNE: chance per round that a Heal-assist hero tags in and heals, and how much.
const ASSIST_HEAL_CHANCE := 0.5
const ASSIST_HEAL_SHARE := 0.05  # Skirmish.ASSIST_HEAL_FRACTION
# TUNE: chance per round that a Psychic hero lands Mind Surge, and how much it heals.
const MIND_SURGE_CHANCE := 0.6
const MIND_SURGE_HEAL_SHARE := 0.12


static func _sim_round_box_score(box: BoxScore, team_a: Team, lineup_a: Array[Hero], team_b: Team,
		lineup_b: Array[Hero], a_won: bool, rng: RandomNumberGenerator) -> void:
	var health_a := _team_health(lineup_a)
	var health_b := _team_health(lineup_b)
	# The winner empties the loser's health; the loser gets part of the way.
	var dealt_by_a := health_b if a_won else roundi(health_a * rng.randf_range(LOSER_DAMAGE_SHARE.x, LOSER_DAMAGE_SHARE.y))
	var dealt_by_b := health_a if not a_won else roundi(health_b * rng.randf_range(LOSER_DAMAGE_SHARE.x, LOSER_DAMAGE_SHARE.y))
	_split_round(box, team_a, lineup_a, dealt_by_a, dealt_by_b, health_a, rng)
	_split_round(box, team_b, lineup_b, dealt_by_b, dealt_by_a, health_b, rng)


# Shares one side's damage dealt and taken, healing and combos among its heroes.
static func _split_round(box: BoxScore, team: Team, lineup: Array[Hero], dealt: int, taken: int,
		team_health: int, rng: RandomNumberGenerator) -> void:
	if lineup.is_empty():
		return
	var attack_weights: Array[float] = []
	var exposure_weights: Array[float] = []
	for hero in lineup:
		var attack := hero.get_stat(Hero.Stat.STRENGTH) + hero.get_stat(Hero.Stat.SKILL) + hero.get_stat(Hero.Stat.AGILITY) + 3
		attack_weights.append(attack * rng.randf_range(0.6, 1.4))
		exposure_weights.append(rng.randf_range(0.5, 1.5))
	var dealt_shares := _shares(dealt, attack_weights)
	var taken_shares := _shares(taken, exposure_weights)
	for i in lineup.size():
		var hero := lineup[i]
		var line := box.line_for(hero, team)
		line.damage_dealt += dealt_shares[i]
		line.damage_taken += taken_shares[i]
		if hero.assist == Hero.Assist.HEAL and rng.randf() < ASSIST_HEAL_CHANCE:
			line.healing += roundi(team_health * ASSIST_HEAL_SHARE)
		if hero.power_type == Hero.PowerType.PSYCHIC and rng.randf() < MIND_SURGE_CHANCE:
			line.healing += roundi(team_health * MIND_SURGE_HEAL_SHARE)
		var combo := rng.randi_range(2, 3 + hero.get_stat(Hero.Stat.AGILITY) / 3)
		line.best_combo = maxi(line.best_combo, combo)


static func _team_health(lineup: Array[Hero]) -> int:
	var total := 0
	for hero in lineup:
		total += CombatStats.max_health(hero.get_stat(Hero.Stat.VITALITY))
	return total


# Splits `total` in proportion to `weights`, as whole numbers that add up.
static func _shares(total: int, weights: Array[float]) -> Array[int]:
	var weight_sum := 0.0
	for w in weights:
		weight_sum += w
	var result: Array[int] = []
	var given := 0
	for i in weights.size():
		var share := total - given if i == weights.size() - 1 else floori(total * weights[i] / weight_sum)
		result.append(share)
		given += share
	return result
