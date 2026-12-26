class_name EnemyPreview
extends HBoxContainer

## One enemy type in the coming fight: what it looks like, how many there are,
## what's special about it and its attacks.

const ICON_SIZE := 80.0

@onready var _name_label: Label = %NameLabel
@onready var _health_label: Label = %HealthLabel
@onready var _trait_label: Label = %TraitLabel
@onready var _attacks: VBoxContainer = %Attacks

func configure(type: EnemyType, count: int) -> void:
	var icon := EnemyIcon.create(type, ICON_SIZE)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	add_child(icon)
	move_child(icon, 0)
	_name_label.text = type.enemy_name if count == 1 else "%s ×%d" % [type.enemy_name, count]
	_health_label.text = "%d health" % type.get_max_health()
	if type.max_fatigue > 0:
		_health_label.text += " · %d fatigue" % type.max_fatigue
	_trait_label.visible = type.get_trait_text() != ""
	_trait_label.text = type.get_trait_text()
	for ability in type.abilities:
		var row := UIStyle.hbox(8)
		row.add_child(UIStyle.label(ability.ability_name, 15, UIStyle.TEXT, 600))
		var damage := "%d dmg" % roundi(ability.get_hit().damage * EnemyType.DAMAGE_SCALE)
		row.add_child(UIStyle.label(damage + " · Knockdown" if ability.get_hit().knocks_down else damage, 15, UIStyle.MUTED))
		_attacks.add_child(row)
