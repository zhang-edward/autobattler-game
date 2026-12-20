class_name LeagueHistory
extends RefCounted

## Everything the History tab shows: each finished season's champion, team
## records and awards, and the Pro League's record book. League adds a
## season when its final has been played. Heroes and teams are kept by
## reference, so winners stay listed after they've left.
##
## Each league counts its seasons from 1, and starts when the player gets
## there.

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
	var tier: LeagueRules.Tier
	## Null for Manager of the Year.
	var hero: Hero
	var record := Vector2i.ZERO


## Oldest first, in every league the player has been in.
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
		win.tier = past.tier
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
