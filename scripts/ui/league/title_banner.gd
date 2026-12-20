class_name TitleBanner
extends Control

## A championship banner hanging from a rail: the season a team won the Pro
## League, in the team's colour. Season 0 is a dashed outline of one still to be
## won.

enum Style { LARGE, TALL, SMALL }

const SIZES := {
	Style.LARGE: Vector2(170, 282),
	Style.TALL: Vector2(82, 282),
	Style.SMALL: Vector2(82, 130),
}
## How far the point hangs below the sides.
const POINTS := {Style.LARGE: 30.0, Style.TALL: 22.0, Style.SMALL: 12.0}
const TROPHY_HEIGHTS := {Style.LARGE: 70.0, Style.TALL: 52.0, Style.SMALL: 34.0}

var season := 0
var color := UIStyle.PLAYER
var style: Style = Style.LARGE


static func create(season_: int, color_: Color, style_: Style) -> TitleBanner:
	var banner := TitleBanner.new()
	banner.season = season_
	banner.color = color_
	banner.style = style_
	banner.custom_minimum_size = SIZES[style_]
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return banner


func _ready() -> void:
	if season <= 0:
		return
	var ink := _ink()
	var v := UIStyle.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	v.offset_top = 14 if style != Style.TALL else 32
	var trophy := CenterContainer.new()
	trophy.add_child(BracketScreen.Trophy.create(ink, TROPHY_HEIGHTS[style]))
	match style:
		Style.LARGE:
			v.add_child(_line("PRO LEAGUE", 15, ink))
			v.add_child(_line("CHAMPIONS", 20, ink))
			v.add_child(RosterScreen._gap(8))
			v.add_child(trophy)
			v.add_child(_line("SEASON", 15, ink))
			v.add_child(_line(str(season), 48, ink))
		Style.TALL:
			v.add_child(trophy)
			v.add_child(RosterScreen._gap(18))
			v.add_child(_line("SEASON", 13, ink))
			v.add_child(_line(str(season), 40, ink))
		Style.SMALL:
			v.add_child(trophy)
			v.add_child(_line(str(season), 28, ink))
	UIStyle.ignore_mouse(v)
	add_child(v)


static func _line(text: String, font_size: int, ink: Color) -> Label:
	var l := UIStyle.label(text, font_size, ink, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Dark lettering, or light on a dark team colour.
func _ink() -> Color:
	return UIStyle.DARK_TEXT if color.get_luminance() > 0.35 else UIStyle.TEXT


func _draw() -> void:
	if season <= 0:
		var outline := _shape(2.0)
		for i in range(1, outline.size()):
			draw_dashed_line(outline[i - 1], outline[i], UIStyle.DIM, 2.0, 9.0)
		return
	draw_colored_polygon(_shape(0.0), color)
	var trim := _shape(6.0)
	trim.append(trim[0])
	draw_polyline(trim, _ink(), 2.0, true)


## The banner's outline `inset` from the edge, from the top right clockwise
## to the top left.
func _shape(inset: float) -> PackedVector2Array:
	var point: float = POINTS[style]
	return PackedVector2Array([
		Vector2(size.x - inset, inset), Vector2(size.x - inset, size.y - point - inset),
		Vector2(size.x * 0.5, size.y - inset), Vector2(inset, size.y - point - inset), Vector2(inset, inset),
	])
