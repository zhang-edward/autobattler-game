class_name SequenceSetup
extends Control

const FIGHT_SCENE := "res://scenes/fight.tscn"
const MAP_SCENE := "res://scenes/run_map.tscn"
const WAVE_ICON_SIZE := 34.0
const HOVER_CARD_GAP := 10.0

@export var card_scene: PackedScene
@export var chain_scene: PackedScene
@export var enemy_preview_scene: PackedScene

@onready var _chains: Container = %Chains
@onready var _inventory_section: Control = %InventoryCard
@onready var _inventory_list: Container = %InventoryList
@onready var _clear_button: Button = %ClearButton
@onready var _hover_card: AbilityCard = %HoverCard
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
	for chain in run.chains:
		var row := chain_scene.instantiate() as ChainRow
		_chains.add_child(row)
		row.configure(chain)
		row.dropped.connect(_move_to_chain)
		row.hovered.connect(_update_hover_card)
	_inventory_section.set_drag_forwarding(Callable(), _can_drop_in_inventory, _drop_in_inventory)
	_clear_button.visible = run.debug_scene != ""
	_clear_button.pressed.connect(_clear)
	_fight_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(FIGHT_SCENE))
	_map_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAP_SCENE))
	UIStyle.ignore_mouse(_hover_card)
	_update()

func _wave_row(number: int, enemies: Array) -> Control:
	var row := UIStyle.hbox(10)
	row.add_child(UIStyle.label("Wave %d" % number, 16, UIStyle.MUTED, 700))
	var counts := MapNode.count(enemies)
	for type in counts:
		row.add_child(EnemyIcon.create(type, WAVE_ICON_SIZE))
		row.add_child(UIStyle.label("×%d" % counts[type], 16, UIStyle.TEXT, 700))
	return row

func _can_drop_in_inventory(_at_position: Vector2, data: Variant) -> bool:
	return data is SequenceSlot

func _drop_in_inventory(_at_position: Vector2, data: Variant) -> void:
	_take_out(data.ability)
	Run.current().inventory.append(data.ability)
	_update()

func _move_to_chain(ability: Ability, chain: Chain, index: int) -> void:
	var from := chain.abilities.find(ability)
	_take_out(ability)
	chain.abilities.insert(index - 1 if from != -1 and from < index else index, ability)
	_update()

func _take_out(ability: Ability) -> void:
	Run.current().inventory.erase(ability)
	for chain in Run.current().chains:
		chain.abilities.erase(ability)

func _clear() -> void:
	Run.current().inventory.append_array(Run.current().chain_moves())
	for chain in Run.current().chains:
		chain.abilities.clear()
	_update()

func _update() -> void:
	for row: ChainRow in _chains.get_children():
		row.update()
	for card in _inventory_list.get_children():
		_inventory_list.remove_child(card)
		card.queue_free()
	for ability in Run.current().inventory:
		var card := card_scene.instantiate() as AbilityCard
		_inventory_list.add_child(card)
		card.configure(ability)
	_fight_button.disabled = Run.current().chain_moves().all(func(a: Ability) -> bool: return a.attack_type == Ability.AttackType.NONE)

func _update_hover_card(slot: SequenceSlot) -> void:
	_hover_card.visible = slot != null and not get_viewport().gui_is_dragging()
	if slot == null:
		return
	_hover_card.configure(slot.ability)
	_hover_card.set_charged(slot.is_charged)
	_hover_card.reset_size()
	var rect := slot.get_global_rect()
	_hover_card.global_position = Vector2(
		maxf(rect.get_center().x - _hover_card.size.x * 0.5, 0.0), rect.end.y + HOVER_CARD_GAP)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_hover_card.hide()
