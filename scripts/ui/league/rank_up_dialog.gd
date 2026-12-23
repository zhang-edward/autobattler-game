class_name RankUpDialog
extends Control

## The Mastery Up pop-up after a match: one hero's moves whose mastery went
## up (from MasteryRules), a row each: the move, its type, its new mastery,
## its power and cooldown with how much they changed, and the effect
## mastery 4 adds. Emits `finished` and closes.

signal finished

const PANEL_WIDTH := 1000.0
## Columns after the move's name: header and width.
const COLUMNS := [["Type", 104.0], ["Mastery", 76.0], ["Power", 250.0], ["Cooldown", 130.0], ["Effect", 210.0]]

var hero: Hero
var _awards: Array = []


## `awards_` are `hero_`'s MasteryRules.Award that went up.
static func create(hero_: Hero, awards_: Array) -> RankUpDialog:
	var dialog := RankUpDialog.new()
	dialog.hero = hero_
	dialog._awards = awards_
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
	center.add_child(frame(_content(), PANEL_WIDTH))


## A pop-up panel with a gold border, `width` wide.
static func frame(content: Control, width: float) -> Control:
	content.custom_minimum_size.x = width - 64
	var panel := UIStyle.panel(content, 32)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD
	s.set_corner_radius_all(14)
	panel.custom_minimum_size.x = width
	return panel


## The hero's portrait, `kicker` ("MASTERY UP"), name (and `extra` after
## it, such as their new level), stars, type and age.
static func hero_header(hero_: Hero, kicker: String, extra: Control = null) -> Control:
	var top := UIStyle.hbox(16)
	top.add_child(UIStyle.portrait(hero_, 64))
	var title := UIStyle.vbox(0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UIStyle.label(kicker, 12, UIStyle.GOLD, 800))
	var name_row := UIStyle.hbox(12)
	name_row.add_child(UIStyle.label(hero_.hero_name, 28, UIStyle.TEXT, 800))
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_row.add_child(extra)
	title.add_child(name_row)
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero_.stars, 13))
	sub.add_child(UIStyle.label("%s · Age %d" % [hero_.type_text(), hero_.age], 13, UIStyle.MUTED))
	title.add_child(sub)
	top.add_child(title)
	return top


func _content() -> Control:
	var v := UIStyle.vbox(18)
	v.add_child(hero_header(hero, "MASTERY UP"))
	var table := UIStyle.vbox(0)
	var head := UIStyle.hbox(0)
	head.custom_minimum_size.y = 32
	var move := UIStyle.label("Move", 12, UIStyle.MUTED)
	move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(move)
	for column in COLUMNS:
		var l := UIStyle.label(column[0], 12, UIStyle.MUTED)
		l.custom_minimum_size.x = column[1]
		head.add_child(l)
	for child in head.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	table.add_child(head)
	table.add_child(RosterScreen._rule())
	for i in _awards.size():
		table.add_child(_row(_awards[i]))
		if i < _awards.size() - 1:
			table.add_child(RosterScreen._rule())
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(table)
	v.add_child(panel)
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


func _row(award: MasteryRules.Award) -> Control:
	var before := _info(award.key, award.rank_before)
	var after := _info(award.key, award.rank_after)
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = 54
	var name := UIStyle.label(after.move_name, 17, UIStyle.TEXT, 800)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	var type_box := HBoxContainer.new()
	type_box.custom_minimum_size.x = COLUMNS[0][1]
	var tag := after.tag() if after.tag() != "" else "ATTACK"
	var pill := UIStyle.pill(tag, after.tag_color() if after.tag() != "" else UIStyle.BADGE, true, 10)
	if after.tag() == "":
		pill.text_color = UIStyle.TEXT.darkened(0.15)
	type_box.add_child(pill)
	h.add_child(type_box)
	h.add_child(_cell(str(award.rank_after), "", COLUMNS[1][1], UIStyle.GOLD))
	h.add_child(_cell(after.short_power(), change(before.short_power(), after.short_power()), COLUMNS[2][1], UIStyle.TEXT))
	if after.cooldown > 0.0:
		var cut := before.cooldown - after.cooldown
		h.add_child(_cell(seconds(after.cooldown), "−" + seconds(cut) if cut >= 0.05 else "", COLUMNS[3][1], UIStyle.TEXT))
	else:
		h.add_child(_cell("—", "", COLUMNS[3][1], UIStyle.MUTED))
	var effect := after.rank_iv if award.rank_before < Mastery.MAX_RANK else ""
	var effect_label := UIStyle.label(effect, 14, UIStyle.GOLD, 700)
	effect_label.custom_minimum_size.x = COLUMNS[4][1]
	effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(effect_label)
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## A value with its change after it in yellow.
func _cell(value: String, delta: String, width: float, color: Color) -> Control:
	var h := UIStyle.hbox(6)
	h.custom_minimum_size.x = width
	h.add_child(UIStyle.label(value, 17, color, 700))
	if delta != "":
		var d := UIStyle.label(delta, 13, UIStyle.GOLD, 700)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
	return h


## How much the first number that differs between `before` and `after`
## went up, e.g. "+6", "+2%", "+2s"; "" if none did.
static func change(before: String, after: String) -> String:
	var regex := RegEx.create_from_string("\\d+")
	var a := regex.search_all(before)
	var b := regex.search_all(after)
	for i in mini(a.size(), b.size()):
		var diff := int(b[i].get_string()) - int(a[i].get_string())
		if diff == 0:
			continue
		var unit := after.substr(b[i].get_end(), 1)
		return "%s%d%s" % ["+" if diff > 0 else "−", absi(diff), unit if unit == "%" or unit == "s" else ""]
	return ""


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


static func seconds(s: float) -> String:
	return ("%.1fs" % s).replace(".0s", "s")
