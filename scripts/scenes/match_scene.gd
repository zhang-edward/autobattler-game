class_name MatchScene
extends Node

## Plays the player's current league match: best of 3 rounds (best of 5 in
## the post-season), each one a Skirmish. Records the result and box score in League, then Continue
## finishes the week (or post-season round) and returns to the season hub.
##
## The player fields the lead and supports picked on the match preview; the
## opponent fields its best heroes (League.lineup_for). Placeholder results
## UI until the results screen (M3 chunk 4).

const SEASON_HUB := "res://scenes/season_hub.tscn"

const ROUND_BANNER_SECONDS := 1.2
const ROUND_RESULT_SECONDS := 2.0
const UI_LAYER := 20
const DARK_PANEL := preload("res://prefabs/styles/dark_panel.tres")

@export var skirmish_scene: PackedScene

var _match: LeagueMatch
var _player: Team
var _opponent: Team
var _player_lineup: Array[Hero] = []
var _opponent_lineup: Array[Hero] = []
var _player_rounds := 0
var _opponent_rounds := 0
var _round := 0
var _skirmish: Skirmish
## Every hero's numbers, summed over the rounds.
var _box := BoxScore.new()

var _ui_root: Control
var _banner: Label
var _panel: PanelContainer
var _panel_title: Label
var _panel_body: Label
var _panel_button: Button


func _ready() -> void:
	_build_ui()
	if League.teams.is_empty():
		League.new_game()
	_advance_to_player_match()
	_match = League.player_match()
	if _match == null:
		_show_season_over()
		return
	_player = League.player_team()
	_opponent = _match.opponent_of(_player)
	_player_lineup = League.lineup_for(_player)
	_opponent_lineup = League.lineup_for(_opponent)
	_start_round()


## Sims ahead until the player has a match to play or the season is over
## (the player missed the post-season or was knocked out).
func _advance_to_player_match() -> void:
	while League.phase != League.Phase.SEASON_OVER and League.player_match() == null:
		League.sim_next()


func _start_round() -> void:
	_round += 1
	_show_banner("ROUND %d" % _round)
	await get_tree().create_timer(ROUND_BANNER_SECONDS).timeout
	_banner.hide()
	_skirmish = skirmish_scene.instantiate() as Skirmish
	_skirmish.configure(_player_lineup, _opponent_lineup)
	_skirmish.set_round_info(_round, _player_rounds, _opponent_rounds, _match.rounds_to_win)
	_skirmish.finished.connect(_on_round_finished)
	add_child(_skirmish)


func _on_round_finished(winner: Skirmish.Side) -> void:
	var player_won := winner == Skirmish.Side.A
	if player_won:
		_player_rounds += 1
	else:
		_opponent_rounds += 1
	_show_banner("%s take the round!" % (_player if player_won else _opponent).team_name)
	await get_tree().create_timer(ROUND_RESULT_SECONDS).timeout
	_add_round_to_box_score()
	_skirmish.queue_free()
	_skirmish = null
	if _match.is_decided(_player_rounds, _opponent_rounds):
		_finish_match()
	else:
		_start_round()


func _add_round_to_box_score() -> void:
	for entity in _skirmish.all_entities():
		var config := entity.entity_config
		var team := _player if entity.side == Skirmish.Side.A else _opponent
		var line := _box.line_for(config.hero, team)
		line.damage_dealt += config.damage_dealt
		line.damage_taken += config.damage_taken
		line.healing += config.healing
		line.best_combo = maxi(line.best_combo, config.best_combo)
		line.assisted = line.assisted or config.assisted
		line.was_lead = entity == _skirmish.active_for(entity.side)


func _finish_match() -> void:
	_banner.hide()
	var won := _player_rounds > _opponent_rounds
	_box.pick_mvp(_player if won else _opponent)
	League.record_player_result(_player_rounds, _opponent_rounds, _box)
	var results := ResultsScreen.create(_match)
	results.continue_pressed.connect(_leave_to_hub.bind(NavBar.Tab.NEXT_MATCH))
	results.standings_pressed.connect(_leave_to_hub.bind(NavBar.Tab.STANDINGS))
	_ui_root.add_child(results)


## Finishes the week (or post-season round) and goes back to the hub.
func _leave_to_hub(tab: NavBar.Tab) -> void:
	League.sim_next()
	SeasonHub.start_tab = tab
	get_tree().change_scene_to_file(SEASON_HUB)


func _show_season_over() -> void:
	var champion := League.bracket.champion() if League.bracket != null else null
	var body := "Champion: %s" % champion.team_name if champion != null else ""
	if champion == League.player_team():
		body += "\nThat's you!"
	var row := League.standings().row_for(League.player_team())
	if row != null:
		body += "\nYour regular season: %d–%d" % [row.wins, row.losses]
	_show_panel("Season over", body, "Back to title", func(): get_tree().change_scene_to_file("res://scenes/title.tscn"))


# ----- UI -----

func _match_label() -> String:
	if League.phase == League.Phase.POST_SEASON:
		return League.bracket.round_name(League.bracket.current_round_index())
	return "Week %d" % League.current_week


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.show()


func _show_panel(title: String, body: String, button_text: String, on_pressed: Callable) -> void:
	_panel_title.text = title
	_panel_body.text = body
	_panel_button.text = button_text
	_panel_button.pressed.connect(on_pressed, CONNECT_ONE_SHOT)
	_panel.show()
	_panel_button.grab_focus()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = UI_LAYER
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_ui_root = root

	# Round announcements, in the gold italic of the HUD's VS.
	_banner = UIStyle.label("", 72, UIStyle.GOLD, 700, true)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.add_theme_color_override("font_outline_color", Color(UIStyle.BG, 0.9))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.hide()
	root.add_child(_banner)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", DARK_PANEL)
	_panel.custom_minimum_size = Vector2(600.0, 0.0)
	_panel.hide()
	center.add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	margin.add_child(vbox)
	_panel_title = Label.new()
	_panel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_title.add_theme_font_size_override("font_size", 48)
	vbox.add_child(_panel_title)
	_panel_body = Label.new()
	_panel_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_body.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_panel_body)
	_panel_button = Button.new()
	_panel_button.custom_minimum_size = Vector2(240.0, 56.0)
	_panel_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_button.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_panel_button)
