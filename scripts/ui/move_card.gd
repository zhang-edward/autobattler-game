class_name MoveCard
extends Button

var ability: Ability

@onready var _name_label: Label = %NameLabel
@onready var _info_label: Label = %InfoLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	var hits := ability.get_hit_count()
	var damage := "%d dmg" % ability.get_hit().damage
	var info: Array[String] = [damage if hits == 1 else "%d × %s" % [hits, damage]]
	if ability.user_state == Ability.UserState.AERIAL:
		info.append("Air")
	if ability.get_hit().knocks_down:
		info.append("Knockdown")
	_info_label.text = " · ".join(info)

func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := duplicate(0) as Control
	preview.modulate.a = 0.8
	set_drag_preview(preview)
	return self
