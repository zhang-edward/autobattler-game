class_name StatTip
extends PanelContainer

## A panel that explains a stat when hovered: what it does in a fight and
## what this hero's value works out to (see CombatStats). Use it as the
## stat's card, or wrap() a stat row in it.

var stat: Hero.Stat
## The hero's value, or -1 to only describe the stat.
var value := -1
## The value after a level-up pick, or -1.
var next_value := -1


## Wraps `content` (a stat row) in an invisible StatTip.
static func wrap(content: Control, stat_: Hero.Stat, value_ := -1) -> StatTip:
	var tip := StatTip.new()
	tip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tip.add_child(content)
	UIStyle.ignore_mouse(content)
	tip.setup(stat_, value_)
	return tip


func setup(stat_: Hero.Stat, value_ := -1, next_value_ := -1) -> void:
	stat = stat_
	value = value_
	next_value = next_value_
	# PASS: hovering shows the tooltip, clicks still reach a clickable card.
	mouse_filter = Control.MOUSE_FILTER_PASS
	# Needs some tooltip text for the custom tooltip to show.
	tooltip_text = Hero.stat_name(stat)


func _make_custom_tooltip(_for_text: String) -> Object:
	var v := UIStyle.vbox(6)
	v.add_child(UIStyle.label(Hero.stat_name(stat), 18, UIStyle.TEXT, 700))
	var description := UIStyle.label(CombatStats.stat_description(stat), 15, UIStyle.TEXT.darkened(0.1))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 340
	v.add_child(description)
	if value >= 0:
		v.add_child(_effect_row("At %d" % value, CombatStats.stat_effect(stat, value), UIStyle.TEXT))
	if next_value >= 0:
		v.add_child(_effect_row("At %d" % next_value, CombatStats.stat_effect(stat, next_value), UIStyle.WIN))
	var panel := UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UIStyle.MUTED.darkened(0.3)
	return panel


static func _effect_row(title: String, effect: String, color: Color) -> Control:
	var h := UIStyle.hbox(8)
	var t := UIStyle.label(title, 14, UIStyle.MUTED, 600)
	t.custom_minimum_size.x = 48
	h.add_child(t)
	h.add_child(UIStyle.label(effect, 14, color, 700))
	return h
