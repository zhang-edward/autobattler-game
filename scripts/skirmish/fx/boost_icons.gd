class_name BoostIcons
extends Node2D

## The icons over a fighter's head: their boosts, being exhausted and being staggered.

const HEIGHT := -210.0 * SkirmishEntity.BODY_SCALE
const SPACING := 42.0
const LAYER := 40

var _entity: SkirmishEntity
var _icons: Dictionary[String, BoostIcon] = {}

static func create(entity: SkirmishEntity) -> BoostIcons:
	var icons := BoostIcons.new()
	icons._entity = entity
	icons.z_index = LAYER
	return icons

func _process(_delta: float) -> void:
	position.y = HEIGHT + _entity.z
	var fractions := _fractions()
	for icon_name in _icons.keys():
		if not fractions.has(icon_name):
			_icons[icon_name].queue_free()
			_icons.erase(icon_name)
	for icon_name in fractions:
		if not _icons.has(icon_name):
			_icons[icon_name] = BoostIcon.new()
			_icons[icon_name].boost_name = icon_name
			add_child(_icons[icon_name])
		_icons[icon_name].fraction = fractions[icon_name]
	var icons := _icons.values()
	for i in icons.size():
		icons[i].position.x = (i - (icons.size() - 1) * 0.5) * SPACING

# How much is left of each
func _fractions() -> Dictionary[String, float]:
	var fractions: Dictionary[String, float] = {}
	if _entity.entity_config == null:
		return fractions
	if _entity.stagger_left > 0.0 and _entity.state_machine.state == _entity.hurt_state:
		fractions["stagger"] = _entity.stagger_left / _entity.stagger_seconds
	if _entity.is_exhausted():
		fractions["exhausted"] = _entity.exhausted_time_left / _entity.exhausted_seconds
	for boost_name: String in _entity.entity_config.boost_names():
		fractions[boost_name] = _entity.entity_config.boost_fraction(boost_name)
	return fractions
