class_name LevelUpDialog
extends Control

## The Level Up pop-up (mockup 05): a page per pending level-up, then emits
## `finished` and closes. Every stat rises. Each stat shows the range it can
## rise by (higher potential rolls higher); the rolls show on the cards
## before the next page.

signal finished

const PANEL_WIDTH := 1030.0

var hero: Hero
var _panel_holder: CenterContainer
var _confirm: Button

var _gain_labels := {}
var _rolling := false
## Seconds the rolled gain shows before the next page.
const ROLL_SHOW_SECONDS := 0.7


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


## Shows the next level-up, or closes when there are none left.
func _next_page() -> void:
	for child in _panel_holder.get_children():
		child.queue_free()
	if hero.pending_level_ups > 0:
		_panel_holder.add_child(_frame(_stat_page()))
	else:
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


static func _card_style() -> StyleBoxFlat:
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.content_margin_left = 16
	s.content_margin_right = 12
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


## "3 more level-ups after this" and the confirm button.
func _bottom() -> Control:
	var bottom := UIStyle.hbox(12)
	var more := hero.pending_level_ups - 1
	if more > 0:
		var label := UIStyle.label("%d more level-up%s after this" % [more, "" if more == 1 else "s"], 15, UIStyle.MUTED)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(label)
	bottom.add_child(UIStyle.spacer())
	_confirm = UIStyle.gold_button("CONFIRM", 22)
	_confirm.custom_minimum_size = Vector2(180, 58)
	_confirm.pressed.connect(_confirm_stat)
	bottom.add_child(_confirm)
	return bottom


func _stat_page() -> Control:
	_rolling = false
	_gain_labels.clear()
	var v := UIStyle.vbox(14)
	var from_level := hero.level - hero.pending_level_ups
	v.add_child(_title("LEVEL UP!", "Lv %d → %d · %s" % [from_level, from_level + 1, hero.type_text()]))
	v.add_child(RosterScreen._gap(6))
	v.add_child(_section("Every stat rises", "Higher potential means a bigger boost"))
	var cards := UIStyle.hbox(12)
	for stat in Hero.Stat.values():
		cards.add_child(_stat_card(stat))
	v.add_child(cards)
	v.add_child(RosterScreen._gap(4))
	v.add_child(_bottom())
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
	card.add_theme_stylebox_override("panel", _card_style())
	return card


func _confirm_stat() -> void:
	if _rolling:
		return
	_rolling = true
	_confirm.disabled = true
	var gains := hero.apply_level_up(League.rng)
	for stat in gains:
		var label: Label = _gain_labels[stat]
		label.text = "→ %d  (+%d)" % [hero.get_stat(stat), gains[stat]]
		label.add_theme_font_size_override("font_size", 22)
	await get_tree().create_timer(ROLL_SHOW_SECONDS).timeout
	_next_page()
