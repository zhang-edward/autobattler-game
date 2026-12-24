class_name AbilitySlot
extends PanelContainer

@export var style: StyleBox
@export var next_style: StyleBox

@onready var _name_label: Label = %NameLabel

func configure(ability: Ability) -> void:
	_name_label.text = ability.ability_name

func set_next(is_next: bool) -> void:
	add_theme_stylebox_override("panel", next_style if is_next else style)
	_name_label.add_theme_color_override("font_color", UIStyle.DARK_TEXT if is_next else UIStyle.MUTED)
