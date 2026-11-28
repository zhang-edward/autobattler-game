class_name LevelUpDialog
extends Control

## The Level Up pop-up (mockup 05): pick one stat to raise. Each stat shows
## how much it would rise, which depends on its potential. Steps through
## every pending level-up the hero has, then emits `finished` and closes.
## Learning new moves on level-up comes later.

signal finished

const PANEL_WIDTH := 1030.0


var hero: Hero
var _picked := -1
var _cards := {}
var _confirm: Button
var _panel_holder: CenterContainer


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
	_build()


func _build() -> void:
	for child in _panel_holder.get_children():
		child.queue_free()
	_picked = -1
	_cards.clear()

	var v := UIStyle.vbox(14)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(22)
	top.add_child(UIStyle.portrait(hero, 88))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label("LEVEL UP!", 46, UIStyle.GOLD, 700, true))
	var from_level := hero.level - hero.pending_level_ups
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.label(hero.hero_name, 21, UIStyle.TEXT, 700))
	sub.add_child(UIStyle.label("Lv %d → %d · %s" % [from_level, from_level + 1, Hero.power_type_name(hero.power_type)], 21, UIStyle.TEXT.darkened(0.1)))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)
	v.add_child(RosterScreen._gap(6))

	var heading := UIStyle.hbox(8)
	heading.add_child(UIStyle.heading("Choose a stat to raise", UIStyle.TEXT.darkened(0.1)))
	heading.add_child(UIStyle.spacer())
	heading.add_child(UIStyle.label("Higher potential means a bigger boost", 14, UIStyle.MUTED))
	v.add_child(heading)

	var cards := UIStyle.hbox(12)
	for stat in Hero.Stat.values():
		cards.add_child(_stat_card(stat))
	v.add_child(cards)

	var bottom := UIStyle.hbox(12)
	if hero.pending_level_ups > 1:
		var more := UIStyle.label("%d more level-ups to pick after this" % (hero.pending_level_ups - 1), 15, UIStyle.MUTED)
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(more)
	bottom.add_child(UIStyle.spacer())
	_confirm = UIStyle.gold_button("CONFIRM", 22)
	_confirm.custom_minimum_size = Vector2(180, 58)
	_confirm.disabled = true
	_confirm.pressed.connect(_on_confirm)
	bottom.add_child(_confirm)
	v.add_child(RosterScreen._gap(4))
	v.add_child(bottom)

	var panel := UIStyle.panel(v, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD.darkened(0.2)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	panel.custom_minimum_size.x = PANEL_WIDTH
	_panel_holder.add_child(panel)


func _stat_card(stat: Hero.Stat) -> Control:
	var v := UIStyle.vbox(4)
	v.add_child(UIStyle.label(Hero.stat_name(stat), 16, UIStyle.TEXT.darkened(0.05)))
	var value_row := UIStyle.hbox(8)
	value_row.add_child(UIStyle.label(str(hero.get_stat(stat)), 28, UIStyle.TEXT, 700))
	var gain := UIStyle.label("+%d" % hero.stat_gain(stat), 18, UIStyle.WIN, 700)
	gain.size_flags_vertical = Control.SIZE_SHRINK_END
	value_row.add_child(gain)
	v.add_child(value_row)
	v.add_child(UIStyle.stars(hero.get_potential(stat), 15))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 104
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_pick(stat))
	_cards[stat] = card
	_style_card(card, false)
	return card


func _style_card(card: PanelContainer, picked: bool) -> void:
	var s := UIStyle.box(UIStyle.WIN.darkened(0.78) if picked else UIStyle.PANEL_RAISED, 10,
		UIStyle.WIN if picked else UIStyle.BORDER, 2 if picked else 1)
	s.content_margin_left = 16
	s.content_margin_right = 12
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", s)


func _pick(stat: int) -> void:
	_picked = stat
	for key in _cards:
		_style_card(_cards[key], key == stat)
	_confirm.disabled = false


func _on_confirm() -> void:
	if _picked < 0:
		return
	hero.apply_level_up(_picked as Hero.Stat)
	if hero.pending_level_ups > 0:
		_build()
		return
	finished.emit()
	queue_free()
