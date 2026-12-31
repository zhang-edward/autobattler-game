class_name UIStyle
extends RefCounted

## Colours, fonts and helpers for UI built in code. Panels, buttons and labels in
## scenes get their look from themes/ui_theme.tres.

const FONTS: Dictionary[int, Font] = {
	400: preload("res://themes/fonts/ui_regular.tres"),
	600: preload("res://themes/fonts/ui_semibold.tres"),
	700: preload("res://themes/fonts/ui_bold.tres"),
}

const BG := Color("0e131d")
const PANEL := Color("161e2c")
const BORDER := Color("252f42")
const TEXT := Color("e8ecf2")
const MUTED := Color("8a94a8")
const DIM := Color("5b6578")
const PLAYER := Color("f5a04a")
const OPPONENT := Color("5aa8f5")
const WIN := Color("6fd3a8")
const LOSS := Color("f28b7a")
const GOLD := Color("f2c94c")
const DARK_TEXT := Color("1a1407")

const TYPE_COLORS := {
	Ability.Type.GROUNDED: WIN,
	Ability.Type.AERIAL: Color("6ec6f5"),
	Ability.Type.DOWNED: Color("f07fb0"),
}

const RARITY_COLORS := {
	Ability.Rarity.COMMON: TEXT,
	Ability.Rarity.UNCOMMON: OPPONENT,
	Ability.Rarity.RARE: GOLD,
}

const RADIUS := 12

static func box(color := PANEL, radius := RADIUS, border := BORDER, border_width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_width)
	s.anti_aliasing = true
	return s

static func hbox(separation := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h

static func label(text: String, size := 16, color := TEXT, weight := 400) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONTS[weight])
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## One colour for all of a move's types: the least common one it has
static func types_color(types: int) -> Color:
	for type: Ability.Type in [Ability.Type.DOWNED, Ability.Type.AERIAL, Ability.Type.GROUNDED]:
		if (types & type) != 0:
			return TYPE_COLORS[type]
	return MUTED

## Lets clicks and hovers through `node` and everything in it
static func ignore_mouse(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			ignore_mouse(child)
