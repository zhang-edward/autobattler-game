class_name AbilitySlot
extends PanelContainer

const PIP_SIZE := 14
const SMALL_PIP_SIZE := 8
# Narrower than this, a move has small pips
const SMALL_WIDTH := 120.0
const FONT_SHARE := 0.13
const MIN_FONT_SIZE := 13
const MAX_FONT_SIZE := 22
const PULSE_SCALE := 0.05
const PULSES_PER_SECOND := 1.6

@export var style: StyleBox
@export var next_style: StyleBox
@export var junk_style: StyleBox
@export var next_junk_style: StyleBox

var _ability: Ability
var _pip_color: Color
var _pip_size := PIP_SIZE
var _is_empowered := false
var _pulse_time := 0.0

@onready var _name_label: Label = %NameLabel
@onready var _uses_label: Label = %UsesLabel
@onready var _pips: HBoxContainer = %Pips
@onready var _flames: CPUParticles2D = %Flames

## Before the first configure, and again when there are fewer moves
func set_width(width: float) -> void:
	custom_minimum_size.x = width
	_name_label.add_theme_font_size_override("font_size", clampi(roundi(width * FONT_SHARE), MIN_FONT_SIZE, MAX_FONT_SIZE))
	_flames.position.x = width * 0.5
	_flames.emission_rect_extents.x = width * 0.5
	_pip_size = SMALL_PIP_SIZE if width < SMALL_WIDTH else PIP_SIZE
	for pip: Control in _pips.get_children():
		pip.custom_minimum_size = Vector2(_pip_size, _pip_size)

## Called again when the sequence changes and this place holds another move
func configure(ability: Ability) -> void:
	if ability == _ability:
		return
	_ability = ability
	_name_label.text = ability.ability_name
	_uses_label.visible = ability.uses > 0 and ability.turns_into == null
	for pip in _pips.get_children():
		pip.free()
	if ability.combo_bonus == null:
		return
	_pip_color = UIStyle.ATTACK_TYPE_COLORS[ability.combo_bonus.attack_type]
	for i in ability.combo_bonus.count:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(_pip_size, _pip_size)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)

## Fills one pip for each landed move charging the bonus
func set_progress(progress: int) -> void:
	for i in _pips.get_child_count():
		(_pips.get_child(i) as Panel).add_theme_stylebox_override("panel",
			UIStyle.box(_pip_color if i < progress else UIStyle.DIM, _pip_size / 2, UIStyle.BG, 2))

func set_uses_left(uses_left: int) -> void:
	_uses_label.text = str(uses_left)

func set_next(is_next: bool) -> void:
	var is_junk := _ability is JunkAbility
	if is_next:
		add_theme_stylebox_override("panel", next_junk_style if is_junk else next_style)
	else:
		add_theme_stylebox_override("panel", junk_style if is_junk else style)
	var color := UIStyle.DARK_TEXT if is_next else (UIStyle.LOSS if is_junk else UIStyle.MUTED)
	_name_label.add_theme_color_override("font_color", color)
	_uses_label.add_theme_color_override("font_color", color)

## Burns and pulses while the move is ready to do something extra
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
