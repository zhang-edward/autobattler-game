class_name AbilityCard
extends Button

var ability: Ability
var is_draggable := true

@onready var _name_label: Label = %NameLabel
@onready var _type_pill: Pill = %TypePill
@onready var _knockdown_pill: Pill = %KnockdownPill
@onready var _stagger_pill: Pill = %StaggerPill
@onready var _fatigue_pill: Pill = %FatiguePill
@onready var _bonus_label: Label = %BonusLabel
@onready var _uses_label: Label = %UsesLabel
@onready var _damage_label: Label = %DamageLabel
@onready var _cooldown_label: Label = %CooldownLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	var hit := ability.get_hit()
	_type_pill.visible = hit != null
	_type_pill.text = Ability.attack_type_name(ability.attack_type)
	_type_pill.color = UIStyle.ATTACK_TYPE_COLORS[ability.attack_type]
	_knockdown_pill.visible = hit != null and hit.knocks_down
	_stagger_pill.visible = hit != null and hit.staggers
	_fatigue_pill.visible = ability.fatigue != 0
	_fatigue_pill.text = "%+d Fatigue" % ability.fatigue
	_bonus_label.text = ability.combo_bonus.get_description() if ability.combo_bonus != null else ability.get_chain_text()
	_bonus_label.visible = _bonus_label.text != ""
	_uses_label.text = ""
	if ability.uses > 0 and ability.turns_into == null:
		_uses_label.text = "%d uses, then exhausts" % ability.uses
	elif ability.uses > 0:
		_uses_label.text = "%d uses, then exhausts into\n%s: %s" % [ability.uses, ability.turns_into.ability_name, ability.turns_into.get_description()]
	_uses_label.visible = _uses_label.text != ""
	_damage_label.text = ""
	_cooldown_label.text = "%s cooldown" % seconds(ability.cooldown)
	if hit != null:
		var hits := ability.get_hit_count()
		_damage_label.text = "%s%d dmg" % ["%d × " % hits if hits > 1 else "", hit.damage]

static func seconds(amount: float) -> String:
	return String.num(amount).trim_suffix(".0") + "s"

func set_charged(charged: bool) -> void:
	_bonus_label.add_theme_color_override("font_color", UIStyle.GOLD if charged else UIStyle.MUTED)

func _get_drag_data(at_position: Vector2) -> Variant:
	if not is_draggable:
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
		modulate.a = 1.0
