class_name NewGameScreen
extends Control

## The New Game screen (mockup 11): name the team, pick its badge letters
## and colour, then pick heroes in steps: a starting hero out of four
## high-potential prospects (one per power type), then a veteran
## to go with them, then a confirmation showing both. Start Season
## builds the league and goes to the season hub, which opens with the
## season intro.

const HUB_SCENE := "res://scenes/season_hub.tscn"
const MARGIN := 36.0
const TEAM_PANEL_WIDTH := 420.0
const DEFAULT_NAME := "Bayside Bolts"
const DEFAULT_ABBREVIATION := "BB"
## The team colour swatches. The first is the default.
const COLORS: Array[Color] = [
	Color("f5a04a"), Color("f07a6a"), Color("5ecb9a"),
	Color("a98cf0"), Color("ef86b8"), Color("4fc6d0"),
]

enum Step { STARTING_HERO, SECOND_HERO, CONFIRM }

const STEP_TITLES := {
	Step.STARTING_HERO: "CHOOSE YOUR STARTING HERO",
	Step.SECOND_HERO: "CHOOSE YOUR VETERAN",
	Step.CONFIRM: "YOUR HEROES",
}

var _step := Step.STARTING_HERO
var _choices: Array[Hero] = []
var _picked := 0
var _second_choices: Array[Hero] = []
var _second_picked := 0
var _color := COLORS[0]
var _badge_holder: CenterContainer
var _name_edit: LineEdit
var _abbreviation_edit: LineEdit
var _swatches: Array[Button] = []
var _step_title: Label
var _cards_row: HBoxContainer
var _cards: Array[PanelContainer] = []
var _selected_tags: Array[Control] = []
var _back: Button
var _next: Button
var _start: Button
## Stands in for the team on the badge while it's being set up.
var _preview_team := Team.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_choices = LeagueGenerator.generate_starting_hero_choices(rng)
	var used_names := {}
	for hero in _choices:
		used_names[hero.hero_name] = true
	# As many second-hero options as starting heroes.
	for i in _choices.size():
		_second_choices.append(LeagueGenerator.generate_veteran(rng, used_names))
	_preview_team.is_player = true
	_preview_team.color = _color

	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN))
	add_child(margin)
	var column := UIStyle.vbox(24)
	margin.add_child(column)
	column.add_child(UIStyle.label("NEW GAME", 32, UIStyle.TEXT, 700))
	var body := UIStyle.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_team_panel())
	body.add_child(_heroes_column())
	column.add_child(body)
	_show_step(Step.STARTING_HERO)


# ----- your team -----

func _team_panel() -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.section_header("Your team"))
	v.add_child(RosterScreen._gap(14))
	_badge_holder = CenterContainer.new()
	_badge_holder.custom_minimum_size.y = 150
	v.add_child(_badge_holder)
	v.add_child(RosterScreen._gap(18))

	v.add_child(UIStyle.label("Team name", 15, UIStyle.TEXT.darkened(0.12)))
	_name_edit = _line_edit(DEFAULT_NAME, 24)
	_name_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	v.add_child(_name_edit)
	v.add_child(RosterScreen._gap(10))

	v.add_child(UIStyle.label("Short name (2–3 letters)", 15, UIStyle.TEXT.darkened(0.12)))
	_abbreviation_edit = _line_edit(DEFAULT_ABBREVIATION, 3)
	_abbreviation_edit.custom_minimum_size.x = 120
	_abbreviation_edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_abbreviation_edit.text_changed.connect(func(t: String) -> void:
		var caret := _abbreviation_edit.caret_column
		_abbreviation_edit.text = t.to_upper()
		_abbreviation_edit.caret_column = caret
		_refresh())
	v.add_child(_abbreviation_edit)
	v.add_child(RosterScreen._gap(10))

	v.add_child(UIStyle.label("Team color", 15, UIStyle.TEXT.darkened(0.12)))
	var swatches := UIStyle.hbox(10)
	for color in COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(48, 48)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			_color = color
			_refresh())
		_swatches.append(b)
		swatches.add_child(b)
	v.add_child(swatches)

	var panel := UIStyle.panel(v, 22)
	panel.custom_minimum_size.x = TEAM_PANEL_WIDTH
	return panel


static func _line_edit(text: String, max_length: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = max_length
	e.custom_minimum_size.y = 52
	e.add_theme_font_override("font", UIStyle.font(600))
	e.add_theme_font_size_override("font_size", 19)
	e.add_theme_color_override("font_color", UIStyle.TEXT)
	e.add_theme_color_override("caret_color", UIStyle.PLAYER)
	for state in ["normal", "read_only"]:
		var s := UIStyle.box(UIStyle.PANEL_RAISED, 8, UIStyle.BORDER, 1)
		s.content_margin_left = 16
		e.add_theme_stylebox_override(state, s)
	var focus := UIStyle.box(Color(0, 0, 0, 0), 8, UIStyle.PLAYER, 1)
	e.add_theme_stylebox_override("focus", focus)
	return e


# ----- heroes -----

func _heroes_column() -> Control:
	var v := UIStyle.vbox(16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_title = UIStyle.label("", 21, UIStyle.TEXT, 700)
	v.add_child(_step_title)
	_cards_row = UIStyle.hbox(16)
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_cards_row)

	var bottom := UIStyle.hbox(16)
	_back = UIStyle.secondary_button("Back", 21)
	_back.custom_minimum_size = Vector2(140, 64)
	_back.pressed.connect(func() -> void: _show_step(_step - 1 as Step))
	bottom.add_child(_back)
	bottom.add_child(UIStyle.spacer())
	_next = UIStyle.primary_button("NEXT", 25)
	_next.custom_minimum_size = Vector2(260, 64)
	_next.pressed.connect(func() -> void: _show_step(_step + 1 as Step))
	bottom.add_child(_next)
	_start = UIStyle.primary_button("START SEASON", 25)
	_start.custom_minimum_size = Vector2(260, 64)
	_start.pressed.connect(_on_start)
	bottom.add_child(_start)
	v.add_child(bottom)
	return v


## The heroes shown on the current step: the choices, or on the
## confirmation, the two picked.
func _step_heroes() -> Array[Hero]:
	match _step:
		Step.STARTING_HERO:
			return _choices
		Step.SECOND_HERO:
			return _second_choices
	return [_choices[_picked], _second_choices[_second_picked]] as Array[Hero]


func _show_step(step: Step) -> void:
	# The confirmation's cards keep the choice cards' width.
	var card_width := (_cards_row.size.x - _cards_row.get_theme_constant("separation") * (_choices.size() - 1)) / _choices.size()
	_step = step
	_step_title.text = STEP_TITLES[step]
	for child in _cards_row.get_children():
		child.queue_free()
	_cards.clear()
	_selected_tags.clear()
	for i in _step_heroes().size():
		var card := _hero_card(i)
		if step == Step.CONFIRM:
			card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			card.custom_minimum_size.x = card_width
			card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		_cards_row.add_child(card)
	_back.visible = step != Step.STARTING_HERO
	_next.visible = step != Step.CONFIRM
	_start.visible = step == Step.CONFIRM
	_refresh()


func _hero_card(index: int) -> Control:
	var hero := _step_heroes()[index]
	var v := UIStyle.vbox(8)

	var art := PanelContainer.new()
	art.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 0))
	art.custom_minimum_size.y = 170
	var art_center := CenterContainer.new()
	art_center.add_child(UIStyle.portrait(hero, 150))
	art.add_child(art_center)
	var tag_text := "✓ SELECTED"
	if _step == Step.CONFIRM:
		tag_text = "STARTING HERO" if index == 0 else "VETERAN"
	var selected := UIStyle.pill(tag_text, UIStyle.PLAYER, true, 12)
	selected.size_flags_horizontal = Control.SIZE_SHRINK_END
	selected.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var art_wrap := MarginContainer.new()
	art_wrap.add_child(art)
	var tag_margin := MarginContainer.new()
	tag_margin.add_theme_constant_override("margin_top", 8)
	tag_margin.add_theme_constant_override("margin_right", 8)
	tag_margin.add_child(selected)
	art_wrap.add_child(tag_margin)
	_selected_tags.append(selected)
	v.add_child(art_wrap)

	v.add_child(UIStyle.label(hero.hero_name, 28, UIStyle.TEXT, 700))
	var sub := UIStyle.hbox(10)
	sub.add_child(UIStyle.power_pill(hero.power_type, 14))
	var level := UIStyle.label("Lv %d" % hero.level, 16, UIStyle.TEXT.darkened(0.1))
	level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(level)
	v.add_child(sub)

	for stat in Hero.Stat.values():
		var row := UIStyle.hbox(0)
		var name := UIStyle.label(Hero.stat_name(stat), 16, UIStyle.TEXT.darkened(0.05))
		name.custom_minimum_size.x = 90
		row.add_child(name)
		var value := UIStyle.label(str(hero.get_stat(stat)), 16, UIStyle.TEXT, 700)
		value.custom_minimum_size.x = 38
		row.add_child(value)
		row.add_child(UIStyle.stars(hero.get_potential(stat), 15))
		v.add_child(StatTip.wrap(row, stat, hero.get_stat(stat)))

	v.add_child(RosterScreen._gap(4))
	v.add_child(UIStyle.heading("Starting moves"))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info, true))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(v)
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			match _step:
				Step.STARTING_HERO:
					_picked = index
				Step.SECOND_HERO:
					_second_picked = index
			_refresh())
	# Move and stat rows keep their tooltips; everything else lets clicks through.
	for child in v.get_children():
		if not child is MoveRow and not child is StatTip:
			UIStyle.ignore_mouse(child)
	_cards.append(card)
	return card


# ----- state -----

func _team_name() -> String:
	var t := _name_edit.text.strip_edges()
	return t if t != "" else DEFAULT_NAME


func _abbreviation() -> String:
	return _abbreviation_edit.text.strip_edges().to_upper()


func _refresh() -> void:
	_preview_team.team_name = _team_name()
	_preview_team.abbreviation = _abbreviation()
	_preview_team.color = _color
	for child in _badge_holder.get_children():
		child.queue_free()
	_badge_holder.add_child(TeamBadge.create(_preview_team, 140))

	for i in _swatches.size():
		var color := COLORS[i]
		var chosen := color == _color
		var s := UIStyle.box(color, 8, UIStyle.TEXT if chosen else color, 3 if chosen else 0)
		for state in ["normal", "hover", "pressed"]:
			_swatches[i].add_theme_stylebox_override(state, s)

	var picked := _picked if _step == Step.STARTING_HERO else _second_picked
	for i in _cards.size():
		# On the confirmation, both cards are picks.
		var chosen := i == picked or _step == Step.CONFIRM
		var s := UIStyle.box(UIStyle.PLAYER_ROW if chosen else UIStyle.PANEL, 12,
			UIStyle.PLAYER if chosen else UIStyle.BORDER, 2 if chosen else 1)
		s.set_content_margin_all(16)
		_cards[i].add_theme_stylebox_override("panel", s)
		_selected_tags[i].visible = chosen

	_start.disabled = _abbreviation().length() < 2


func _on_start() -> void:
	if _abbreviation().length() < 2:
		return
	League.new_game_custom(_team_name(), _abbreviation(), _color, _choices[_picked], [_second_choices[_second_picked]] as Array[Hero])
	SeasonHub.start_tab = NavBar.Tab.NEXT_MATCH
	get_tree().change_scene_to_file(HUB_SCENE)
