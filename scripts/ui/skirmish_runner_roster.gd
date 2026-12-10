class_name SkirmishRunnerRoster
extends VBoxContainer

## One side's team in the skirmish runner: the lead first, then the bench.
## The build panel edits whichever fighter's slot is picked.

signal changed

const MAX_FIGHTERS := 3

@export var entity_type: EntityConfig.EntityType

@onready var _title_label: Label = %TitleLabel
@onready var _team_points_label: Label = %TeamPointsLabel
@onready var _slots: HBoxContainer = %Slots
@onready var _add: Button = %Add
@onready var _duplicate: Button = %Duplicate
@onready var _remove: Button = %Remove
@onready var _randomize: Button = %Randomize
@onready var _team_name_edit: LineEdit = %TeamNameEdit
@onready var _save_team: Button = %SaveTeam
@onready var _team_picker: OptionButton = %TeamPicker
@onready var _load_team: Button = %LoadTeam
@onready var _build: SkirmishRunnerBuildPanel = %Build

var fighters: Array[FighterLoadout] = []
var _selected := 0

func _ready() -> void:
	_title_label.text = "%s team" % _side_name()
	_add.pressed.connect(_on_add)
	_duplicate.pressed.connect(_on_duplicate)
	_remove.pressed.connect(_on_remove)
	_randomize.pressed.connect(_on_randomize)
	_save_team.pressed.connect(_on_save_team)
	_load_team.pressed.connect(_on_load_team)
	_build.build_changed.connect(_on_fighter_changed)
	_refresh_team_picker()
	if fighters.is_empty():
		fighters.append(FighterLoadout.new())
	_select(0)

func team() -> TeamLoadout:
	var t := TeamLoadout.new()
	t.team_name = _team_name_edit.text.strip_edges()
	t.fighters = fighters
	return t.copy()

func set_team(t: TeamLoadout) -> void:
	if t == null or t.fighters.is_empty():
		return
	fighters.clear()
	for fighter in t.fighters.slice(0, MAX_FIGHTERS):
		fighters.append(fighter.copy())
	_team_name_edit.text = t.team_name
	_select(0)
	changed.emit()

func points() -> int:
	var total := 0
	for fighter in fighters:
		total += fighter.points()
	return total

func every_fighter_has_moves() -> bool:
	return fighters.all(func(f: FighterLoadout): return not f.abilities.is_empty())

## The lead first, then the bench
func entity_configs() -> Array[EntityConfig]:
	var configs: Array[EntityConfig] = []
	for i in fighters.size():
		configs.append(fighters[i].to_entity_config(entity_type, "%s %d" % [_side_name(), i + 1]))
	return configs

func _select(index: int) -> void:
	_selected = clampi(index, 0, fighters.size() - 1)
	_build.edit(fighters[_selected])
	_refresh()

func _refresh() -> void:
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for i in fighters.size():
		var slot := Button.new()
		slot.toggle_mode = true
		slot.button_pressed = i == _selected
		slot.text = _slot_name(i)
		slot.pressed.connect(_select.bind(i))
		_slots.add_child(slot)
	_build.set_title(_slot_name(_selected))
	_team_points_label.text = "Team points: %d" % points()
	_add.disabled = fighters.size() >= MAX_FIGHTERS
	_duplicate.disabled = fighters.size() >= MAX_FIGHTERS
	_remove.disabled = fighters.size() <= 1

func _slot_name(i: int) -> String:
	var fighter_name := fighters[i].loadout_name if not fighters[i].loadout_name.is_empty() else "%s %d" % [_side_name(), i + 1]
	return "%s (%s, %s)" % [fighter_name, "lead" if i == 0 else "bench", fighters[i].learn_set_name()]

func _side_name() -> String:
	return EntityConfig.EntityType.keys()[entity_type].capitalize()

func _refresh_team_picker() -> void:
	_team_picker.clear()
	for team_name in TeamLoadout.saved_names():
		_team_picker.add_item(team_name)
	_load_team.disabled = _team_picker.item_count == 0

func _on_fighter_changed() -> void:
	# Only the labels: refilling the build panel would move the caret while typing a name
	for i in _slots.get_child_count():
		(_slots.get_child(i) as Button).text = _slot_name(i)
	_build.set_title(_slot_name(_selected))
	_team_points_label.text = "Team points: %d" % points()
	changed.emit()

func _on_add() -> void:
	fighters.append(FighterLoadout.new())
	_select(fighters.size() - 1)
	changed.emit()

func _on_duplicate() -> void:
	fighters.insert(_selected + 1, fighters[_selected].copy())
	_select(_selected + 1)
	changed.emit()

func _on_remove() -> void:
	fighters.remove_at(_selected)
	_select(_selected)
	changed.emit()

func _on_randomize() -> void:
	fighters[_selected] = FighterLoadout.random(fighters[_selected].archetype)
	_select(_selected)
	changed.emit()

func _on_save_team() -> void:
	var team_name := _team_name_edit.text.strip_edges()
	if team_name.is_empty():
		return
	team().save_as(team_name)
	_refresh_team_picker()
	_build.refresh_loadout_picker()

func _on_load_team() -> void:
	if _team_picker.selected < 0:
		return
	set_team(TeamLoadout.load_named(_team_picker.get_item_text(_team_picker.selected)))
