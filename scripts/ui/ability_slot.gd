class_name AbilitySlot
extends PanelContainer

const PIP_SIZE := 14

@export var style: StyleBox
@export var next_style: StyleBox

var _pip_color: Color

@onready var _name_label: Label = %NameLabel
@onready var _pips: HBoxContainer = %Pips

func configure(ability: Ability) -> void:
	_name_label.text = ability.ability_name
	if ability.combo_bonus == null:
		return
	_pip_color = UIStyle.ATTACK_TYPE_COLORS[ability.combo_bonus.attack_type]
	for i in ability.combo_bonus.count:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(PIP_SIZE, PIP_SIZE)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)

## Fills one pip for each landed move charging the bonus
func set_progress(progress: int) -> void:
	for i in _pips.get_child_count():
		(_pips.get_child(i) as Panel).add_theme_stylebox_override("panel",
			UIStyle.box(_pip_color if i < progress else UIStyle.DIM, PIP_SIZE / 2, UIStyle.BG, 2))

func set_next(is_next: bool) -> void:
	add_theme_stylebox_override("panel", next_style if is_next else style)
	_name_label.add_theme_color_override("font_color", UIStyle.DARK_TEXT if is_next else UIStyle.MUTED)
