class_name EnemyPreview
extends HBoxContainer

## The enemy in the coming fight: what it looks like, its health, what's special
## about it and its chains.

const ICON_SIZE := 80.0
const CHAIN_GAP := 18

@onready var _name_label: Label = %NameLabel
@onready var _health_label: Label = %HealthLabel
@onready var _trait_label: Label = %TraitLabel
@onready var _chains: VBoxContainer = %Chains

func configure(node: MapNode) -> void:
	var type := node.enemy
	var icon := EnemyIcon.create(type, ICON_SIZE)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	add_child(icon)
	move_child(icon, 0)
	_name_label.text = type.enemy_name
	_health_label.text = "%d health" % type.get_max_health(node.floor_index)
	if type.max_fatigue > 0:
		_health_label.text += " · %d fatigue" % type.max_fatigue
	_trait_label.visible = type.get_trait_text() != ""
	_trait_label.text = type.get_trait_text()
	for chain in type.chains:
		_chains.add_child(_chain_row(chain))

func _chain_row(chain: Chain) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", CHAIN_GAP)
	var landed: Array[Ability.AttackType] = []
	var extra_damage := 0
	for ability in chain.abilities:
		extra_damage += ability.chain_damage
		var move := UIStyle.hbox(6)
		move.add_child(UIStyle.label(ability.ability_name, 15, UIStyle.TEXT, 600))
		move.add_child(UIStyle.label(_effect_text(ability, landed, extra_damage), 15, UIStyle.MUTED))
		row.add_child(move)
		if ability.get_hit() != null:
			landed.append(ability.attack_type)
	return row

# What it does if the moves before it land
func _effect_text(ability: Ability, landed: Array[Ability.AttackType], extra_damage: int) -> String:
	var hit := ability.get_hit()
	if hit == null:
		return "chain +%d dmg" % ability.chain_damage if ability.chain_damage > 0 else "%+d fatigue" % ability.fatigue
	var damage := hit.damage + extra_damage
	if ability.combo_bonus != null:
		damage += ability.combo_bonus.extra_damage(ability.combo_bonus.progress(landed))
	var text := str(roundi(damage * EnemyType.DAMAGE_SCALE))
	if ability.get_hit_count() > 1:
		text = "%d × %s" % [ability.get_hit_count(), text]
	return text + (" dmg · Knockdown" if hit.knocks_down else " dmg")
