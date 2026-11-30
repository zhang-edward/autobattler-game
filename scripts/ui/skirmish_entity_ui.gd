class_name SkirmishEntityUI
extends Node2D

const STATUS_ICON := preload("res://prefabs/ui/skirmish/status_icon.tscn")
const DEFENDED_DAMAGE_NUMBER_COLOR := Color(0.6, 0.6, 0.6)
const DAMAGE_NUMBER_OFFSET := Vector2(0.0, -160.0)
const CHIP_NUMBER_OFFSET := Vector2(0.0, -30.0)

@export var entity: SkirmishEntity

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _block_bar: ProgressBar = %BlockBar
@onready var _lost_block: ColorRect = %LostBlock
@onready var _status_icons: HBoxContainer = %StatusIcons
@onready var _debug_name_label: Label = %DebugNameLabel
@onready var _debug_position_label: Label = %DebugPositionLabel

var _status_icon_for: Dictionary[Status, StatusIcon] = {}

func _ready() -> void:
	%DebugStateLabel.state_machine = entity.state_machine
	%DebugBrainStateLabel.state_machine = entity.brain.state_machine
	entity.hit_defended.connect(_on_hit_defended)
	entity.damage_taken.connect(_on_damage_taken)

func _process(_delta: float) -> void:
	if entity.entity_config == null:
		return
	_health_bar.visible = not entity.is_dead
	_health_bar.max_value = entity.entity_config.get_max_health()
	_health_bar.value = entity.entity_config.curr_health
	_block_bar.max_value = entity.base_max_block_meter
	_block_bar.value = entity.block_meter
	_lost_block.anchor_left = entity.max_block_meter / entity.base_max_block_meter
	_debug_name_label.text = entity.entity_config.entity_name
	_debug_position_label.text = "x %d  y %d  z %d" % [roundi(entity.global_position.x), roundi(entity.global_position.y), roundi(entity.z)]
	_status_icons.visible = not entity.is_dead
	for status in entity.statuses:
		if not _status_icon_for.has(status):
			var status_icon := STATUS_ICON.instantiate() as StatusIcon
			_status_icons.add_child(status_icon)
			status_icon.configure(status)
			_status_icon_for[status] = status_icon
		_status_icon_for[status].refresh(status.stacks)
	for status in _status_icon_for.keys():
		if not entity.statuses.has(status):
			_status_icon_for[status].queue_free()
			_status_icon_for.erase(status)

func _on_hit_defended(damage: int, chip: int) -> void:
	var pos := entity.global_position + Vector2(0.0, entity.z) + DAMAGE_NUMBER_OFFSET
	EffectManager.spawn_damage_number(pos, damage, DEFENDED_DAMAGE_NUMBER_COLOR)
	if chip > 0:
		EffectManager.spawn_damage_number(pos + CHIP_NUMBER_OFFSET, chip)

func _on_damage_taken(damage: int, status: Status) -> void:
	var pos := entity.global_position + Vector2(0.0, entity.z) + DAMAGE_NUMBER_OFFSET
	EffectManager.spawn_damage_number(pos, damage, status.color if status != null else Color.WHITE)
