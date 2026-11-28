class_name League
extends RefCounted

const TEAM_NAMES := ["Team 1", "Team 2", "Team 3", "Team 4", "Team 5"]
const OPPONENT_LEVELS := [2, 3, 4, 5]
const TEAM_SIZE := 3
const WIN_EXP := 50
const LOSS_EXP := 25
const SIM_NOISE := 0.15

var teams: Array[LeagueTeam] = []
var player_team: LeagueTeam
var schedule: Array[Array] = []
var curr_round := 0
var leveled_up_heroes: Array[EntityConfig] = []

func _init(player_heroes: Array[EntityConfig]) -> void:
	player_team = LeagueTeam.new(TEAM_NAMES[0], player_heroes)
	teams.append(player_team)
	for i in OPPONENT_LEVELS.size():
		var heroes: Array[EntityConfig] = []
		heroes.assign(EntityGenerator.generate_enemy_config_at_level(OPPONENT_LEVELS[i], TEAM_SIZE))
		teams.append(LeagueTeam.new(TEAM_NAMES[i + 1], heroes))
	new_season()

func new_season() -> void:
	for team in teams:
		team.wins = 0
		team.losses = 0
	curr_round = 0
	_build_schedule()

func _build_schedule() -> void:
	schedule.clear()
	var slots: Array[LeagueTeam] = teams.duplicate()
	slots.shuffle()
	if slots.size() % 2 == 1:
		slots.append(null)
	var half := int(slots.size() / 2.0)
	for r in slots.size() - 1:
		var pairings: Array = []
		for i in half:
			var home := slots[i]
			var away := slots[slots.size() - 1 - i]
			if home != null and away != null:
				pairings.append([home, away])
		schedule.append(pairings)
		slots.insert(1, slots.pop_back())

func is_season_over() -> bool:
	return curr_round >= schedule.size()

func get_round_pairings() -> Array:
	return schedule[curr_round]

func get_player_opponent() -> LeagueTeam:
	for pairing in get_round_pairings():
		if pairing[0] == player_team:
			return pairing[1]
		if pairing[1] == player_team:
			return pairing[0]
	return null

func finish_round(player_won: bool) -> void:
	for pairing in get_round_pairings():
		var home: LeagueTeam = pairing[0]
		var away: LeagueTeam = pairing[1]
		var home_won: bool
		if home == player_team:
			home_won = player_won
		elif away == player_team:
			home_won = not player_won
		else:
			home_won = _sim_score(home) >= _sim_score(away)
		var winner := home if home_won else away
		var loser := away if home_won else home
		winner.wins += 1
		loser.losses += 1
	curr_round += 1

func _sim_score(team: LeagueTeam) -> float:
	return team.get_stat_total() * randf_range(1.0 - SIM_NOISE, 1.0 + SIM_NOISE)

func get_standings() -> Array[LeagueTeam]:
	var sorted := teams.duplicate()
	sorted.sort_custom(func(a: LeagueTeam, b: LeagueTeam): return a.wins > b.wins or (a.wins == b.wins and teams.find(a) < teams.find(b)))
	return sorted
