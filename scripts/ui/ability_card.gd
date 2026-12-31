class_name AbilityCard
extends Button

const HOVER_GAP := 10.0

var ability: Ability
var is_draggable := true

@onready var _name_label: Label = %NameLabel
@onready var _type_pills: Dictionary[Ability.Type, Node] = {
	Ability.Type.GROUNDED: %GroundedPill,
	Ability.Type.AERIAL: %AerialPill,
	Ability.Type.DOWNED: %DownedPill,
}
@onready var _passive_pill: Pill = %PassivePill
@onready var _state_pill: Pill = %StatePill
@onready var _effect_pill: Pill = %EffectPill
@onready var _effect_label: Label = %EffectLabel
@onready var _uses_label: Label = %UsesLabel
@onready var _upgrade_label: Label = %UpgradeLabel
@onready var _damage_label: Label = %DamageLabel
@onready var _cooldown_label: Label = %CooldownLabel

func configure(ability_: Ability) -> void:
	ability = ability_
	_name_label.text = ability.ability_name
	_name_label.add_theme_color_override("font_color", UIStyle.RARITY_COLORS[ability.rarity])
	var hit := ability.get_hit()
	for type in _type_pills:
		var pill := _type_pills[type] as Pill
		pill.visible = ability.hits(type)
		pill.color = UIStyle.TYPE_COLORS[type]
	_passive_pill.visible = ability.is_passive()
	_state_pill.text = hit.get_state_text() if hit != null else ""
	_state_pill.visible = _state_pill.text != ""
	_effect_pill.text = ability.get_pill_text()
	_effect_pill.visible = _effect_pill.text != ""
	_effect_label.text = ability.get_text()
	_effect_label.visible = _effect_label.text != ""
	_uses_label.text = ability.get_uses_text()
	_uses_label.visible = _uses_label.text != ""
	_damage_label.text = ""
	_cooldown_label.text = "+%s cooldown" % seconds(ability.chain_cooldown)
	if hit != null:
		var hits := ability.get_hit_count()
		_damage_label.text = "%s%d dmg" % ["%d × " % hits if hits > 1 else "", hit.damage]

## What upgrading the move would change
func show_upgrade() -> void:
	_upgrade_label.text = ability.upgrade.get_text(ability)
	_upgrade_label.show()

## Shows the slot's move right below it, or above if there's no room. Hides without a slot.
func show_next_to(slot: SequenceSlot) -> void:
	visible = slot != null
	if slot == null:
		return
	configure(slot.ability)
	set_charged(slot.is_charged)
	reset_size()
	var rect := slot.get_global_rect()
	var y := rect.end.y + HOVER_GAP
	if y + size.y > get_viewport_rect().size.y:
		y = rect.position.y - HOVER_GAP - size.y
	global_position = Vector2(maxf(rect.get_center().x - size.x * 0.5, 0.0), y)

static func seconds(amount: float) -> String:
	return String.num(amount).trim_suffix(".0") + "s"

func set_charged(charged: bool) -> void:
	_effect_label.add_theme_color_override("font_color", UIStyle.GOLD if charged else UIStyle.MUTED)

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
