class_name SequenceBuilder
extends Control

@export var pool: Array[Ability] = []
@export var card_scene: PackedScene

@onready var _strip: SequenceStrip = %SequenceStrip
@onready var _pool_section: Control = %PoolSection
@onready var _pool_cards: Container = %PoolCards
@onready var _clear_button: Button = %ClearButton
@onready var _fight_button: Button = %FightButton

func _ready() -> void:
	for ability in pool:
		var card := card_scene.instantiate() as MoveCard
		_pool_cards.add_child(card)
		card.configure(ability)
		card.pressed.connect(_strip.add.bind(ability))
	_pool_section.set_drag_forwarding(Callable(), _can_drop_in_pool, _drop_in_pool)
	_strip.changed.connect(_update_buttons)
	_strip.configure(Fight.built_sequence)
	_clear_button.pressed.connect(_strip.clear)
	_fight_button.pressed.connect(get_tree().change_scene_to_file.bind("res://scenes/fight.tscn"))

# Dragging a card from the sequence to the pool removes it
func _can_drop_in_pool(_at_position: Vector2, data: Variant) -> bool:
	return data is MoveCard and data.get_parent() == _strip

func _drop_in_pool(_at_position: Vector2, data: Variant) -> void:
	_strip.remove((data as MoveCard).get_index())

func _update_buttons() -> void:
	var is_empty := Fight.built_sequence.is_empty()
	_clear_button.disabled = is_empty
	_fight_button.disabled = is_empty
