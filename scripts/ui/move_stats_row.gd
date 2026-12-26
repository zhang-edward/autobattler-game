class_name MoveStatsRow
extends HBoxContainer

@onready var _name_label: Label = %NameLabel
@onready var _bar: Control = %Bar
@onready var _damage_label: Label = %DamageLabel
@onready var _hit_label: Label = %HitLabel
@onready var _fatigue_label: Label = %FatigueLabel
@onready var _effect_label: Label = %EffectLabel

## `most` is the most damage any move did
func configure(ability: Ability, stats: MoveStats, most: int, shows_fatigue: bool) -> void:
	_name_label.text = ability.ability_name
	_bar.anchor_right = float(stats.damage) / most
	_damage_label.text = _number(stats.damage)
	_hit_label.text = "%d / %d" % [stats.landed, stats.uses] if ability.attack_type != Ability.AttackType.NONE else ""
	_fatigue_label.text = _number(stats.fatigue)
	_fatigue_label.visible = shows_fatigue
	_effect_label.text = ability.get_stats_text(stats)

func _number(amount: int) -> String:
	return str(amount) if amount > 0 else ""
