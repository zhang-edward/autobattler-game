class_name SequenceSlot
extends Button

const GLOW_SIZE := 16
const BADGE_RADIUS := 14.0
const UNCHARGED_BADGE := Color(0.5, 0.5, 0.55)
const DIMMED_ALPHA := 0.35
const FONT_SHARE := 0.157

@export var style: StyleBoxFlat

var ability: Ability
var is_charged := false
var _dimmed := false
var _badge: BoostIcon

@onready var _name_label: Label = %NameLabel
@onready var _cooldown_label: Label = %CooldownLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	_cooldown_label.text = AbilityCard.seconds(ability.cooldown)
	if ability.combo_bonus != null:
		_badge = BoostIcon.new()
		_badge.boost_name = ability.combo_bonus.get_icon()
		_badge.scale = Vector2.ONE * BADGE_RADIUS / BoostIcon.RADIUS
		_badge.modulate = UNCHARGED_BADGE
		add_child(_badge)
	set_diameter(custom_minimum_size.x)
	_update_style()

## Smaller when there are many moves in the chain
func set_diameter(diameter: float) -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	_name_label.add_theme_font_size_override("font_size", roundi(diameter * FONT_SHARE))
	if _badge != null:
		_badge.position = Vector2(diameter * 0.5, diameter - 4.0)

## Glows, with its bonus icon lit
func set_charged(charged: bool) -> void:
	is_charged = charged
	if _badge != null:
		_badge.modulate = Color.WHITE if charged else UNCHARGED_BADGE
	_update_style()

func set_dimmed(dimmed: bool) -> void:
	_dimmed = dimmed
	modulate.a = DIMMED_ALPHA if dimmed else 1.0

## Whether its cooldown is the chain's
func set_slowest(is_slowest: bool) -> void:
	_cooldown_label.add_theme_color_override("font_color", UIStyle.PLAYER if is_slowest else UIStyle.MUTED)

# The border shows the move's type
func _update_style() -> void:
	var box := style.duplicate() as StyleBoxFlat
	box.border_color = UIStyle.ATTACK_TYPE_COLORS[ability.attack_type]
	if is_charged:
		box.shadow_color = Color(UIStyle.GOLD, 0.55)
		box.shadow_size = GLOW_SIZE
	for state in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, box)

func _get_drag_data(at_position: Vector2) -> Variant:
	var preview := (load(scene_file_path) as PackedScene).instantiate() as SequenceSlot
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	preview.configure(ability)
	preview.set_diameter(custom_minimum_size.x)
	preview.position = -at_position
	modulate.a = 0.3
	return self

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		set_dimmed(_dimmed)
