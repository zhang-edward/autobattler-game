class_name RandomEventScreen
extends Control

## The player picks an option, then its moves if it needs any. After that it shows what they got.

const MAP_SCENE := "res://scenes/map.tscn"
const OPTION_SIZE := Vector2(420, 88)

@export var card_scene: PackedScene

var _option: EventOption
var _chosen: Array[Ability] = []

@onready var _title: Label = %Title
@onready var _health_bar: RunHealthBar = %HealthBar
@onready var _options: Container = %Options
@onready var _scroll: Control = %Scroll
@onready var _cards: Container = %Cards
@onready var _continue_button: Button = %ContinueButton

func _ready() -> void:
	var event := Run.current().next_event()
	_title.text = event.title
	for option in event.options:
		_add_option(option)
	_scroll.hide()
	_continue_button.hide()
	_continue_button.pressed.connect(_leave)

func _add_option(option: EventOption) -> void:
	var button := Button.new()
	button.text = option.text
	if option.health_cost > 0:
		button.text += "\n-%d health" % option.health_cost
	button.theme_type_variation = &"SecondaryButton"
	button.custom_minimum_size = OPTION_SIZE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	button.disabled = not option.can_choose()
	button.pressed.connect(_pick_option.bind(option, button))
	_options.add_child(button)

func _pick_option(option: EventOption, button: Button) -> void:
	_option = option
	_chosen.clear()
	if not option.needs_choice():
		_apply(option.pick_moves())
		return
	for other: Button in _options.get_children():
		other.theme_type_variation = &"PrimaryButton" if other == button else &"SecondaryButton"
	_show_cards(option.candidates())
	for card: AbilityCard in _cards.get_children():
		card.toggle_mode = true
		var box := UIStyle.box(UIStyle.BORDER, UIStyle.RADIUS, UIStyle.GOLD, 2)
		card.add_theme_stylebox_override("pressed", box)
		card.add_theme_stylebox_override("hover_pressed", box)
		if option.change == EventOption.Change.UPGRADE:
			card.show_upgrade()
		card.toggled.connect(_choose.bind(card.ability))

func _choose(is_chosen: bool, ability: Ability) -> void:
	if is_chosen:
		_chosen.append(ability)
	else:
		_chosen.erase(ability)
	if _chosen.size() == _option.choices():
		_apply(_chosen)

func _apply(moves: Array[Ability]) -> void:
	var results := _option.apply(moves)
	_health_bar.refresh()
	_options.hide()
	_continue_button.show()
	if _option.change == EventOption.Change.ADD_CHAIN:
		_title.text = _option.text
		return
	_show_cards(results)
	for card: AbilityCard in _cards.get_children():
		UIStyle.ignore_mouse(card)
	# Only as tall as the new moves need, to keep the button close to them
	await get_tree().process_frame
	_scroll.custom_minimum_size.y = minf(_cards.get_combined_minimum_size().y, _scroll.custom_minimum_size.y)

func _show_cards(moves: Array[Ability]) -> void:
	# Right away, so only the new ones are left. A card can be the one that was just clicked.
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	for ability in moves:
		var card := card_scene.instantiate() as AbilityCard
		card.is_draggable = false
		_cards.add_child(card)
		card.configure(ability)
	_scroll.show()

func _leave() -> void:
	Run.current().clear_node(Run.current().health)
	get_tree().change_scene_to_file(MAP_SCENE)
