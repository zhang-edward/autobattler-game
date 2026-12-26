class_name SkirmishEntityUI
extends Node2D

const DEFENDED_DAMAGE_NUMBER_COLOR := Color(0.6, 0.6, 0.6)
const DAMAGE_NUMBER_OFFSET := Vector2(0.0, -160.0) * SkirmishEntity.BODY_SCALE

@export var entity: SkirmishEntity

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_bar_y := _health_bar.position.y
@onready var _debug_name_label: Label = %DebugNameLabel
@onready var _debug_position_label: Label = %DebugPositionLabel

func _ready() -> void:
	%DebugStateLabel.state_machine = entity.state_machine
	entity.hit_defended.connect(_spawn_number.bind(true))
	entity.damage_taken.connect(_spawn_number)

func _process(_delta: float) -> void:
	if entity.entity_config == null:
		return
	_health_bar.visible = not entity.is_dead and not entity.has_top_bar
	_health_bar.max_value = entity.entity_config.max_health
	_health_bar.value = entity.entity_config.curr_health
	_health_bar.position.y = _health_bar_y + entity.z
	_debug_name_label.text = entity.entity_config.entity_name
	_debug_position_label.text = "x %d  y %d  z %d" % [roundi(entity.global_position.x), roundi(entity.global_position.y), roundi(entity.z)]

func _spawn_number(damage: int, is_defended: bool) -> void:
	var pos := entity.global_position + Vector2(0.0, entity.z) + DAMAGE_NUMBER_OFFSET
	EffectManager.spawn_damage_number(pos, damage, DEFENDED_DAMAGE_NUMBER_COLOR if is_defended else Color.WHITE)
