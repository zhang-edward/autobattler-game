class_name AbilitySlot
extends PanelContainer

const PIP_SIZE := 14
const PULSE_SCALE := 0.05
const PULSES_PER_SECOND := 1.6

@export var style: StyleBox
@export var next_style: StyleBox

var _pip_color: Color
var _is_empowered := false
var _pulse_time := 0.0

@onready var _name_label: Label = %NameLabel
@onready var _pips: HBoxContainer = %Pips
@onready var _flames: CPUParticles2D = %Flames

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

## Burns and pulses while the move's combo bonus is ready
func set_empowered(empowered: bool) -> void:
	if empowered == _is_empowered:
		return
	_is_empowered = empowered
	_flames.emitting = empowered
	z_index = 1 if empowered else 0
	_pulse_time = 0.0
	scale = Vector2.ONE
	modulate = Color.WHITE

func _process(delta: float) -> void:
	if not _is_empowered:
		return
	_pulse_time += delta
	var pulse := 0.5 - 0.5 * cos(_pulse_time * TAU * PULSES_PER_SECOND)
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 + PULSE_SCALE * (1.0 + pulse))
	modulate = Color.WHITE.lerp(Color(1.25, 1.2, 1.0), pulse)
