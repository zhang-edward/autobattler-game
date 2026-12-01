class_name MoveCooldownIcon
extends HBoxContainer

const USABLE_TINT := Color(0.4, 1.0, 0.4)
const UNUSABLE_TINT := Color(1.0, 0.35, 0.35)

@onready var _icon: TextureRect = $Icon
@onready var _overlay: ColorRect = $Icon/Overlay
@onready var _name_label: Label = $NameLabel

var ability: Ability

func configure(a: Ability) -> void:
	ability = a
	_name_label.text = a.ability_name
	tooltip_text = a.get_description()

func refresh(cooldown_left: float, can_use: bool) -> void:
	_icon.modulate = USABLE_TINT if can_use else UNUSABLE_TINT
	var fraction := clampf(cooldown_left / ability.cooldown, 0.0, 1.0) if ability.cooldown > 0.0 else 0.0
	_overlay.anchor_top = 1.0 - fraction
