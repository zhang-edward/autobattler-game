class_name AbilitySlot
extends PanelContainer

const PIP_SIZE := 14
const SMALL_PIP_SIZE := 8
const SMALL_WIDTH := 120.0
const FONT_SHARE := 0.13
const MIN_FONT_SIZE := 13
const MAX_FONT_SIZE := 22
const PULSE_SCALE := 0.1
const PULSES_PER_SECOND := 2.0
const DIMMED_ALPHA := 0.45

@export var style: StyleBox
@export var in_use_style: StyleBox

var _ability: Ability
var _pip_color: Color
var _pip_size := PIP_SIZE
var _is_in_use := false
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

func configure(ability: Ability) -> void:
	if ability == _ability:
		return
	_ability = ability
	_name_label.text = ability.ability_name
	for pip in _pips.get_children():
		pip.free()
	var bonus := ability.get_combo_bonus()
	if bonus == null:
		return
	_pip_color = UIStyle.ATTACK_TYPE_COLORS[bonus.attack_type]
	for i in bonus.count:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(_pip_size, _pip_size)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)

func set_progress(progress: int) -> void:
	for i in _pips.get_child_count():
		(_pips.get_child(i) as Panel).add_theme_stylebox_override("panel",
			UIStyle.box(_pip_color if i < progress else UIStyle.DIM, _pip_size / 2, UIStyle.BG, 2))

## -1: no limit
func set_uses_left(uses_left: int) -> void:
	_uses_label.visible = uses_left >= 0
	_uses_label.text = str(uses_left)

func set_in_use(in_use: bool, burns: bool) -> void:
	_flames.emitting = burns
	if in_use == _is_in_use:
		return
	_is_in_use = in_use
	add_theme_stylebox_override("panel", in_use_style if in_use else style)
	var color := UIStyle.DARK_TEXT if in_use else UIStyle.TEXT
	_name_label.add_theme_color_override("font_color", color)
	_uses_label.add_theme_color_override("font_color", color)
	z_index = 1 if in_use else 0
	_pulse_time = 0.0
	scale = Vector2.ONE
	modulate = Color.WHITE

func set_dimmed(dimmed: bool) -> void:
	modulate.a = DIMMED_ALPHA if dimmed else 1.0

# Starts at its biggest, so it shows on quick moves too
func _process(delta: float) -> void:
	if not _is_in_use:
		return
	var pulse := 0.5 + 0.5 * cos(_pulse_time * TAU * PULSES_PER_SECOND)
	_pulse_time += delta
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 + PULSE_SCALE * pulse)
	modulate = Color.WHITE.lerp(Color(1.25, 1.2, 1.0), pulse)
