class_name SkirmishRunnerBuildPanel
extends PanelContainer

signal build_changed

const ABILITIES_PATH := "res://abilities/"

@export var entity_type: EntityConfig.EntityType

@onready var _title_label: Label = %TitleLabel
@onready var _strength: SpinBox = %Strength
@onready var _agility: SpinBox = %Agility
@onready var _defense: SpinBox = %Defense
@onready var _recovery: SpinBox = %Recovery
@onready var _strength_info: Label = %StrengthInfo
@onready var _agility_info: Label = %AgilityInfo
@onready var _defense_info: Label = %DefenseInfo
@onready var _recovery_info: Label = %RecoveryInfo
@onready var _points_label: Label = %PointsLabel
@onready var _moves: GridContainer = %Moves

var _move_toggles: Dictionary[Ability, CheckBox] = {}

func _ready() -> void:
	_title_label.text = _build_name()
	for stat in _stats():
		stat.value_changed.connect(_on_build_changed.unbind(1))
	_build_move_toggles()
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
	config.agility = int(_agility.value)
	config.defense = int(_defense.value)
	config.recovery = int(_recovery.value)
	config.curr_health = config.get_max_health()
	config.abilities = _selected_abilities()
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
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.toggled.connect(_on_build_changed.unbind(1))
		_moves.add_child(toggle)
		_move_toggles[ability] = toggle

func _stats() -> Array[SpinBox]:
	return [_strength, _agility, _defense, _recovery]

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
	var strength := _strength.value
	_strength_info.text = "Launch dealt ×%.2f   ·   Hitstun dealt ×%.2f" % [
		(SkirmishEntity.STRENGTH_LAUNCH_SCALE + strength) / SkirmishEntity.STRENGTH_LAUNCH_SCALE,
		HurtState.hitstun_for(1.0, int(strength)),
	]

	var agility := _agility.value
	var agility_time := (AbilityState.AGILITY_SCALE + AbilityState.AGILITY_BASELINE) / (AbilityState.AGILITY_SCALE + agility)
	_agility_info.text = "Move time ×%.2f   ·   Dash speed ×%.2f   ·   Follow-up reach %d px" % [
		agility_time,
		1.0 + agility / DashState.AGILITY_DASH_SCALE,
		(MagnetState.BASE_SPEED + MagnetState.SPEED_PER_AGILITY * agility) * MagnetState.SECONDS,
	]

	_defense_info.text = "Block %d" % [SkirmishEntity.BLOCK_METER_BASE + SkirmishEntity.BLOCK_METER_PER_DEFENSE * _defense.value]

	var recovery_scale := SkirmishEntity.RECOVERY_SCALE / (SkirmishEntity.RECOVERY_SCALE + _recovery.value)
	_recovery_info.text = "Downed %.1fs, slowed %.1fs when block is empty" % [
		SkirmishEntity.EXHAUSTED_DOWNED_SECONDS * recovery_scale,
		(SkirmishEntity.EXHAUSTED_SECONDS - SkirmishEntity.EXHAUSTED_DOWNED_SECONDS) * recovery_scale,
	]

func _on_build_changed() -> void:
	_refresh_points_label()
	_refresh_stat_info()
	build_changed.emit()
