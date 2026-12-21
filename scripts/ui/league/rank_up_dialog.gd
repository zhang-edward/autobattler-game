class_name RankUpDialog
extends Control

## The Rank Up pop-up after a match: one hero's moves that ranked up (from
## MasteryRules), each with its rank before and after and what the new
## rank changed, then any attack the rank-ups taught them. Emits `finished`
## and closes.

signal finished

const PANEL_WIDTH := 640.0

var hero: Hero
var _awards: Array = []
var _learned: Array = []


## `awards_` are `hero_`'s MasteryRules.Award that ranked up, `learned_` the
## attacks they learned.
static func create(hero_: Hero, awards_: Array, learned_: Array = []) -> RankUpDialog:
	var dialog := RankUpDialog.new()
	dialog.hero = hero_
	dialog._awards = awards_
	dialog._learned = learned_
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
	center.add_child(_frame(_content()))


func _frame(content: Control) -> Control:
	content.custom_minimum_size.x = PANEL_WIDTH - 64
	var panel := UIStyle.panel(content, 32)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD
	s.set_corner_radius_all(14)
	panel.custom_minimum_size.x = PANEL_WIDTH
	return panel


func _content() -> Control:
	var v := UIStyle.vbox(22)
	var top := UIStyle.hbox(16)
	top.add_child(UIStyle.portrait(hero, 64))
	var title := UIStyle.vbox(0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label("RANK UP", 12, UIStyle.GOLD, 800))
	title.add_child(UIStyle.label(hero.hero_name, 28, UIStyle.TEXT, 800))
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero.stars, 13))
	sub.add_child(UIStyle.label(hero.type_text(), 13, UIStyle.MUTED))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)
	var cards := UIStyle.vbox(12)
	for award in _awards:
		cards.add_child(_move_card(award))
	if not _learned.is_empty():
		cards.add_child(_learned_card())
	v.add_child(cards)
	var bottom := UIStyle.hbox(0)
	bottom.add_child(UIStyle.spacer())
	var next := UIStyle.primary_button("NEXT", 18)
	next.custom_minimum_size = Vector2(150, 52)
	next.pressed.connect(func() -> void:
		finished.emit()
		queue_free())
	bottom.add_child(next)
	v.add_child(bottom)
	return v


## The move's tag and name, its rank before → after, and what changed.
func _move_card(award: MasteryRules.Award) -> Control:
	var before := _info(award.key, award.rank_before)
	var after := _info(award.key, award.rank_after)
	var v := UIStyle.vbox(14)
	var head := UIStyle.hbox(10)
	if after.tag() != "":
		var tag := UIStyle.pill(after.tag(), after.tag_color(), true, 10)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag)
	head.add_child(UIStyle.label(after.move_name, 20, UIStyle.TEXT, 800))
	head.add_child(UIStyle.rank_badge(award.rank_before, 14))
	var arrow := UIStyle.label("→", 14, UIStyle.MUTED)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(arrow)
	head.add_child(UIStyle.rank_badge(award.rank_after, 14))
	v.add_child(head)
	var tiles := UIStyle.hbox(10)
	tiles.add_child(_change_tile("Power", before.power, after.power))
	if after.cooldown > 0.0:
		tiles.add_child(_change_tile("Cooldown", _seconds(before.cooldown), _seconds(after.cooldown)))
	v.add_child(tiles)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(v)
	return panel


## "LEARNED A NEW ATTACK" (or attacks): each one's name, roles and power.
func _learned_card() -> Control:
	var config := EntityConfig.from_hero(hero)
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.label("LEARNED A NEW ATTACK" if _learned.size() == 1 else "LEARNED NEW ATTACKS", 12, UIStyle.EXP, 800))
	for ability: Ability in _learned:
		var info := MoveInfo.for_ability(ability, config)
		var row := UIStyle.hbox(12)
		row.add_child(UIStyle.label(info.move_name, 20, UIStyle.TEXT, 800))
		if info.subline != "":
			var roles := UIStyle.label(info.subline, 13, UIStyle.MUTED)
			roles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(roles)
		row.add_child(UIStyle.spacer())
		var power := UIStyle.label(info.power, 14, UIStyle.MUTED)
		power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(power)
		v.add_child(row)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(v)
	return panel


## A box with a muted title and "before → after".
func _change_tile(title: String, before: String, after: String) -> Control:
	var v := UIStyle.vbox(2)
	v.add_child(UIStyle.label(title, 11, UIStyle.MUTED))
	var row := UIStyle.hbox(8)
	row.add_child(UIStyle.label(before, 17, UIStyle.TEXT, 700))
	if after != before:
		row.add_child(UIStyle.label("→", 17, UIStyle.MUTED))
		row.add_child(UIStyle.label(after, 17, UIStyle.WIN, 700))
	v.add_child(row)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.BG, 8, UIStyle.BG, 0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", s)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(v)
	return panel


## What the move under `key` does at `rank`.
func _info(key: String, rank: int) -> MoveInfo:
	var config := EntityConfig.from_hero(hero)
	config.ranks[key] = rank
	match key:
		Mastery.SUPER:
			return MoveInfo.for_super(hero, config)
		Mastery.ASSIST:
			return MoveInfo.for_assist(hero.assist_move, config)
		Mastery.REACTION:
			return MoveInfo.for_reaction(hero.reaction, config)
	for ability in hero.moves:
		if ability != null and Mastery.move_key(ability) == key:
			var info := MoveInfo.for_ability(ability, config)
			info.cooldown = config.cooldown_of(ability)
			return info
	return MoveInfo.new()


static func _seconds(s: float) -> String:
	return ("%.1fs" % s).replace(".0s", "s")
