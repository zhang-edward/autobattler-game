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
	return StatTooltip.create(stat, value, next_value)
