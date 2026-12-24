class_name SequenceSlot
extends Button

const GLOW_SIZE := 16
const BADGE_RADIUS := 14.0
const UNCHARGED_BADGE := Color(0.5, 0.5, 0.55)
const DIMMED_ALPHA := 0.35
const SELECTED_SCALE := 1.1

@export var style: StyleBoxFlat
@export var broken_style: StyleBoxFlat

var ability: Ability
var _broken := false
var _charged := false
var _dimmed := false
var _badge: BoostIcon
var _tween: Tween

@onready var _name_label: Label = %NameLabel
@onready var _order_label: Label = %OrderLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	if ability.combo_bonus != null:
		_badge = BoostIcon.new()
		_badge.boost_name = ability.combo_bonus.get_icon()
		_badge.scale = Vector2.ONE * BADGE_RADIUS / BoostIcon.RADIUS
		_badge.position = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y - 4.0)
		_badge.modulate = UNCHARGED_BADGE
		add_child(_badge)
	_update_style()

func set_order(index: int) -> void:
	_order_label.text = str(index + 1)

func set_broken(broken: bool) -> void:
	_broken = broken
	_update_style()

## Glows, with its bonus icon lit
func set_charged(charged: bool) -> void:
	_charged = charged
	if _badge != null:
		_badge.modulate = Color.WHITE if charged else UNCHARGED_BADGE
	_update_style()

func set_selected(selected: bool) -> void:
	scale = Vector2.ONE * (SELECTED_SCALE if selected else 1.0)
	z_index = 1 if selected else 0

func set_dimmed(dimmed: bool) -> void:
	_dimmed = dimmed
	modulate.a = DIMMED_ALPHA if dimmed else 1.0

# The first placement is instant
func move_to(target: Vector2, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	if not has_meta("placed"):
		set_meta("placed", true)
		position = target
		return
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_property(self, "position", target, seconds)

# The border shows the move's type
func _update_style() -> void:
	var box := (broken_style if _broken else style).duplicate() as StyleBoxFlat
	if not _broken:
		box.border_color = UIStyle.ATTACK_TYPE_COLORS[ability.attack_type]
	if _charged:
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
	preview.position = -at_position
	modulate.a = 0.3
	return self

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		set_dimmed(_dimmed)
