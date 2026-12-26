class_name FatigueBar
extends ProgressBar

## Fills up as a fighter tires. When their guard breaks it changes colour, and
## empties until they're back up.

@export var fill_style: StyleBox
@export var broken_style: StyleBox
## Optional
@export var label: Label

var _entity: SkirmishEntity

func configure(entity: SkirmishEntity) -> void:
	_entity = entity

func _process(_delta: float) -> void:
	if _entity == null:
		return
	value = _entity.fatigue_share()
	var is_broken := _entity.is_poise_broken()
	add_theme_stylebox_override("fill", broken_style if is_broken else fill_style)
	if label != null:
		label.visible = not is_broken
		label.text = "%d / %d" % [_entity.fatigue, _entity.max_fatigue]
