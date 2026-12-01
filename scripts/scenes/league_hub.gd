class_name LeagueHub
extends Node

@export var skirmish_scene: PackedScene
@export var enemy_preview_scene: PackedScene
@export var hero_exp_gain_panel_scene: PackedScene

@onready var _hub_layer: CanvasLayer = $HubLayer
@onready var _results_layer: CanvasLayer = $ResultsLayer
@onready var _round_label: Label = %RoundLabel
@onready var _standings: GridContainer = %Standings
@onready var _round_pairings: VBoxContainer = %RoundPairings
@onready var _player_heroes: HBoxContainer = %PlayerHeroes
@onready var _opponent_label: Label = %OpponentLabel
@onready var _opponent_heroes: HBoxContainer = %OpponentHeroes
@onready var _play_button: Button = %PlayButton
@onready var _result_label: Label = %ResultLabel
@onready var _hero_exp_bars: VBoxContainer = %HeroExpBars
@onready var _continue_button: Button = %ContinueButton

var _skirmish: Skirmish

func _ready() -> void:
	_play_button.pressed.connect(_on_play_pressed)
	_continue_button.pressed.connect(_on_continue_pressed)
	_results_layer.hide()
	_refresh()

func _refresh() -> void:
	var league: League = GameVariables.league
	_hub_layer.show()
	_clear(_standings)
	_clear(_round_pairings)
	_clear(_player_heroes)
	_clear(_opponent_heroes)
	for header in ["Team", "W", "L"]:
		_add_label(_standings, header)
	for team in league.get_standings():
		_add_label(_standings, team.team_name)
		_add_label(_standings, str(team.wins))
		_add_label(_standings, str(team.losses))
	league.player_team.heal_all()
	_add_hero_previews(league.player_team, _player_heroes)

	if league.is_season_over():
		_round_label.text = "Season over"
		_opponent_label.text = ""
		_play_button.text = "New season"
		return

	_round_label.text = "Round %d / %d" % [league.curr_round + 1, league.schedule.size()]
	for pairing in league.get_round_pairings():
		_add_label(_round_pairings, "%s vs %s" % [pairing[0].team_name, pairing[1].team_name])
	var opponent := league.get_player_opponent()
	if opponent == null:
		_opponent_label.text = "Bye this round"
		_play_button.text = "Sim round"
	else:
		opponent.heal_all()
		_opponent_label.text = "Next: %s" % opponent.team_name
		_add_hero_previews(opponent, _opponent_heroes)
		_play_button.text = "Play match"

func _on_play_pressed() -> void:
	var league: League = GameVariables.league
	if league.is_season_over():
		league.new_season()
		_refresh()
		return
	var opponent := league.get_player_opponent()
	if opponent == null:
		league.finish_round(false)
		_refresh()
		return
	_start_match(opponent)

func _start_match(opponent: LeagueTeam) -> void:
	var heroes: Array[EntityConfig] = GameVariables.league.player_team.heroes
	_skirmish = skirmish_scene.instantiate() as Skirmish
	_skirmish.hero_configs = heroes.slice(0, 1)
	_skirmish.bench_configs = heroes.slice(1)
	_skirmish.villain_configs = opponent.heroes.slice(0, 1)
	_skirmish.villain_bench_configs = opponent.heroes.slice(1)
	_skirmish.finished.connect(_on_skirmish_finished)
	_hub_layer.hide()
	add_child(_skirmish)

func _on_skirmish_finished(winner: EntityConfig.EntityType) -> void:
	var player_won := winner == EntityConfig.EntityType.HERO
	_skirmish.queue_free()
	_skirmish = null
	var league: League = GameVariables.league
	league.finish_round(player_won)

	_result_label.text = "Victory!" if player_won else "Defeat..."
	_clear(_hero_exp_bars)
	var exp_gain := League.WIN_EXP if player_won else League.LOSS_EXP
	for hero in league.player_team.heroes:
		var panel := hero_exp_gain_panel_scene.instantiate() as HeroExpGainPanel
		_hero_exp_bars.add_child(panel)
		panel.configure(hero)
		panel.setup_reward(exp_gain)
		if panel.did_level_up:
			league.leveled_up_heroes.append(hero)
	_results_layer.show()

func _on_continue_pressed() -> void:
	_results_layer.hide()
	if not GameVariables.league.leveled_up_heroes.is_empty():
		get_tree().change_scene_to_file("res://scenes/level_up.tscn")
	else:
		_refresh()

func _add_hero_previews(team: LeagueTeam, container: HBoxContainer) -> void:
	for hero in team.heroes:
		var preview := enemy_preview_scene.instantiate() as EnemyPreview
		container.add_child(preview)
		preview.configure(hero)

func _add_label(container: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	container.add_child(label)

func _clear(container: Container) -> void:
	for c in container.get_children():
		c.queue_free()
