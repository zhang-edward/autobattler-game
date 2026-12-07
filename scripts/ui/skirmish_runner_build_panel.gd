class_name SkirmishRunnerBuildPanel
extends PanelContainer

signal build_changed

const ABILITIES_PATH := "res://abilities/"
const TAG_OUT_PATH := "res://abilities/tag_out/"

@export var entity_type: EntityConfig.EntityType

@onready var _title_label: Label = %TitleLabel
@onready var _launch: SpinBox = %Launch
@onready var _hitstun: SpinBox = %Hitstun
@onready var _dash: SpinBox = %Dash
@onready var _defense: SpinBox = %Defense
@onready var _recovery: SpinBox = %Recovery
@onready var _launch_info: Label = %LaunchInfo
@onready var _hitstun_info: Label = %HitstunInfo
@onready var _dash_info: Label = %DashInfo
@onready var _defense_info: Label = %DefenseInfo
@onready var _recovery_info: Label = %RecoveryInfo
@onready var _points_label: Label = %PointsLabel
@onready var _moves: GridContainer = %Moves
@onready var _tag_in: OptionButton = %TagIn
@onready var _tag_out: OptionButton = %TagOut

var _move_toggles: Dictionary[Ability, CheckBox] = {}
var _tag_in_abilities: Array[Ability] = []
var _tag_out_abilities: Array[Ability] = []

func _ready() -> void:
	_title_label.text = _build_name()
	for stat in _stats():
		stat.value_changed.connect(_on_build_changed.unbind(1))
	_build_move_toggles()
	_tag_in_abilities.assign(_move_toggles.keys())
	_build_tag_picker(_tag_in, _tag_in_abilities)
	for file_name in ResourceLoader.list_directory(TAG_OUT_PATH):
		if file_name.ends_with(".tres"):
			_tag_out_abilities.append(load(TAG_OUT_PATH + file_name) as Ability)
	_build_tag_picker(_tag_out, _tag_out_abilities)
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
	config.launch = int(_launch.value)
	config.hitstun = int(_hitstun.value)
	config.dash = int(_dash.value)
	config.defense = int(_defense.value)
	config.recovery = int(_recovery.value)
	config.curr_health = config.get_max_health()
	config.abilities = _selected_abilities()
	config.tag_in_ability = _tag_in_abilities[_tag_in.selected - 1] if _tag_in.selected > 0 else null
	config.tag_out_ability = _tag_out_abilities[_tag_out.selected - 1] if _tag_out.selected > 0 else null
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
				", ".join(ability.roles.map(func(r): return "N" if r == Ability.Role.COUNTER else Ability.Role.keys()[r][0]))]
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
	return [_launch, _hitstun, _dash, _defense, _recovery]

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
	_launch_info.text = "Launch dealt ×%.2f" % [(SkirmishEntity.LAUNCH_STAT_SCALE + _launch.value) / SkirmishEntity.LAUNCH_STAT_SCALE]
	_hitstun_info.text = "Hitstun dealt ×%.2f" % [HurtState.hitstun_for(1.0, int(_hitstun.value))]
	_dash_info.text = "Reach %d px" % [(MagnetState.BASE_SPEED + MagnetState.SPEED_PER_DASH * _dash.value) * MagnetState.SECONDS]

	var defense := int(_defense.value)
	_defense_info.text = "-%d chip, %d seg" % [roundi(SkirmishEntity.BLOCK_NEGATION_PER_DEFENSE * defense), SkirmishEntity.PRESSURE_BASE_SEGMENTS + floori(float(defense) / SkirmishEntity.PRESSURE_DEFENSE_PER_SEGMENT)]

	var recovery_scale := SkirmishEntity.RECOVERY_SCALE / (SkirmishEntity.RECOVERY_SCALE + _recovery.value)
	_recovery_info.text = "Downed %.1fs, slowed %.1fs on Pressure Break" % [
		SkirmishEntity.EXHAUSTED_DOWNED_SECONDS * recovery_scale,
		(SkirmishEntity.EXHAUSTED_SECONDS - SkirmishEntity.EXHAUSTED_DOWNED_SECONDS) * recovery_scale,
	]

func _on_build_changed() -> void:
	_refresh_points_label()
	_refresh_stat_info()
	build_changed.emit()
