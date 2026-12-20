class_name LeagueHistory
extends RefCounted

## Everything the History tab shows: each finished season's champion, team
## records and awards, and the Pro League's record book. League adds a
## season when its final has been played. Heroes and teams are kept by
## reference, so winners stay listed after they've left.
##
## The Pro League is made when the player is promoted to it, so its past is
## invented then (invent_past): the seasons it played while the player was
## climbing.

## The awards tracked here, in display order.
const AWARDS := {
	"mvp": "MVP",
	"manager": "Manager of the Year",
	"defender": "Defender of the Year",
	"attacker": "Attacker of the Year",
	"assister": "Assister of the Year",
}
## The record book, in display order. Hero records are for one season.
const RECORDS := {
	"damage": "Most damage in a season",
	"knockouts": "Most knockouts in a season",
	"mvps": "Most match MVPs in a season",
	"assist_utility": "Most assist utility in a season",
	"defense": "Least damage taken per fight",
	"flawless": "Most flawless rounds in a season",
	"combo": "Longest combo",
	"best_record": "Best record",
	"win_streak": "Longest win streak",
	"titles_in_a_row": "Most titles in a row",
}


class Season:
	extends RefCounted

	var number := 1
	var tier: LeagueRules.Tier
	var champion: Team
	var runner_up: Team
	## Rounds the champion won and lost in the final.
	var final_score := Vector2i.ZERO
	## Each team's regular-season wins and losses.
	var team_records: Dictionary[Team, Vector2i] = {}
	## Award -> {team, hero} (no hero for manager).
	var awards := {}


## One award a team has won.
class Win:
	extends RefCounted

	var season := 1
	## Null for Manager of the Year.
	var hero: Hero
	var record := Vector2i.ZERO


## Oldest first, in every league the player has been in (plus the Pro
## League's invented past).
var seasons: Array[Season] = []
## Pro League records: key -> {value, season, team, hero (hero records)}.
## `value` is an int, or wins and losses for best_record.
var records := {}
## Wins in a row going into the next match, carried between Pro seasons.
var _win_streaks: Dictionary[Team, int] = {}
var _titles_in_a_row := 0


func clear() -> void:
	seasons.clear()
	records.clear()
	_win_streaks.clear()
	_titles_in_a_row = 0


# ----- reading it -----

## The Pro League's finished seasons, newest first.
func pro_seasons() -> Array[Season]:
	var result: Array[Season] = []
	for past in seasons:
		if past.tier == LeagueRules.Tier.PRO:
			result.push_front(past)
	return result


## The seasons `team` won the title in `tier`, oldest first.
func titles(team: Team, tier := LeagueRules.Tier.PRO) -> Array[int]:
	var result: Array[int] = []
	for past in seasons:
		if past.tier == tier and past.champion == team:
			result.append(past.number)
	return result


## Every time `team` won `award` (a key of AWARDS), newest first.
func award_wins(team: Team, award: String) -> Array[Win]:
	var result: Array[Win] = []
	for past in seasons:
		var entry: Dictionary = past.awards.get(award, {})
		if entry.get("team") != team:
			continue
		var win := Win.new()
		win.season = past.number
		win.hero = entry.get("hero")
		win.record = past.team_records.get(team, Vector2i.ZERO)
		result.push_front(win)
	return result


## Regular-season wins and losses over every finished Pro season.
func pro_record(team: Team) -> Vector2i:
	var total := Vector2i.ZERO
	for past in seasons:
		if past.tier == LeagueRules.Tier.PRO:
			total += past.team_records.get(team, Vector2i.ZERO)
	return total


# ----- adding a season -----

## Records League's season, once its final has been played.
func add_finished_season() -> void:
	var past := Season.new()
	past.number = League.season
	past.tier = League.tier
	past.champion = League.bracket.champion()
	past.runner_up = League.bracket.runner_up()
	var final_match: LeagueMatch = League.bracket.current_round()[0]
	past.final_score = Vector2i(final_match.rounds_won_by(past.champion), final_match.rounds_lost_by(past.champion))
	for row in League.standings().rows:
		past.team_records[row.team] = Vector2i(row.wins, row.losses)
	var awards := League.season_awards()
	for award in AWARDS:
		if awards.has(award):
			past.awards[award] = awards[award]
	seasons.append(past)
	if past.tier != LeagueRules.Tier.PRO:
		return
	for team in League.teams:
		for hero in team.roster:
			_check_hero_records(hero, team, past.number)
	var matches: Array[LeagueMatch] = League.schedule.all_matches().duplicate()
	matches.sort_custom(func(a: LeagueMatch, b: LeagueMatch) -> bool: return a.week < b.week)
	matches.append_array(League.bracket.all_matches())
	for match_ in matches:
		if match_.is_played:
			_count_streak(match_.winner(), match_.loser(), past.number)
	_check_team_records(past)


func _check_hero_records(hero: Hero, team: Team, season: int) -> void:
	var stats := hero.season_stats
	_check("damage", stats.damage_dealt, season, team, hero)
	_check("knockouts", stats.knockouts, season, team, hero)
	_check("flawless", stats.flawless, season, team, hero)
	_check("mvps", stats.mvps, season, team, hero)
	_check("assist_utility", roundi(stats.assist_utility), season, team, hero)
	_check("combo", stats.best_combo, season, team, hero)
	if stats.lead_fights >= League.MIN_FIGHTS_FOR_AWARDS:
		_check("defense", stats.avg_damage_taken_as_lead(), season, team, hero, true)


func _count_streak(winner: Team, loser: Team, season: int) -> void:
	_win_streaks[winner] = _win_streaks.get(winner, 0) + 1
	_win_streaks[loser] = 0
	_check("win_streak", _win_streaks[winner], season, winner)


func _check_team_records(past: Season) -> void:
	for team in past.team_records:
		var record := past.team_records[team]
		var best: Vector2i = records["best_record"]["value"] if records.has("best_record") else Vector2i(-1, 0)
		if record.x - record.y > best.x - best.y or best.x < 0:
			records["best_record"] = {"value": record, "season": past.number, "team": team}
	var pro := pro_seasons()
	var repeat := pro.size() > 1 and pro[1].champion == past.champion
	_titles_in_a_row = _titles_in_a_row + 1 if repeat else 1
	# One title isn't a run.
	if _titles_in_a_row > 1:
		_check("titles_in_a_row", _titles_in_a_row, past.number, past.champion)


## Makes `value` the record if it beats the one that stands (a tie doesn't).
func _check(key: String, value: int, season: int, team: Team, hero: Hero = null, lowest := false) -> void:
	if value <= 0:
		return
	if records.has(key):
		var best: int = records[key]["value"]
		if value >= best if lowest else value <= best:
			return
	records[key] = {"value": value, "season": season, "team": team, "hero": hero}


# ----- the invented past -----

# TUNE: how much a team's strength moves between seasons, in rating points
# (QuickSim.team_rating), how much of that carries over to the next, and how
# far past teams were from the league's average compared with today's.
# Set so wins are spread like a simmed season's (the best team wins 13-15).
const PAST_RATING_SPREAD := 0.8
const PAST_RATING_CARRY := 0.6
const PAST_RATING_SHARE := 0.3
# TUNE: the chance a past award went to a hero who's still on the team,
# for the latest season; it halves every season further back.
const PAST_CURRENT_HERO_CHANCE := 0.8
## Former stars made up for each team.
const PAST_STARS := 3
# TUNE: the season-leading numbers of past seasons, from simmed Pro seasons
# (a little under them, so the player has a fair shot at the records).
const PAST_DAMAGE := Vector2i(16500, 20500)
const PAST_KNOCKOUTS := Vector2i(7, 13)
const PAST_FLAWLESS := Vector2i(1, 3)
const PAST_MVPS := Vector2i(12, 15)
const PAST_ASSIST_UTILITY := Vector2i(5500, 7500)
const PAST_DEFENSE := Vector2i(610, 720)
const PAST_COMBO := Vector2i(14, 20)


## Invents the seasons from 1 up to (not including) `before` for a newly
## made Pro League. The player's team wasn't in it yet: a weak team that has
## since dropped out had its place.
func invent_past(teams: Array[Team], before: int, rng: RandomNumberGenerator) -> void:
	var rivals: Array[Team] = teams.filter(func(team: Team) -> bool: return not team.is_player)
	if rivals.is_empty():
		return
	var today := {}
	var average := 0.0
	var former := {}
	for team in rivals:
		today[team] = QuickSim.team_rating(team)
		average += today[team] / rivals.size()
		former[team] = _invent_stars(rng)
	var drift := {}
	for number in range(1, before):
		var ratings := {}
		for team in rivals:
			drift[team] = drift.get(team, 0.0) * PAST_RATING_CARRY + rng.randfn(0.0, PAST_RATING_SPREAD)
			ratings[team] = lerpf(average, today[team], PAST_RATING_SHARE) + drift[team]
		_invent_season(number, before - number, rivals, ratings, average, former, rng)


static func _invent_stars(rng: RandomNumberGenerator) -> Array[Hero]:
	var stars: Array[Hero] = []
	var used_names := {}
	for team in League.teams:
		for hero in team.roster:
			used_names[hero.hero_name] = true
	for i in PAST_STARS:
		stars.append(LeagueGenerator.generate_hero(rng, used_names))
	return stars


func _invent_season(number: int, seasons_ago: int, rivals: Array[Team], ratings: Dictionary, average: float,
		former: Dictionary, rng: RandomNumberGenerator) -> void:
	var past := Season.new()
	past.number = number
	past.tier = LeagueRules.Tier.PRO
	for team in rivals:
		past.team_records[team] = Vector2i.ZERO
	var play := func(a: Team, b_rating: float, rounds_to_win: int) -> bool:
		return rng.randf() < QuickSim.match_win_chance(QuickSim.round_win_chance(ratings[a], b_rating), rounds_to_win)
	for i in rivals.size():
		for j in range(i + 1, rivals.size()):
			var won: bool = play.call(rivals[i], ratings[rivals[j]], LeagueMatch.ROUNDS_TO_WIN)
			past.team_records[rivals[i]] += Vector2i(1, 0) if won else Vector2i(0, 1)
			past.team_records[rivals[j]] += Vector2i(0, 1) if won else Vector2i(1, 0)
		var beat_weak_team: bool = play.call(rivals[i], average - 2.0, LeagueMatch.ROUNDS_TO_WIN)
		past.team_records[rivals[i]] += Vector2i(1, 0) if beat_weak_team else Vector2i(0, 1)

	var order := rivals.duplicate()
	order.sort_custom(func(a: Team, b: Team) -> bool:
		if past.team_records[a].x != past.team_records[b].x:
			return past.team_records[a].x > past.team_records[b].x
		return a.team_name < b.team_name)
	# No made-up perfect season: that record could never be beaten. Third
	# place gets the win, as second might have lost only this one.
	if past.team_records[order[0]].y == 0:
		past.team_records[order[0]] += Vector2i(-1, 1)
		past.team_records[order[2]] += Vector2i(1, -1)
	var left: Array[Team] = []
	for pair: Vector2i in Bracket.FIRST_ROUND_SEEDS[LeagueRules.playoff_teams(past.tier)]:
		left.append(order[pair.x - 1])
		left.append(order[pair.y - 1])
	while left.size() > 1:
		var winners: Array[Team] = []
		for i in range(0, left.size(), 2):
			var first_won: bool = play.call(left[i], ratings[left[i + 1]], LeagueMatch.POST_SEASON_ROUNDS_TO_WIN)
			winners.append(left[i] if first_won else left[i + 1])
			if left.size() == 2:
				past.runner_up = left[i + 1] if first_won else left[i]
		left = winners
	past.champion = left[0]
	past.final_score = Vector2i(LeagueMatch.POST_SEASON_ROUNDS_TO_WIN, rng.randi_range(0, LeagueMatch.POST_SEASON_ROUNDS_TO_WIN - 1))
	seasons.append(past)

	past.awards["manager"] = {"team": order[0]}
	for award in ["mvp", "defender", "attacker", "assister"]:
		# Mostly from the better teams.
		var team: Team = order[mini(rng.randi_range(0, 7), rng.randi_range(0, 7))]
		var stars: Array[Hero] = former[team]
		if rng.randf() < PAST_CURRENT_HERO_CHANCE * pow(0.5, seasons_ago - 1):
			stars = team.roster
		past.awards[award] = {"team": team, "hero": stars[rng.randi() % stars.size()]}
	var pick := func(award: String, key: String, range_: Vector2i, lowest := false) -> void:
		var entry: Dictionary = past.awards[award]
		_check(key, rng.randi_range(range_.x, range_.y), number, entry["team"], entry["hero"], lowest)
	pick.call("attacker", "damage", PAST_DAMAGE)
	pick.call("attacker", "knockouts", PAST_KNOCKOUTS)
	pick.call("defender", "flawless", PAST_FLAWLESS)
	pick.call("mvp", "mvps", PAST_MVPS)
	pick.call("assister", "assist_utility", PAST_ASSIST_UTILITY)
	pick.call("defender", "defense", PAST_DEFENSE, true)
	var combo_team: Team = order[rng.randi_range(0, order.size() - 1)]
	var combo_stars: Array[Hero] = former[combo_team]
	_check("combo", rng.randi_range(PAST_COMBO.x, PAST_COMBO.y), number, combo_team, combo_stars[rng.randi() % combo_stars.size()])
	_check("win_streak", clampi(past.team_records[order[0]].x - rng.randi_range(1, 4), 4, 13), number, order[0])
	_check_team_records(past)
