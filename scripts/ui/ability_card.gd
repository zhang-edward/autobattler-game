class_name AbilityCard
extends Button

const UNAVAILABLE_ALPHA := 0.35

@export var style: StyleBox
@export var broken_style: StyleBox

var ability: Ability

@onready var _name_label: Label = %NameLabel
@onready var _type_pill: Pill = %TypePill
@onready var _knockdown_pill: Pill = %KnockdownPill
@onready var _rule_label: Label = %RuleLabel
@onready var _bonus_label: Label = %BonusLabel
@onready var _damage_label: Label = %DamageLabel
@onready var _stamina_label: Label = %StaminaLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	_type_pill.text = Ability.attack_type_name(ability.attack_type)
	_type_pill.color = UIStyle.ATTACK_TYPE_COLORS[ability.attack_type]
	_knockdown_pill.visible = ability.get_hit().knocks_down
	_rule_label.text = "\n".join(ability.rules.map(func(rule: AbilityRule) -> String: return rule.get_description()))
	_bonus_label.visible = ability.combo_bonus != null
	if ability.combo_bonus != null:
		_bonus_label.text = ability.combo_bonus.get_description()
	var hits := ability.get_hit_count()
	_damage_label.text = "%s%d dmg" % ["%d × " % hits if hits > 1 else "", ability.get_hit().damage]
	_stamina_label.text = "%d stamina" % roundi(ability.stamina_cost)

func set_broken(broken: bool) -> void:
	add_theme_stylebox_override("normal", broken_style if broken else style)
	_rule_label.add_theme_color_override("font_color", UIStyle.LOSS if broken else UIStyle.TEXT)

func set_charged(charged: bool) -> void:
	_bonus_label.add_theme_color_override("font_color", UIStyle.GOLD if charged else UIStyle.MUTED)

## An unavailable card can't be clicked or dragged
func set_available(available: bool) -> void:
	disabled = not available
	modulate.a = 1.0 if available else UNAVAILABLE_ALPHA

func _get_drag_data(at_position: Vector2) -> Variant:
	if disabled:
		return null
	var preview := (load(scene_file_path) as PackedScene).instantiate() as AbilityCard
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	preview.configure(ability)
	preview.position = -at_position
	modulate.a = 0.3
	return self

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		set_available(not disabled)
