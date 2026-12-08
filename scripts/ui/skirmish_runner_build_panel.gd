class_name SkirmishRunnerBuildPanel
extends PanelContainer

signal build_changed

const ABILITIES_PATH := "res://abilities/"

@export var entity_type: EntityConfig.EntityType

@onready var _title_label: Label = %TitleLabel
@onready var _strength: SpinBox = %Strength
@onready var _skill: SpinBox = %Skill
@onready var _defense: SpinBox = %Defense
@onready var _strength_info: Label = %StrengthInfo
@onready var _skill_info: Label = %SkillInfo
@onready var _defense_info: Label = %DefenseInfo
@onready var _points_label: Label = %PointsLabel
@onready var _moves: GridContainer = %Moves
@onready var _tag_in: OptionButton = %TagIn

var _move_toggles: Dictionary[Ability, CheckBox] = {}
var _tag_in_abilities: Array[Ability] = []

func _ready() -> void:
	_title_label.text = _build_name()
	for stat in _stats():
		stat.value_changed.connect(_on_build_changed.unbind(1))
	_build_move_toggles()
	_tag_in_abilities.assign(_move_toggles.keys())
	_build_tag_picker(_tag_in, _tag_in_abilities)
	_refresh_points_label()
	_refresh_stat_info()

func points() -> int:
	var total := 0
	for stat in _stats():
		total += roundi(stat.value / stat.step)
	return total

func has_moves() -> bool:
	return not _selected_abilities().is_empty()

func build_config() -> EntityConfig:
	var config: EntityConfig = EntityGenerator.generate_random_entity_configs(1, entity_type)[0]
	config.entity_name = _build_name()
	config.strength = int(_strength.value)
	config.skill = int(_skill.value)
	config.defense = int(_defense.value)
	config.curr_health = config.get_max_health()
	config.abilities = _selected_abilities()
	config.tag_in_ability = _tag_in_abilities[_tag_in.selected - 1] if _tag_in.selected > 0 else null
	return config

func _build_move_toggles() -> void:
	for file_name in ResourceLoader.list_directory(ABILITIES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var ability := load(ABILITIES_PATH + file_name) as Ability
		if ability == null:
			continue
		var toggle := CheckBox.new()
		toggle.text = "%s (%s)" % [ability.ability_name,
				", ".join(ability.roles.map(func(r): return Ability.Role.keys()[r][0]))]
		toggle.tooltip_text = ability.get_description()
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.toggled.connect(_on_build_changed.unbind(1))
		_moves.add_child(toggle)
		_move_toggles[ability] = toggle

func _build_tag_picker(picker: OptionButton, abilities: Array[Ability]) -> void:
	picker.add_item("None")
	for ability in abilities:
		picker.add_item(ability.ability_name)
		picker.set_item_tooltip(picker.item_count - 1, ability.get_description())
	picker.item_selected.connect(_on_build_changed.unbind(1))

func _stats() -> Array[SpinBox]:
	return [_strength, _skill, _defense]

func _selected_abilities() -> Array[Ability]:
	var abilities: Array[Ability] = []
	for ability in _move_toggles:
		if _move_toggles[ability].button_pressed:
			abilities.append(ability)
	return abilities

func _build_name() -> String:
	return EntityConfig.EntityType.keys()[entity_type].capitalize()

func _refresh_points_label() -> void:
	_points_label.text = "Points: %d" % points()

func _refresh_stat_info() -> void:
	_strength_info.text = "Damage ×%.2f" % CombatStats.strength_multiplier(_strength.value)
	_skill_info.text = "Meter ×%.2f" % CombatStats.skill_meter_multiplier(_skill.value)

	_defense_info.text = "Block %d" % [SkirmishEntity.BLOCK_METER_BASE + SkirmishEntity.BLOCK_METER_PER_DEFENSE * _defense.value]

func _on_build_changed() -> void:
	_refresh_points_label()
	_refresh_stat_info()
	build_changed.emit()
