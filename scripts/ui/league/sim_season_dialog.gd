class_name SimSeasonDialog
extends Control

## Debug builds only: the settings for Sim Season. Picks the player's
## regular-season record and how far they get in the post-season, or leaves
## either to the sim ("Any"). Remembers the last choices.

signal confirmed(wins: int, finish: League.DebugFinish)

const PANEL_WIDTH := 820.0
const FINISH_NAMES := {
	League.DebugFinish.ANY: "Any",
	League.DebugFinish.MISSED: "Miss it",
	League.DebugFinish.QUARTERFINALS: "Lose in quarterfinals",
	League.DebugFinish.SEMIFINALS: "Lose in semifinals",
	League.DebugFinish.FINAL: "Lose the final",
	League.DebugFinish.TITLE: "Win the title",
}

static var _last_wins := -1
static var _last_finish := League.DebugFinish.ANY

var _wins := -1
var _finish := League.DebugFinish.ANY
## Choice -> its button.
var _wins_buttons := {}
var _finish_buttons := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(_panel())
	if _wins_buttons.has(_last_wins):
		_wins = _last_wins
	if _finish_buttons.has(_last_finish):
		_finish = _last_finish
	_refresh()


func _panel() -> Control:
	var v := UIStyle.vbox(14)
	v.custom_minimum_size.x = PANEL_WIDTH
	v.add_child(UIStyle.label("Sim season (debug)", 28, UIStyle.TEXT, 700))

	if League.phase == League.Phase.REGULAR_SEASON:
		var row := League.standings().row_for(League.player_team())
		var matches := League.schedule.week_count()
		v.add_child(UIStyle.heading("Record"))
		var records := _flow()
		_add_choice(records, _wins_buttons, -1, "Any", _pick_wins)
		# Only what's still possible from here.
		for wins in range(matches - row.losses, row.wins - 1, -1):
			_add_choice(records, _wins_buttons, wins, "%d–%d" % [wins, matches - wins], _pick_wins)
		v.add_child(records)

	v.add_child(UIStyle.heading("Post-season"))
	var finishes := _flow()
	for finish: League.DebugFinish in FINISH_NAMES:
		if _is_possible(finish):
			_add_choice(finishes, _finish_buttons, finish, FINISH_NAMES[finish], _pick_finish)
	v.add_child(finishes)

	v.add_child(RosterScreen._gap(6))
	var bottom := UIStyle.hbox(12)
	bottom.add_child(UIStyle.spacer())
	var cancel := UIStyle.secondary_button("Cancel", 19)
	cancel.custom_minimum_size = Vector2(130, 56)
	cancel.pressed.connect(queue_free)
	bottom.add_child(cancel)
	var go := UIStyle.primary_button("SIM SEASON", 20)
	go.custom_minimum_size = Vector2(200, 56)
	go.pressed.connect(func() -> void:
		_last_wins = _wins
		_last_finish = _finish
		confirmed.emit(_wins, _finish))
	bottom.add_child(go)
	v.add_child(bottom)
	return UIStyle.panel(v, 32)


## Whether the season can still end this way: the league's post-season has
## the round, and it hasn't been played yet.
func _is_possible(finish: League.DebugFinish) -> bool:
	if finish == League.DebugFinish.ANY:
		return true
	if finish == League.DebugFinish.MISSED:
		return League.bracket == null
	var round_index := Bracket.rounds_for(League.playoff_teams()) - (League.DebugFinish.TITLE - finish)
	return round_index >= (League.bracket.current_round_index() if League.bracket != null else 0)


static func _flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	return flow


func _add_choice(parent: Control, buttons: Dictionary, choice: int, text: String, pick: Callable) -> void:
	var b := UIStyle.secondary_button(text, 16)
	b.custom_minimum_size.y = 42
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pick.bind(choice))
	buttons[choice] = b
	parent.add_child(b)


func _pick_wins(wins: int) -> void:
	_wins = wins
	_refresh()


func _pick_finish(finish: League.DebugFinish) -> void:
	_finish = finish
	_refresh()


func _refresh() -> void:
	for wins: int in _wins_buttons:
		_style(_wins_buttons[wins], wins == _wins)
	for finish: int in _finish_buttons:
		_style(_finish_buttons[finish], finish == _finish)


static func _style(b: Button, on: bool) -> void:
	b.add_theme_color_override("font_color", UIStyle.PLAYER if on else UIStyle.MUTED)
	b.add_theme_color_override("font_hover_color", UIStyle.PLAYER if on else UIStyle.TEXT)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, UIStyle._padded(UIStyle.box(UIStyle.PLAYER_ROW if on else UIStyle.PANEL, 10,
			UIStyle.PLAYER if on else UIStyle.BORDER, 1), 14))
