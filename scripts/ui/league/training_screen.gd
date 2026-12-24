class_name TrainingScreen
extends HBoxContainer

## The Training tab (mockups TrainingStats, TrainingMoves): the player's
## heroes and this week's sessions down the left, and the selected hero's
## stats or moves to train on the right (Training). Each session opens its
## result (TrainingResultDialog), or the attacks to pick from
## (LearnAttackDialog).

## Money was spent, so the nav bar is out of date.
signal money_changed

enum Page { STATS, MOVES }

const LIST_WIDTH := 400.0
const ROW_HEIGHT := 72.0
const TYPE_WIDTH := 130.0
const MASTERY_WIDTH := 110.0
const EXP_WIDTH := 460.0
const BUTTON_WIDTH := 170.0

## Both stay as they were between visits to the tab.
static var selected: Hero
static var page := Page.STATS

var _list: VBoxContainer
var _details: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	var team := League.player_team()
	if selected == null or not team.roster.has(selected):
		selected = team.roster[0] if not team.roster.is_empty() else null
	_list = UIStyle.vbox(12)
	var list_panel := UIStyle.panel(_list, 16)
	list_panel.custom_minimum_size.x = LIST_WIDTH
	add_child(list_panel)
	_details = UIStyle.vbox(20)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_details)
	_refresh()


func _refresh() -> void:
	for node: Node in [_list, _details]:
		for child in node.get_children():
			node.remove_child(child)
			child.queue_free()
	for hero in League.player_team().roster:
		_list.add_child(_hero_card(hero))
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_child(filler)
	_list.add_child(_sessions_box())
	if selected == null:
		return
	_details.add_child(_header(selected))
	_details.add_child(_page_tabs())
	_details.add_child(_stats_page(selected) if page == Page.STATS else _moves_page(selected))


# ----- left side -----

func _hero_card(hero: Hero) -> Control:
	var on := hero == selected
	var card := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if on else UIStyle.PANEL_RAISED, 10, UIStyle.PLAYER if on else UIStyle.PANEL_RAISED, 2)
	s.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", s)
	card.custom_minimum_size.y = RosterScreen.CARD_HEIGHT
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			selected = hero
			_refresh.call_deferred())
	var h := UIStyle.hbox(14)
	h.add_child(UIStyle.portrait(hero, 56))
	var v := UIStyle.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIStyle.label(hero.hero_name, 19, UIStyle.TEXT, 700))
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero.stars, 13))
	sub.add_child(UIStyle.label("%d · %s" % [hero.age, hero.type_text()], 14, UIStyle.MUTED))
	v.add_child(sub)
	h.add_child(v)
	var count: int = League.training_this_week.get(hero, 0)
	if count > 0:
		var trained := UIStyle.label("%d this week" % count, 14, UIStyle.MUTED)
		trained.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(trained)
	card.add_child(h)
	UIStyle.ignore_mouse(h)
	return card


func _sessions_box() -> Control:
	var used := Training.WEEKLY_SESSIONS - League.training_sessions_left()
	var v := UIStyle.vbox(8)
	v.add_child(UIStyle.label("Training sessions this week", 14, UIStyle.MUTED))
	var row := UIStyle.hbox(8)
	for i in Training.WEEKLY_SESSIONS:
		var dot := Panel.new()
		var color := UIStyle.PLAYER if i < used else UIStyle.BADGE
		dot.add_theme_stylebox_override("panel", UIStyle.box(color, 5, color, 0))
		dot.custom_minimum_size = Vector2(42, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
	row.add_child(UIStyle.spacer())
	row.add_child(UIStyle.label("%d / %d used" % [used, Training.WEEKLY_SESSIONS], 17, UIStyle.TEXT, 700))
	v.add_child(row)
	return UIStyle.panel(v, 16, UIStyle.PANEL_RAISED)


# ----- right side -----

func _header(hero: Hero) -> Control:
	var h := UIStyle.hbox(22)
	h.add_child(UIStyle.portrait(hero, 100))
	var v := UIStyle.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := UIStyle.hbox(14)
	name_row.add_child(UIStyle.label(hero.hero_name, 38, UIStyle.TEXT, 800))
	name_row.add_child(UIStyle.archetype_pill(hero.archetype, 15))
	v.add_child(name_row)
	v.add_child(RosterScreen.stars_age_row(hero))
	h.add_child(v)
	return UIStyle.panel(h, 20)


func _page_tabs() -> Control:
	var h := UIStyle.hbox(10)
	for entry in [["Stats", Page.STATS], ["Moves", Page.MOVES]]:
		var on: bool = entry[1] == page
		var b := UIStyle.secondary_button(entry[0], 18)
		b.custom_minimum_size = Vector2(110, 48)
		b.focus_mode = Control.FOCUS_NONE
		var box := UIStyle._padded(UIStyle.box(UIStyle.PLAYER_ROW if on else UIStyle.PANEL, 10, UIStyle.PLAYER if on else UIStyle.BORDER, 2 if on else 1), 24)
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color", UIStyle.PLAYER if on else UIStyle.MUTED)
		b.pressed.connect(func() -> void:
			page = entry[1]
			_refresh.call_deferred())
		h.add_child(b)
	return h


func _stats_page(hero: Hero) -> Control:
	var h := UIStyle.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for stat: HeroStats.Stat in HeroStats.Stat.values():
		h.add_child(_stat_card(hero, stat))
	return h


func _stat_card(hero: Hero, stat: HeroStats.Stat) -> Control:
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.label(HeroStats.NAMES[stat], 20, UIStyle.TEXT, 800))
	var what := UIStyle.label(HeroStats.DESCRIPTIONS[stat], 15, UIStyle.MUTED)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.y = 44
	v.add_child(what)
	var number := UIStyle.hbox(10)
	number.add_child(UIStyle.label(str(hero.stat(stat)), 50, UIStyle.TEXT, 800))
	if HeroStats.UNITS.has(stat):
		var unit := UIStyle.label(HeroStats.UNITS[stat], 18, UIStyle.MUTED)
		unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		number.add_child(unit)
	v.add_child(number)
	var effect := UIStyle.label(HeroStats.effect_text(stat, hero.stat(stat)), 16, UIStyle.EXP, 700)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(effect)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	var train := _train_button("Train", Training.stat_cost(hero, stat))
	train.custom_minimum_size.y = 54
	train.pressed.connect(func() -> void:
		var gain := League.train_stat(hero, stat)
		if gain > 0:
			_show_dialog(TrainingResultDialog.for_stat(hero, stat, gain)))
	v.add_child(train)
	var panel := UIStyle.panel(v, 22)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 100
	return panel


func _moves_page(hero: Hero) -> Control:
	var v := UIStyle.vbox(0)
	var head := UIStyle.hbox(0)
	head.custom_minimum_size.y = 40
	var move := UIStyle.label("Move", 14, UIStyle.MUTED)
	move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(move)
	for column in [["Type", TYPE_WIDTH], ["Mastery", MASTERY_WIDTH], ["EXP", EXP_WIDTH + BUTTON_WIDTH]]:
		var l := UIStyle.label(column[0], 14, UIStyle.MUTED)
		l.custom_minimum_size.x = column[1]
		head.add_child(l)
	v.add_child(head)
	for info in MoveInfo.moveset(hero):
		v.add_child(RosterScreen._rule())
		v.add_child(_move_row(hero, info))
	if Training.can_learn(hero):
		v.add_child(RosterScreen._rule())
		v.add_child(_learn_row(hero))
	var panel := UIStyle.panel(v, 24)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return panel


func _move_row(hero: Hero, info: MoveInfo) -> Control:
	var capped := at_cap(hero, info.key)
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = ROW_HEIGHT
	var name := UIStyle.label(info.move_name, 20, UIStyle.TEXT, 800)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	var type := HBoxContainer.new()
	type.custom_minimum_size.x = TYPE_WIDTH
	type.add_child(type_pill(info))
	h.add_child(type)
	var mastery := UIStyle.label(Mastery.short_text(info.rank), 20, UIStyle.TEXT, 800)
	mastery.custom_minimum_size.x = MASTERY_WIDTH
	h.add_child(mastery)
	var progress := UIStyle.hbox(14)
	progress.custom_minimum_size.x = EXP_WIDTH
	var points := hero.points_of(info.key)
	var bar := UIStyle.thin_bar(1.0 if capped else Mastery.progress(points, info.rank, hero.max_rank_for(info.key)), UIStyle.DIM if capped else UIStyle.EXP, 10)
	bar.custom_minimum_size.x = 290
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_child(bar)
	progress.add_child(UIStyle.label(cap_text(hero, info.key) if capped else Mastery.exp_text(points, info.rank), 16, UIStyle.MUTED))
	h.add_child(progress)
	var train := _train_button("Train", Training.move_cost(hero, info.key))
	train.custom_minimum_size = Vector2(BUTTON_WIDTH, 50)
	train.disabled = train.disabled or capped
	train.pressed.connect(func() -> void:
		var result := League.train_move(hero, info.key)
		if result != null:
			_show_dialog(TrainingResultDialog.for_move(result)))
	h.add_child(train)
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## The last row while the hero has room for another attack.
func _learn_row(hero: Hero) -> Control:
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = ROW_HEIGHT
	var name := UIStyle.label("New attack", 20, UIStyle.MUTED, 800)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	var learn := _train_button("Learn", Training.learn_cost(hero))
	learn.custom_minimum_size = Vector2(BUTTON_WIDTH, 50)
	learn.pressed.connect(func() -> void:
		var choices := League.start_learning(hero)
		if not choices.is_empty():
			_show_dialog(LearnAttackDialog.create(hero, choices)))
	h.add_child(learn)
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## "Train $30", greyed out if the player can't (the tooltip says why).
func _train_button(text: String, cost: int) -> Button:
	var b := UIStyle.primary_button("%s %s" % [text, UIStyle.money(cost)], 19)
	var reason := League.train_blocked_reason(cost)
	b.disabled = reason != ""
	b.tooltip_text = reason
	return b


## Opens a session's pop-up over everything, and updates the screen behind it.
func _show_dialog(dialog: HeroDialog) -> void:
	dialog.finished.connect(_refresh, CONNECT_DEFERRED)
	get_tree().current_scene.add_child(dialog)
	money_changed.emit()
	_refresh.call_deferred()


# ----- shared with the result -----

## "ATTACK", "SUPER", "ASSIST" or "REACTION".
static func type_pill(info: MoveInfo) -> Control:
	var is_attack := info.tag() == ""
	var pill := UIStyle.pill("ATTACK" if is_attack else info.tag(), UIStyle.BADGE if is_attack else info.tag_color(), true, 12)
	if is_attack:
		pill.text_color = UIStyle.TEXT.darkened(0.15)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pill


## Whether the move can't go further, in this league or at all.
static func at_cap(hero: Hero, key: String) -> bool:
	return Training.move_maxed(hero, key, League.rank_cap())


## "Max", or "Max in Rookie" if a stronger league lets the move go further.
static func cap_text(hero: Hero, key: String) -> String:
	if hero.rank_of(key) >= hero.max_rank_for(key):
		return "Max"
	return "Max in %s" % League.league_name().trim_suffix(" League")
