class_name LevelUpDialog
extends Control

## The Level Up pop-up after a match: the hero's new level, health and
## poise with what they gained, and at a teaching level (LevelRules) the
## attacks they can learn, to pick one. Emits `finished` and closes.

signal finished

const PANEL_WIDTH := 560.0
const PICK_PANEL_WIDTH := 960.0

var hero: Hero
## Levels gained (0 when only picking an attack left over from before).
var _levels := 0
var _choices: Array[Ability] = []
var _picked: Ability
var _cards: Array[PanelContainer] = []
var _learn: Button


## `levels_` the hero just gained; `choices_` the attacks to pick from, or
## empty.
static func create(hero_: Hero, levels_: int, choices_: Array[Ability] = []) -> LevelUpDialog:
	var dialog := LevelUpDialog.new()
	dialog.hero = hero_
	dialog._levels = levels_
	dialog._choices = choices_
	return dialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(RankUpDialog.frame(_content(), PICK_PANEL_WIDTH if not _choices.is_empty() else PANEL_WIDTH))


func _content() -> Control:
	var v := UIStyle.vbox(22)
	var level := UIStyle.label("Lv %d" % hero.level, 20, UIStyle.GOLD if _levels > 0 else UIStyle.MUTED, 800)
	var top := RankUpDialog.hero_header(hero, "LEVEL UP" if _levels > 0 else "NEW ATTACK", level)
	if _choices.is_empty():
		v.add_child(top)
		var tiles := UIStyle.hbox(12)
		tiles.add_child(_stat_tile("Health", str(hero.max_health()), _levels * LevelRules.HEALTH_PER_LEVEL, 34))
		tiles.add_child(_stat_tile("Poise", str(roundi(hero.max_poise())), roundi(_levels * LevelRules.POISE_PER_LEVEL), 34))
		for tile in tiles.get_children():
			(tile as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(tiles)
	else:
		var small := UIStyle.hbox(10)
		small.add_child(_stat_tile("Health", str(hero.max_health()), _levels * LevelRules.HEALTH_PER_LEVEL, 20))
		small.add_child(_stat_tile("Poise", str(roundi(hero.max_poise())), roundi(_levels * LevelRules.POISE_PER_LEVEL), 20))
		small.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(small)
		v.add_child(top)
		var grid := GridContainer.new()
		grid.columns = _choices.size()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 12)
		var config := EntityConfig.from_hero(hero)
		for ability in _choices:
			grid.add_child(_choice_card(ability, config))
		v.add_child(grid)
	var bottom := UIStyle.hbox(0)
	bottom.add_child(UIStyle.spacer())
	_learn = UIStyle.primary_button("LEARN" if not _choices.is_empty() else "NEXT", 18)
	_learn.custom_minimum_size = Vector2(150, 52)
	_learn.disabled = not _choices.is_empty()
	_learn.pressed.connect(_done)
	bottom.add_child(_learn)
	v.add_child(bottom)
	return v


func _done() -> void:
	if _picked != null:
		hero.pick_attack(_picked)
	finished.emit()
	queue_free()


## A tile with the value and, if it went up, "+gain" in yellow.
func _stat_tile(title: String, value: String, gain: int, size: int) -> Control:
	var v := UIStyle.vbox(2)
	v.add_child(UIStyle.label(title, 12, UIStyle.MUTED))
	var row := UIStyle.hbox(10)
	row.add_child(UIStyle.label(value, size, UIStyle.TEXT, 800))
	if gain > 0:
		var g := UIStyle.label("+%d" % gain, roundi(size * 0.55), UIStyle.GOLD, 800)
		g.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(g)
	v.add_child(row)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED if size > 24 else UIStyle.BG, 10, UIStyle.BORDER if size > 24 else UIStyle.BG, 1)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", s)
	panel.custom_minimum_size.x = 90
	panel.add_child(v)
	return panel


func _choice_card(ability: Ability, config: EntityConfig) -> Control:
	var info := MoveInfo.for_ability(ability, config)
	var v := UIStyle.vbox(10)
	var head := UIStyle.hbox(8)
	var name := UIStyle.label(info.move_name, 18, UIStyle.TEXT, 800)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	var type := UIStyle.pill(Ability.AttackType.keys()[ability.attack_type].capitalize(), UIStyle.BADGE, true, 11)
	type.text_color = UIStyle.TEXT.darkened(0.1)
	type.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(type)
	v.add_child(head)
	v.add_child(UIStyle.label(info.subline, 12, UIStyle.MUTED))
	var description := UIStyle.label(info.description, 13, UIStyle.TEXT.darkened(0.15))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 240
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(description)
	var numbers := UIStyle.hbox(14)
	numbers.add_child(UIStyle.label(info.power, 13, UIStyle.TEXT, 700))
	numbers.add_child(UIStyle.label("%s cooldown" % RankUpDialog.seconds(config.cooldown_of(ability)), 13, UIStyle.MUTED))
	v.add_child(numbers)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(270, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	_cards.append(card)
	_style_card(card, false)
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_pick(ability, card))
	return card


func _pick(ability: Ability, card: PanelContainer) -> void:
	_picked = ability
	for c in _cards:
		_style_card(c, c == card)
	_learn.disabled = false


func _style_card(card: PanelContainer, selected: bool) -> void:
	var s := UIStyle.box(UIStyle.PLAYER_ROW if selected else UIStyle.PANEL_RAISED, 10, UIStyle.PLAYER if selected else UIStyle.BORDER, 2 if selected else 1)
	s.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", s)
