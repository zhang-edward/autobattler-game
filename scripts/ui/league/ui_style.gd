class_name UIStyle
extends RefCounted

## The look of the league screens, from the mockups in mockups/sports-sim/.
## Panels, buttons and label styles live in the league theme
## (themes/league_theme.tres, as type variations like Card or
## PrimaryButton), used by the screens and prefabs in prefabs/ui/league/.
## This holds the colours, the fonts, and helpers for the screens still
## built in code.

const PORTRAIT_SCENE := preload("res://prefabs/ui/portrait.tscn")
const THEME := preload("res://themes/league_theme.tres")
## The theme's fonts by weight (themes/fonts/).
const FONTS := {
	"400-false": preload("res://themes/fonts/ui_regular.tres"),
	"600-false": preload("res://themes/fonts/ui_semibold.tres"),
	"700-false": preload("res://themes/fonts/ui_bold.tres"),
	"700-true": preload("res://themes/fonts/ui_bold_italic.tres"),
}

# Palette
const BG := Color("0e131d")
const PANEL := Color("161e2c")
const PANEL_RAISED := Color("1c2536")
const BORDER := Color("252f42")
const TEXT := Color("e8ecf2")
const MUTED := Color("8a94a8")
const DIM := Color("5b6578")
## The player's colour (orange) and the opponent's (blue).
const PLAYER := Color("f5a04a")
const OPPONENT := Color("5aa8f5")
const WIN := Color("6fd3a8")
const LOSS := Color("f28b7a")
const GOLD := Color("f2c94c")
## Background of the player's row in tables.
const PLAYER_ROW := Color("2b2319")
## Background of a selected row or card that's another team's.
const OPPONENT_ROW := Color("182a45")
const DARK_TEXT := Color("1a1407")
const PSYCHIC := Color("b49cf5")
const EXP := Color("6fd3c0")
## Mastery badges.
const BADGE := Color("2a3448")
## Hero EXP bars.
const LEVEL := Color("5aa8f5")

## Each archetype's colour (pills, accents).
const ARCHETYPE_COLORS := {
	Ability.Archetype.AERIAL: Color("6ec6f5"),
	Ability.Archetype.WALL_SLAMMER: GOLD,
	Ability.Archetype.GRAPPLER: Color("f07fb0"),
	Ability.Archetype.ZONER: PSYCHIC,
	Ability.Archetype.COMBO: WIN,
}

## Each attack type's colour on the player's moves.
const ATTACK_TYPE_COLORS := {
	Ability.AttackType.STRIKE: WIN,
	Ability.AttackType.AERIAL: Color("6ec6f5"),
	Ability.AttackType.WALL_SLAM: GOLD,
	Ability.AttackType.GRAB: Color("f07fb0"),
	Ability.AttackType.PROJECTILE: PSYCHIC,
	Ability.AttackType.NONE: MUTED,
}

const RADIUS := 12

static var _fonts := {}


## The UI font at a weight (400 regular, 600 semibold, 700 bold, 800 heavy).
## Uses Inter if installed, else the system UI font.
static func font(weight := 400, italic := false) -> Font:
	# Above bold, Segoe UI jumps to Black, which is much heavier than the
	# mockups' headings. Inter's 800 is fine but most players won't have it.
	weight = mini(weight, 700)
	var key := "%d-%s" % [weight, italic]
	if FONTS.has(key):
		return FONTS[key]
	if not _fonts.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Inter", "Segoe UI", "Helvetica Neue", "Arial"])
		f.font_weight = weight
		f.font_italic = italic
		_fonts[key] = f
	return _fonts[key]


## The league theme, for a screen root: default font and text colour, and
## the type variations the prefabs use.
static func theme() -> Theme:
	return THEME


# ----- boxes -----

static func box(color := PANEL, radius := RADIUS, border := BORDER, border_width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_width)
	s.anti_aliasing = true
	return s


## A rounded panel holding `content`, padded on every side.
static func panel(content: Control = null, padding := 20, color := PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(color)
	s.set_content_margin_all(padding)
	p.add_theme_stylebox_override("panel", s)
	if content != null:
		p.add_child(content)
	return p


static func vbox(separation := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


## Makes `node` and everything inside it let clicks and hovers through to
## whatever is underneath (e.g. a clickable row or card).
static func ignore_mouse(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			ignore_mouse(child)


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


# ----- text -----

static func label(text: String, size := 16, color := TEXT, weight := 400, italic := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, italic))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Small uppercase section heading, e.g. "WEEK 7 RESULTS".
static func heading(text: String, color := MUTED) -> Label:
	return label(text.to_upper(), 13, color, 700)


## A small rounded tag, e.g. "YOU" or a W/L result.
## (The Pill prefab; see Pill.)
static func pill(text: String, color: Color, filled := false, size := 12, min_width := 0.0) -> Pill:
	return Pill.create(text, color, filled, size, min_width)


## A move's mastery (Mastery) as a small badge: "M2", or "Mastery 2" with
## `long`. Yellow when `highlight` (it just went up).
static func rank_badge(rank: int, size := 13, long := false, highlight := false) -> PanelContainer:
	var p := PanelContainer.new()
	var color := GOLD if highlight else BADGE
	var s := box(color, 4, color, 0)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	var l := label(Mastery.long_text(rank) if long else Mastery.short_text(rank), size, DARK_TEXT if highlight else TEXT, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## A filled pill in the hero's archetype colour, e.g. "Zoner".
static func archetype_pill(archetype: Ability.Archetype, size := 13) -> Pill:
	return Pill.archetype(archetype, size)


## A small box with a muted title over a bold value, e.g. "Fights / 9".
static func stat_tile(title: String, value: String, value_color := TEXT, value_size := 19) -> PanelContainer:
	var v := vbox(0)
	v.add_child(label(title, 12, MUTED))
	v.add_child(label(value, value_size, value_color, 700))
	var p := PanelContainer.new()
	var s := box(PANEL_RAISED, 6, BORDER, 1)
	s.content_margin_left = 10
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	p.add_child(v)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## A grid of stat tiles, `columns` wide. Each entry is [title, value] or
## [title, value, colour].
static func tile_grid(entries: Array, columns: int, value_size := 19) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for entry in entries:
		var c: Color = entry[2] if entry.size() > 2 else TEXT
		grid.add_child(stat_tile(entry[0], entry[1], c, value_size))
	return grid


## "★★★": a hero's stars as text, for one-line sublines.
static func star_text(count: int) -> String:
	return "★".repeat(count)


## `filled` of 5 stars: gold ones drawn over a row of dim ones.
static func stars(filled: int, size := 18) -> Label:
	var l := Label.new()
	l.text = "★".repeat(Hero.MAX_STARS)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", DIM)
	var lit := Label.new()
	lit.text = "★".repeat(filled)
	lit.add_theme_font_size_override("font_size", size)
	lit.add_theme_color_override("font_color", GOLD)
	l.add_child(lit)
	return l


## A thin progress bar, e.g. a mastery bar.
static func thin_bar(fraction: float, color: Color, height := 6.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background", box(BG, int(height / 2.0), BG, 0))
	bar.add_theme_stylebox_override("fill", box(color, int(height / 2.0), color, 0))
	return bar


## A rounded box with a dashed outline (e.g. an open roster spot).
static func dashed_box(content: Control, min_height := 64.0) -> Control:
	var d := DashedBox.new()
	d.custom_minimum_size.y = min_height
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(content)
	d.add_child(center)
	return d


class DashedBox extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], UIStyle.BORDER.lightened(0.15), 1.5, 6.0)


## A panel's title row, e.g. "SEASON MATCH STATS" with "Season 2" on the right.
static func section_header(title: String, right_text := "", right: Control = null) -> HBoxContainer:
	var h := hbox(8)
	h.add_child(label(title.to_upper(), 19, TEXT, 800))
	h.add_child(spacer())
	if right_text != "":
		var r := label(right_text, 14, MUTED)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
	if right != null:
		h.add_child(right)
	return h


# ----- buttons -----

## The big orange call-to-action button.
static func primary_button(text: String, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font(800))
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, DARK_TEXT)
	b.add_theme_stylebox_override("normal", box(PLAYER, 10, PLAYER, 0))
	b.add_theme_stylebox_override("hover", box(PLAYER.lightened(0.12), 10, PLAYER, 0))
	b.add_theme_stylebox_override("pressed", box(PLAYER.darkened(0.12), 10, PLAYER, 0))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 10, TEXT, 0))
	b.add_theme_stylebox_override("disabled", box(PANEL_RAISED, 10, BORDER, 1))
	b.add_theme_color_override("font_disabled_color", DIM)
	return b


## The gold button, for the big moments.
static func gold_button(text: String, size := 20) -> Button:
	var b := primary_button(text, size)
	b.add_theme_stylebox_override("normal", box(GOLD, 10, GOLD, 0))
	b.add_theme_stylebox_override("hover", box(GOLD.lightened(0.1), 10, GOLD, 0))
	b.add_theme_stylebox_override("pressed", box(GOLD.darkened(0.1), 10, GOLD, 0))
	return b


## A quieter outlined button.
static func secondary_button(text: String, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font(600))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _padded(box(PANEL, 10, BORDER, 1)))
	b.add_theme_stylebox_override("hover", _padded(box(PANEL_RAISED, 10, MUTED, 1)))
	b.add_theme_stylebox_override("pressed", _padded(box(BG, 10, MUTED, 1)))
	b.add_theme_stylebox_override("disabled", _padded(box(PANEL_RAISED, 10, BORDER, 1)))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 10, TEXT, 0))
	b.add_theme_color_override("font_disabled_color", MUTED)
	return b


static func _padded(s: StyleBoxFlat, horizontal := 20) -> StyleBoxFlat:
	s.content_margin_left = horizontal
	s.content_margin_right = horizontal
	return s


## A dropdown menu in the league style (e.g. the lineup swap menu).
static func popup_menu() -> PopupMenu:
	var menu := PopupMenu.new()
	var panel_box := box(PANEL_RAISED, 8, MUTED.darkened(0.35), 1)
	panel_box.set_content_margin_all(6)
	menu.add_theme_stylebox_override("panel", panel_box)
	var hover := box(PLAYER_ROW, 6, PLAYER.darkened(0.3), 1)
	hover.content_margin_left = 10
	hover.content_margin_right = 10
	menu.add_theme_stylebox_override("hover", hover)
	menu.add_theme_font_override("font", font(500))
	menu.add_theme_font_size_override("font_size", 17)
	menu.add_theme_color_override("font_color", TEXT)
	menu.add_theme_color_override("font_hover_color", PLAYER)
	menu.add_theme_constant_override("v_separation", 14)
	menu.add_theme_constant_override("item_start_padding", 12)
	menu.add_theme_constant_override("item_end_padding", 16)
	return menu


# ----- portraits -----

## A hero's face in a rounded square of `size` pixels.
static func portrait(hero: Hero, size := 48.0) -> Control:
	var frame := PanelContainer.new()
	var s := box(PANEL_RAISED, 8, BORDER, 0)
	frame.add_theme_stylebox_override("panel", s)
	frame.custom_minimum_size = Vector2(size, size)
	frame.clip_contents = true
	if hero == null or hero.portrait_config == null:
		return frame
	var face := PORTRAIT_SCENE.instantiate() as Portrait
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.custom_minimum_size = Vector2(size, size)
	for layer in face.get_children():
		if layer is TextureRect:
			(layer as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			(layer as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(face)
	# The layers are @onready, so render once the face is in the tree.
	face.ready.connect(face.render_portrait.bind(hero.portrait_config), CONNECT_ONE_SHOT)
	return frame


# ----- formatting -----

## "$84", "$1,260" (salaries are in the tens to low hundreds).
static func money(amount: int) -> String:
	return ("−" if amount < 0 else "") + "$" + thousands(absi(amount))


## ".857", "1.000"
static func win_pct(pct: float) -> String:
	if pct >= 1.0:
		return "1.000"
	return (".%03d" % roundi(pct * 1000.0))


static func signed(value: int) -> String:
	return "+%d" % value if value > 0 else str(value)


## "1st", "2nd", "11th"
static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	match n % 10:
		1: return "%dst" % n
		2: return "%dnd" % n
		3: return "%drd" % n
	return "%dth" % n


## "1,840"
static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## The last word of a team name, e.g. "Titans".
static func short_team_name(team: Team) -> String:
	var words := team.team_name.split(" ")
	return words[words.size() - 1] if words.size() > 0 else team.team_name
