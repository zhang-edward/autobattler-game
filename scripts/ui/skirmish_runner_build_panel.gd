class_name SkirmishRunnerBuildPanel
extends PanelContainer

## Edits one fighter's loadout in the skirmish runner.

signal build_changed

const ABILITIES_PATH := "res://abilities/"
const TAG_OUT_PATH := "res://abilities/tag_out/"
const PASSIVES_PATH := "res://passives/"

@onready var _title_label: Label = %TitleLabel
@onready var _name_edit: LineEdit = %NameEdit
@onready var _save_loadout: Button = %SaveLoadout
@onready var _loadout_picker: OptionButton = %LoadoutPicker
@onready var _load_loadout: Button = %LoadLoadout
@onready var _learn_set: OptionButton = %LearnSet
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
@onready var _passive: OptionButton = %Passive

var loadout: FighterLoadout
var _move_toggles: Dictionary[Ability, CheckBox] = {}
var _tag_in_abilities: Array[Ability] = []
var _tag_out_abilities: Array[Ability] = []
var _passives: Array[Passive] = []
# Set while the controls are being filled from a loadout, so they don't write back half-filled
var _filling := false

func _ready() -> void:
	for stat in _stats():
		stat.value_changed.connect(_on_build_changed.unbind(1))
	_build_move_toggles()
	_tag_in_abilities.assign(_move_toggles.keys())
	_build_tag_picker(_tag_in, _tag_in_abilities)
	for file_name in ResourceLoader.list_directory(TAG_OUT_PATH):
		if file_name.ends_with(".tres"):
			_tag_out_abilities.append(load(TAG_OUT_PATH + file_name) as Ability)
	_build_tag_picker(_tag_out, _tag_out_abilities)
	_build_passive_picker()
	_learn_set.add_item("Any move")
	for archetype_name in EntityConfig.EntityPowerType.keys():
		_learn_set.add_item(archetype_name.capitalize())
	_learn_set.item_selected.connect(_on_learn_set_selected)
	_name_edit.text_changed.connect(_on_build_changed.unbind(1))
	_save_loadout.pressed.connect(_on_save_loadout)
	_load_loadout.pressed.connect(_on_load_loadout)
	refresh_loadout_picker()

func set_title(text: String) -> void:
	_title_label.text = text

func edit(loadout_: FighterLoadout) -> void:
	loadout = loadout_
	_filling = true
	_name_edit.text = loadout.loadout_name
	_learn_set.selected = loadout.archetype + 1
	_launch.value = loadout.launch
	_hitstun.value = loadout.hitstun
	_dash.value = loadout.dash
	_defense.value = loadout.defense
	_recovery.value = loadout.recovery
	var picked := loadout.abilities.map(func(a: Ability): return a.resource_path)
	for ability in _move_toggles:
		_move_toggles[ability].button_pressed = picked.has(ability.resource_path)
	_tag_in.selected = _picker_index(_tag_in_abilities, loadout.tag_in_ability)
	_tag_out.selected = _picker_index(_tag_out_abilities, loadout.tag_out_ability)
	_passive.selected = 0
	for i in _passives.size():
		if loadout.passive != null and _passives[i].resource_path == loadout.passive.resource_path:
			_passive.selected = i + 1
	_filling = false
	_refresh_learnable()
	_refresh_points_label()
	_refresh_stat_info()

func refresh_loadout_picker() -> void:
	_loadout_picker.clear()
	for loadout_name in FighterLoadout.saved_names():
		_loadout_picker.add_item(loadout_name)
	_load_loadout.disabled = _loadout_picker.item_count == 0

func _on_save_loadout() -> void:
	var loadout_name := _name_edit.text.strip_edges()
	if loadout == null or loadout_name.is_empty():
		return
	loadout.save_as(loadout_name)
	refresh_loadout_picker()

func _on_load_loadout() -> void:
	if loadout == null or _loadout_picker.selected < 0:
		return
	var loaded := FighterLoadout.load_named(_loadout_picker.get_item_text(_loadout_picker.selected))
	if loaded == null:
		return
	loadout.copy_from(loaded)
	edit(loadout)
	build_changed.emit()

func _on_learn_set_selected(index: int) -> void:
	if _filling or loadout == null:
		return
	loadout.archetype = index - 1
	_refresh_learnable()
	_on_build_changed()

## Hides and unpicks the moves outside the fighter's learn set
func _refresh_learnable() -> void:
	for ability in _move_toggles:
		var toggle := _move_toggles[ability]
		toggle.visible = loadout == null or loadout.can_learn(ability)
		if not toggle.visible:
			toggle.set_pressed_no_signal(false)

func _picker_index(abilities: Array[Ability], ability: Ability) -> int:
	if ability == null:
		return 0
	for i in abilities.size():
		if abilities[i].resource_path == ability.resource_path:
			return i + 1
	return 0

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
		var learn_sets := ", ".join(ability.archetypes.map(func(a): return EntityConfig.EntityPowerType.keys()[a].capitalize()))
		toggle.tooltip_text = "%s\n\nLearn sets: %s" % [ability.get_description(), learn_sets if not learn_sets.is_empty() else "every hero (basic)"]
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

func _build_passive_picker() -> void:
	_passive.add_item("None")
	for file_name in ResourceLoader.list_directory(PASSIVES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var passive := load(PASSIVES_PATH + file_name) as Passive
		_passives.append(passive)
		_passive.add_item(passive.passive_name)
		_passive.set_item_tooltip(_passive.item_count - 1, passive.get_description())
	_passive.item_selected.connect(_on_build_changed.unbind(1))

func _stats() -> Array[SpinBox]:
	return [_launch, _hitstun, _dash, _defense, _recovery]

func _selected_abilities() -> Array[Ability]:
	var abilities: Array[Ability] = []
	for ability in _move_toggles:
		if _move_toggles[ability].button_pressed:
			abilities.append(ability)
	return abilities

func _refresh_points_label() -> void:
	_points_label.text = "Points: %d" % (loadout.points() if loadout != null else 0)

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
	if _filling or loadout == null:
		return
	loadout.loadout_name = _name_edit.text.strip_edges()
	loadout.launch = int(_launch.value)
	loadout.hitstun = int(_hitstun.value)
	loadout.dash = int(_dash.value)
	loadout.defense = int(_defense.value)
	loadout.recovery = int(_recovery.value)
	loadout.abilities = _selected_abilities()
	loadout.tag_in_ability = _tag_in_abilities[_tag_in.selected - 1] if _tag_in.selected > 0 else null
	loadout.tag_out_ability = _tag_out_abilities[_tag_out.selected - 1] if _tag_out.selected > 0 else null
	loadout.passive = _passives[_passive.selected - 1] if _passive.selected > 0 else null
	_refresh_points_label()
	_refresh_stat_info()
	build_changed.emit()
