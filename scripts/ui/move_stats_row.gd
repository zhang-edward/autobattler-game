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
	_effect_label.text = _effect_text(ability, stats)

func _number(amount: int) -> String:
	return str(amount) if amount > 0 else ""

# What the move did for the player. Shows 0 if it never worked.
func _effect_text(ability: Ability, stats: MoveStats) -> String:
	if ability.fatigue < 0:
		return "Fatigue recovered: %d in %d uses" % [stats.fatigue_recovered, stats.uses]
	if ability.chain_damage > 0:
		return "Chain damage: +%d" % (ability.chain_damage * stats.uses)
	if ability.combo_bonus is LifestealBonus or stats.healing > 0:
		return "Healing: %d" % stats.healing
	if ability.combo_bonus is SpeedBonus:
		return "Speed boosts: %d" % stats.speed_boosts
	if ability.doubles_next:
		return "Attacks doubled: %d" % stats.doubled
	if ability.prevents_break:
		return "Breaks prevented: %d" % stats.breaks_prevented
	return ""
