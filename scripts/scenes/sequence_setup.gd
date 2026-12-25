class_name SequenceSetup
extends Control

const FIGHT_SCENE := "res://scenes/fight.tscn"
const MAP_SCENE := "res://scenes/run_map.tscn"
const MAX_MOVES := 6
const WAVE_ICON_SIZE := 34.0

@export var card_scene: PackedScene
@export var enemy_preview_scene: PackedScene

var sequence: Array[Ability] = []

@onready var _wheel: SequenceWheel = %Wheel
@onready var _count_label: Label = %CountLabel
@onready var _wheel_card: AbilityCard = %WheelCard
@onready var _remove_button: Button = %RemoveButton
@onready var _clear_button: Button = %ClearButton
@onready var _inventory_section: Control = %InventoryCard
@onready var _inventory_list: Container = %InventoryList
@onready var _library_count_label: Label = %LibraryCountLabel
@onready var _waves: Container = %Waves
@onready var _enemies: Container = %Enemies
@onready var _map_button: Button = %MapButton
@onready var _fight_button: Button = %FightButton

func _ready() -> void:
	var run := Run.current()
	if run.node == null:
		# The setup scene was run on its own
		run.node = run.next_nodes()[0]
	var has_waves := run.node.waves.size() > 1
	_waves.visible = has_waves
	if has_waves:
		for i in run.node.waves.size():
			_waves.add_child(_wave_row(i + 1, run.node.waves[i]))
	var counts := MapNode.count(run.node.all_enemies())
	for type in counts:
		var preview := enemy_preview_scene.instantiate() as EnemyPreview
		_enemies.add_child(preview)
		# The waves already show how many
		preview.configure(type, 1 if has_waves else counts[type])
	_library_count_label.text = "%d / %d" % [run.library.size(), Run.LIBRARY_LIMIT]
	for ability in run.library:
		var card := card_scene.instantiate() as AbilityCard
		_inventory_list.add_child(card)
		card.configure(ability)
		card.pressed.connect(func() -> void: _wheel.add(ability))
	_inventory_section.set_drag_forwarding(Callable(), _can_drop_in_inventory, _drop_in_inventory)
	_wheel.changed.connect(_set_sequence)
	_wheel.selection_changed.connect(_update_wheel_card)
	_remove_button.pressed.connect(func() -> void: _wheel.remove(_wheel.selected))
	_clear_button.pressed.connect(func() -> void: _set_sequence([]))
	_fight_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(FIGHT_SCENE))
	_map_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAP_SCENE))
	UIStyle.ignore_mouse(_wheel_card)
	_set_sequence(run.sequence)

func _wave_row(number: int, enemies: Array) -> Control:
	var row := UIStyle.hbox(10)
	row.add_child(UIStyle.label("Wave %d" % number, 16, UIStyle.MUTED, 700))
	var counts := MapNode.count(enemies)
	for type in counts:
		row.add_child(EnemyIcon.create(type, WAVE_ICON_SIZE))
		row.add_child(UIStyle.label("×%d" % counts[type], 16, UIStyle.TEXT, 700))
	return row

# Dragging a move off the wheel removes it
func _can_drop_in_inventory(_at_position: Vector2, data: Variant) -> bool:
	return data is SequenceSlot

func _drop_in_inventory(_at_position: Vector2, data: Variant) -> void:
	_wheel.remove(data as SequenceSlot)

func _set_sequence(new_sequence: Array[Ability]) -> void:
	sequence = new_sequence.duplicate()
	Run.current().sequence = sequence
	_wheel.set_abilities(sequence)
	for card: AbilityCard in _inventory_list.get_children():
		card.visible = not sequence.has(card.ability)
		card.set_available(sequence.size() < MAX_MOVES)
	_count_label.text = "%d / %d" % [sequence.size(), MAX_MOVES]
	_fight_button.disabled = sequence.is_empty()
	_clear_button.visible = not sequence.is_empty()
	_update_wheel_card()

# The middle of the wheel shows the selected move
func _update_wheel_card() -> void:
	_remove_button.visible = _wheel.selected != null
	_wheel_card.visible = _wheel.selected != null
	if _wheel.selected == null:
		return
	var ability := _wheel.selected.ability
	var index := sequence.find(ability)
	_wheel_card.configure(ability)
	_wheel_card.set_charged(ability.combo_bonus != null and ability.combo_bonus.is_charged_at(sequence, index))
