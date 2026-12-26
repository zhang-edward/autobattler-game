@tool
class_name Pill
extends PanelContainer

## A small rounded tag, outlined in `color` or filled with it.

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

@onready var _label: Label = $Label

func _ready() -> void:
	_apply()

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
	_label.add_theme_color_override("font_color", UIStyle.DARK_TEXT if filled else color)
