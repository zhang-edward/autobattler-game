class_name LevelUpDialog
extends Control

## The Level Up pop-up (mockup 05). Steps through everything the hero has
## waiting, then emits `finished` and closes:
##   Stat picks  one per pending level-up: raise one stat. Each stat shows the
##               range it can rise by (higher potential rolls higher); the
##               roll shows on the card before the next page.
##   Move picks  one per learn level (MoveRules): learn one of a few new
##               moves, with the hero's current moves shown below. When the
##               hero already has MoveRules.MAX_ATTACKS attacks they pick one
##               to forget, or skip.

signal finished

const PANEL_WIDTH := 1030.0
const MOVE_CARD_HEIGHT := 178.0

var hero: Hero
var _panel_holder: CenterContainer
var _confirm: Button

# Stat page
var _picked := -1
var _cards := {}
var _gain_labels := {}
var _rolling := false
## Seconds the rolled gain shows before the next page.
const ROLL_SHOW_SECONDS := 0.7

# Move page
var _move_options: Array[Ability] = []
var _move_picked: Ability
var _forget_picked: Ability
var _move_cards := {}
var _forget_rows := {}
var _forget_box: VBoxContainer


static func create(hero_: Hero) -> LevelUpDialog:
	var dialog := LevelUpDialog.new()
	dialog.hero = hero_
	return dialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_panel_holder = CenterContainer.new()
	_panel_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_holder)
	_next_page()


## Shows the next thing to pick, or closes when there's nothing left.
func _next_page() -> void:
	for child in _panel_holder.get_children():
		child.queue_free()
	if hero.pending_level_ups > 0:
		_panel_holder.add_child(_frame(_stat_page()))
	elif hero.pending_move_picks > 0 and not hero.roll_move_options(League.rng).is_empty():
		_panel_holder.add_child(_frame(_move_page()))
	else:
		# Nothing left to learn (every move known): drop any leftover picks.
		while hero.pending_move_picks > 0:
			hero.skip_move_pick()
		finished.emit()
		queue_free()


func _frame(content: Control) -> Control:
	content.custom_minimum_size.x = PANEL_WIDTH - 72
	var panel := UIStyle.panel(content, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD.darkened(0.2)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	panel.custom_minimum_size.x = PANEL_WIDTH
	return panel


## Portrait, a big gold title and "Name  Lv 3 → 4 · Physical".
func _title(text: String, detail: String) -> Control:
	var top := UIStyle.hbox(22)
	top.add_child(UIStyle.portrait(hero, 88))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label(text, 46, UIStyle.GOLD, 700, true))
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.label(hero.hero_name, 21, UIStyle.TEXT, 700))
	sub.add_child(UIStyle.label(detail, 21, UIStyle.TEXT.darkened(0.1)))
	title.add_child(sub)
	top.add_child(title)
	return top


static func _section(title: String, right_text := "") -> Control:
	var heading := UIStyle.hbox(8)
	heading.add_child(UIStyle.heading(title, UIStyle.TEXT.darkened(0.1)))
	heading.add_child(UIStyle.spacer())
	if right_text != "":
		heading.add_child(UIStyle.label(right_text, 14, UIStyle.MUTED))
	return heading


static func _picked_style(picked: bool) -> StyleBoxFlat:
	var s := UIStyle.box(UIStyle.WIN.darkened(0.78) if picked else UIStyle.PANEL_RAISED, 10,
		UIStyle.WIN if picked else UIStyle.BORDER, 2 if picked else 1)
	s.content_margin_left = 16
	s.content_margin_right = 12
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


static func _on_click(control: Control, action: Callable) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			action.call())


## "3 more level-ups to pick after this" and the confirm button.
func _bottom(skip: Button = null) -> Control:
	var bottom := UIStyle.hbox(12)
	if skip != null:
		bottom.add_child(skip)
	var more := _remaining_text()
	if more != "":
		var label := UIStyle.label(more, 15, UIStyle.MUTED)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(label)
	bottom.add_child(UIStyle.spacer())
	_confirm = UIStyle.gold_button("CONFIRM", 22)
	_confirm.custom_minimum_size = Vector2(180, 58)
	_confirm.disabled = true
	bottom.add_child(_confirm)
	return bottom


## What's still waiting after the current pick.
func _remaining_text() -> String:
	var stats := hero.pending_level_ups
	var moves := hero.pending_move_picks
	if stats > 0:
		stats -= 1
	else:
		moves -= 1
	var parts: Array[String] = []
	if stats > 0:
		parts.append("%d more level-up%s" % [stats, "" if stats == 1 else "s"])
	if moves > 0:
		parts.append("%d new move%s" % [moves, "" if moves == 1 else "s"])
	return "" if parts.is_empty() else " and ".join(parts) + " to pick after this"


# ----- stat picks -----

func _stat_page() -> Control:
	_picked = -1
	_rolling = false
	_cards.clear()
	_gain_labels.clear()
	var v := UIStyle.vbox(14)
	var from_level := hero.level - hero.pending_level_ups
	v.add_child(_title("LEVEL UP!", "Lv %d → %d · %s" % [from_level, from_level + 1, Hero.power_type_name(hero.power_type)]))
	v.add_child(RosterScreen._gap(6))
	v.add_child(_section("Choose a stat to raise", "Higher potential means a bigger boost"))
	var cards := UIStyle.hbox(12)
	for stat in Hero.Stat.values():
		cards.add_child(_stat_card(stat))
	v.add_child(cards)
	v.add_child(RosterScreen._gap(4))
	v.add_child(_bottom())
	_confirm.pressed.connect(_confirm_stat)
	return v


func _stat_card(stat: Hero.Stat) -> Control:
	var v := UIStyle.vbox(4)
	v.add_child(UIStyle.label(Hero.stat_name(stat), 16, UIStyle.TEXT.darkened(0.05)))
	var value_row := UIStyle.hbox(8)
	value_row.add_child(UIStyle.label(str(hero.get_stat(stat)), 28, UIStyle.TEXT, 700))
	var range_ := hero.stat_gain_range(stat)
	var gain := UIStyle.label("+%d" % range_.x if range_.x == range_.y else "+%d–%d" % [range_.x, range_.y], 18, UIStyle.WIN, 700)
	_gain_labels[stat] = gain
	gain.size_flags_vertical = Control.SIZE_SHRINK_END
	value_row.add_child(gain)
	v.add_child(value_row)
	v.add_child(UIStyle.stars(hero.get_potential(stat), 15))
	var card := StatTip.new()
	card.setup(stat, hero.get_stat(stat))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 104
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	_on_click(card, _pick_stat.bind(stat))
	_cards[stat] = card
	card.add_theme_stylebox_override("panel", _picked_style(false))
	return card


func _pick_stat(stat: int) -> void:
	if _rolling:
		return
	_picked = stat
	for key in _cards:
		(_cards[key] as Control).add_theme_stylebox_override("panel", _picked_style(key == stat))
	_confirm.disabled = false


func _confirm_stat() -> void:
	if _picked < 0:
		return
	var stat := _picked as Hero.Stat
	_picked = -1
	_rolling = true
	_confirm.disabled = true
	var before := hero.get_stat(stat)
	var gain := hero.apply_level_up(stat, League.rng)
	var label: Label = _gain_labels[stat]
	label.text = "→ %d  (+%d)" % [before + gain, gain]
	label.add_theme_font_size_override("font_size", 22)
	await get_tree().create_timer(ROLL_SHOW_SECONDS).timeout
	_next_page()


# ----- move picks -----

func _move_page() -> Control:
	_move_options = hero.roll_move_options(League.rng)
	_move_picked = null
	_forget_picked = null
	_move_cards.clear()
	_forget_rows.clear()
	var v := UIStyle.vbox(14)
	v.add_child(_title("NEW MOVE!", "Lv %d · %s" % [hero.level, Hero.power_type_name(hero.power_type)]))
	v.add_child(RosterScreen._gap(6))
	v.add_child(_section("Choose a move to learn", "%d / %d attacks" % [hero.moves.size(), MoveRules.MAX_ATTACKS]))
	var cards := UIStyle.hbox(12)
	var config := EntityConfig.from_hero(hero)
	for ability in _move_options:
		cards.add_child(_move_card(ability, config))
	v.add_child(cards)

	# Room to spare: show what the hero already knows (hover for details).
	# Full: pick an attack to forget.
	_forget_box = null
	if hero.has_room_for_move():
		v.add_child(RosterScreen._gap(4))
		v.add_child(_section("Current moves", "Hover a move for details"))
		v.add_child(_current_moves())
	else:
		_forget_box = UIStyle.vbox(8)
		_forget_box.add_child(RosterScreen._gap(4))
		_forget_box.add_child(_section("Forget a move to make room", "%d attacks at most" % MoveRules.MAX_ATTACKS))
		var rows := GridContainer.new()
		rows.columns = 3
		rows.add_theme_constant_override("h_separation", 12)
		rows.add_theme_constant_override("v_separation", 8)
		for move in hero.moves:
			rows.add_child(_forget_row(move, config))
		_forget_box.add_child(rows)
		v.add_child(_forget_box)

	v.add_child(RosterScreen._gap(4))
	var skip := UIStyle.secondary_button("Skip", 19)
	skip.custom_minimum_size = Vector2(120, 58)
	skip.tooltip_text = "Keep the current moves"
	skip.pressed.connect(func() -> void:
		hero.skip_move_pick()
		_next_page())
	v.add_child(_bottom(skip))
	_confirm.text = "LEARN"
	_confirm.pressed.connect(_confirm_move)
	_refresh_move_page()
	return v


## A move option: kind and role, name, what it does and its power.
func _move_card(ability: Ability, config: EntityConfig) -> Control:
	var info := MoveInfo.for_ability(ability, config)
	var v := UIStyle.vbox(6)
	var tags := UIStyle.hbox(8)
	tags.add_child(UIStyle.pill(MoveInfo.tag(info.kind), MoveInfo.color(info.kind), true, 11, 58))
	tags.add_child(UIStyle.label(MoveInfo.role_text(ability), 14, UIStyle.MUTED, 600))
	v.add_child(tags)
	v.add_child(UIStyle.label(info.move_name, 22, UIStyle.TEXT, 700))
	var description := UIStyle.label(info.description, 15, UIStyle.TEXT.darkened(0.1))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(description)
	if info.power != "":
		var power := UIStyle.hbox(6)
		power.add_child(UIStyle.label("Power", 14, UIStyle.MUTED))
		power.add_child(UIStyle.label(info.power, 15, UIStyle.TEXT, 700))
		v.add_child(power)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, MOVE_CARD_HEIGHT)
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	_on_click(card, func() -> void:
		_move_picked = ability
		# The move to forget may no longer be allowed (last strike).
		if _forget_picked != null and not MoveRules.forgettable_moves(hero, ability).has(_forget_picked):
			_forget_picked = null
		_refresh_move_page())
	_move_cards[ability] = card
	return card


## The hero's moveset (attacks, super, tag moves) as compact move rows.
func _current_moves() -> Control:
	var rows := GridContainer.new()
	rows.columns = 3
	rows.add_theme_constant_override("h_separation", 12)
	rows.add_theme_constant_override("v_separation", 8)
	for info in MoveInfo.moveset(hero):
		var row := MoveRow.create(info, true, true)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(row)
	return rows


## One of the hero's attacks, to forget.
func _forget_row(move: Ability, config: EntityConfig) -> Control:
	var info := MoveInfo.for_ability(move, config)
	var h := UIStyle.hbox(10)
	h.add_child(UIStyle.pill(MoveInfo.tag(info.kind), MoveInfo.color(info.kind), true, 11, 58))
	var name := UIStyle.label(info.move_name, 17, UIStyle.TEXT, 600)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name)
	h.add_child(UIStyle.label(info.short_power(), 14, UIStyle.MUTED))
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(h)
	UIStyle.ignore_mouse(h)
	_on_click(row, func() -> void:
		if _move_picked == null or MoveRules.forgettable_moves(hero, _move_picked).has(move):
			_forget_picked = move
			_refresh_move_page())
	_forget_rows[move] = row
	return row


func _refresh_move_page() -> void:
	for ability in _move_cards:
		(_move_cards[ability] as Control).add_theme_stylebox_override("panel", _picked_style(ability == _move_picked))
	var allowed: Array[Ability] = hero.moves if _move_picked == null else MoveRules.forgettable_moves(hero, _move_picked)
	for move in _forget_rows:
		var row: PanelContainer = _forget_rows[move]
		var forget: bool = move == _forget_picked
		var s := UIStyle.box(UIStyle.LOSS.darkened(0.8) if forget else UIStyle.PANEL_RAISED, 8,
			UIStyle.LOSS if forget else UIStyle.BORDER, 2 if forget else 1)
		s.content_margin_left = 10
		s.content_margin_right = 12
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", s)
		var ok := allowed.has(move)
		row.modulate.a = 1.0 if ok else 0.4
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_ARROW
		row.tooltip_text = "" if ok else "A hero needs at least one strike"
	_confirm.disabled = _move_picked == null or (not hero.has_room_for_move() and _forget_picked == null)


func _confirm_move() -> void:
	if _move_picked == null:
		return
	hero.learn_move(_move_picked, _forget_picked)
	_next_page()
