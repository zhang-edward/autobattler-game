@tool
class_name Pill
extends PanelContainer

## A small rounded tag, e.g. "YOU", a W/L result or an archetype. Outlined
## in `color`, or filled with it (dark text) when `filled`. The box itself
## comes from the theme's Pill type; only the colours change here.

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/pill.tscn"

@export var text := "":
	set(value):
		text = value
		_apply()
@export var color := Color("8a94a8"):
	set(value):
		color = value
		_apply()
@export var filled := false:
	set(value):
		filled = value
		_apply()
@export var font_size := 12:
	set(value):
		font_size = value
		_apply()
## Text colour, if not the outline colour (outlined) or dark (filled).
@export var text_color := Color(0, 0, 0, 0):
	set(value):
		text_color = value
		_apply()

## A move this pill names: hovering shows its MoveTooltip.
var move: MoveInfo:
	set(value):
		move = value
		# Needs some tooltip text for the custom tooltip to show.
		tooltip_text = move.move_name if move != null else ""

@onready var _label: Label = $Label


static func create(text_: String, color_: Color, filled_ := false, font_size_ := 12, min_width := 0.0) -> Pill:
	var pill := (load(SCENE) as PackedScene).instantiate() as Pill
	pill.text = text_
	pill.color = color_
	pill.filled = filled_
	pill.font_size = font_size_
	pill.custom_minimum_size.x = min_width
	return pill


## A filled pill in the hero's archetype colour, e.g. "Zoner".
static func archetype(archetype_: Ability.Archetype, font_size_ := 13) -> Pill:
	return create(Ability.archetype_name(archetype_), UIStyle.ARCHETYPE_COLORS[archetype_], true, font_size_)


func _ready() -> void:
	_apply()


## Null (a plain text tooltip) unless the pill names a move.
func _make_custom_tooltip(_for_text: String) -> Object:
	return MoveTooltip.create(move) if move != null else null


func _apply() -> void:
	if not is_node_ready():
		return
	var box := get_theme_stylebox("panel", "Pill").duplicate() as StyleBoxFlat
	if box != null:
		box.bg_color = color if filled else Color(0, 0, 0, 0)
		box.border_color = color
		box.set_border_width_all(0 if filled else 1)
		add_theme_stylebox_override("panel", box)
	_label.text = text
	_label.add_theme_font_size_override("font_size", font_size)
	var label_color := text_color if text_color.a > 0.0 else (UIStyle.DARK_TEXT if filled else color)
	_label.add_theme_color_override("font_color", label_color)
