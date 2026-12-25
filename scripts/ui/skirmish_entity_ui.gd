class_name SkirmishEntityUI
extends Node2D

const DEFENDED_DAMAGE_NUMBER_COLOR := Color(0.6, 0.6, 0.6)
const DAMAGE_NUMBER_OFFSET := Vector2(0.0, -160.0) * SkirmishEntity.BODY_SCALE
const CHIP_NUMBER_OFFSET := Vector2(0.0, -30.0)
# Shields sit in a row above the health bar
const SHIELD_OFFSET_Y := -34.0
const SHIELD_SPACING := 34.0
const SHIELD_SCALE := 0.8

@export var entity: SkirmishEntity

var _shield_icons: Array[BoostIcon] = []

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_bar_y := _health_bar.position.y
@onready var _block_bar: ProgressBar = %BlockBar
@onready var _lost_block: ColorRect = %LostBlock
@onready var _debug_name_label: Label = %DebugNameLabel
@onready var _debug_position_label: Label = %DebugPositionLabel

func _ready() -> void:
	%DebugStateLabel.state_machine = entity.state_machine
	if entity.brain is AIBrain:
		%DebugBrainStateLabel.state_machine = (entity.brain as AIBrain).state_machine
	entity.hit_defended.connect(_on_hit_defended)
	entity.damage_taken.connect(_on_damage_taken)

func _process(_delta: float) -> void:
	if entity.entity_config == null:
		return
	# In a skirmish, teams share one health bar (in the fight HUD).
	_health_bar.visible = entity.skirmish == null and not entity.is_dead and not entity.has_boss_bar
	_health_bar.max_value = entity.entity_config.get_max_health()
	_health_bar.value = entity.entity_config.curr_health
	_health_bar.position.y = _health_bar_y + entity.z
	_update_shields()
	_block_bar.visible = false
	_lost_block.visible = false
	_debug_name_label.text = entity.entity_config.entity_name
	_debug_position_label.text = "x %d  y %d  z %d" % [roundi(entity.global_position.x), roundi(entity.global_position.y), roundi(entity.z)]

func _update_shields() -> void:
	if _shield_icons.size() == entity.shields:
		return
	while _shield_icons.size() > entity.shields:
		_shield_icons.pop_back().queue_free()
	while _shield_icons.size() < entity.shields:
		var icon := BoostIcon.new()
		icon.boost_name = "guard_boost"
		icon.scale = Vector2.ONE * SHIELD_SCALE
		_health_bar.add_child(icon)
		_shield_icons.append(icon)
	for i in _shield_icons.size():
		_shield_icons[i].position = Vector2(_health_bar.size.x * 0.5 + (i - (_shield_icons.size() - 1) * 0.5) * SHIELD_SPACING, SHIELD_OFFSET_Y)

func _on_hit_defended(damage: int, chip: int) -> void:
	var pos := entity.global_position + Vector2(0.0, entity.z) + DAMAGE_NUMBER_OFFSET
	EffectManager.spawn_damage_number(pos, damage, DEFENDED_DAMAGE_NUMBER_COLOR)
	if chip > 0:
		EffectManager.spawn_damage_number(pos + CHIP_NUMBER_OFFSET, chip)

func _on_damage_taken(damage: int) -> void:
	var pos := entity.global_position + Vector2(0.0, entity.z) + DAMAGE_NUMBER_OFFSET
	EffectManager.spawn_damage_number(pos, damage, DEFENDED_DAMAGE_NUMBER_COLOR if entity.is_resisting else Color.WHITE)
