class_name LeagueMatch
extends RefCounted

## One scheduled match between two teams, and its result once played.
## Regular-season matches are best of 3 rounds (first to 2); post-season
## matches are best of 5 (first to 3).

## Rounds needed to win a regular-season match (best of 3).
const ROUNDS_TO_WIN := 2
## Rounds needed to win a post-season match (best of 5).
const POST_SEASON_ROUNDS_TO_WIN := 3

## 1-based, to match the UI ("Week 8").
var week := 0
var team_a: Team
var team_b: Team
## Rounds needed to win this match.
var rounds_to_win := ROUNDS_TO_WIN
var rounds_a := 0
var rounds_b := 0
var is_played := false
## Per-hero numbers, set when the match is recorded.
var box_score: BoxScore
## Mastery each move earned in the match (MasteryRules.Award), set when it's recorded.
var mastery_awards: Array = []
## EXP each hero earned in the match (LevelRules.Award), set when it's recorded.
var level_awards: Array = []


static func create(week_: int, team_a_: Team, team_b_: Team, rounds_to_win_ := ROUNDS_TO_WIN) -> LeagueMatch:
	var match_ := LeagueMatch.new()
	match_.week = week_
	match_.team_a = team_a_
	match_.team_b = team_b_
	match_.rounds_to_win = rounds_to_win_
	return match_


## The most rounds the match can take: 3 for best of 3, 5 for best of 5.
func max_rounds() -> int:
	return rounds_to_win * 2 - 1


## Records a finished match. Returns false (and records nothing) if the
## score isn't a valid result for this match's length.
func record_result(rounds_a_: int, rounds_b_: int, box_score_: BoxScore = null) -> bool:
	if not is_valid_score(rounds_a_, rounds_b_):
		push_error("Invalid best-of-%d score %d-%d" % [max_rounds(), rounds_a_, rounds_b_])
		return false
	rounds_a = rounds_a_
	rounds_b = rounds_b_
	box_score = box_score_
	is_played = true
	return true


func is_valid_score(a: int, b: int) -> bool:
	return (a == rounds_to_win and b >= 0 and b < rounds_to_win) \
		or (b == rounds_to_win and a >= 0 and a < rounds_to_win)


## Whether either team has won enough rounds to take the match.
func is_decided(a: int, b: int) -> bool:
	return a >= rounds_to_win or b >= rounds_to_win


func involves(team: Team) -> bool:
	return team_a == team or team_b == team


## The other team in the match, or null if `team` isn't playing.
func opponent_of(team: Team) -> Team:
	if team == team_a:
		return team_b
	if team == team_b:
		return team_a
	return null


## Null until the match is played.
func winner() -> Team:
	if not is_played:
		return null
	return team_a if rounds_a > rounds_b else team_b


## Null until the match is played.
func loser() -> Team:
	if not is_played:
		return null
	return team_b if rounds_a > rounds_b else team_a


func rounds_won_by(team: Team) -> int:
	if team == team_a:
		return rounds_a
	if team == team_b:
		return rounds_b
	return 0


func rounds_lost_by(team: Team) -> int:
	if team == team_a:
		return rounds_b
	if team == team_b:
		return rounds_a
	return 0
