class_name ChainRow
extends PanelContainer

## One of the player's chains in setup. Moves can be dropped anywhere in it.
## Hovering a combo move dims the moves that don't charge it.

signal dropped(ability: Ability, chain: Chain, index: int)
## Null when no move is hovered
signal hovered(slot: SequenceSlot)

const MAX_DIAMETER := 108.0
const MARKER_WIDTH := 4.0

@export var slot_scene: PackedScene

var chain: Chain
var _drop_index := -1

@onready var _slots_area: Control = %SlotsArea
@onready var _slots: HBoxContainer = %Slots
@onready var _cooldown_label: Label = %CooldownLabel

func _ready() -> void:
	_slots_area.resized.connect(_fit_slots)

func configure(chain_: Chain) -> void:
	chain = chain_
	update()

func update() -> void:
	for slot in _slots.get_children():
		_slots.remove_child(slot)
		slot.queue_free()
	for ability in chain.abilities:
		var slot := slot_scene.instantiate() as SequenceSlot
		_slots.add_child(slot)
		slot.configure(ability)
		slot.set_slowest(ability.cooldown == chain.cooldown())
		slot.mouse_entered.connect(_hover.bind(slot))
		slot.mouse_exited.connect(_hover.bind(null))
	_cooldown_label.text = "" if chain.abilities.is_empty() else AbilityCard.seconds(chain.cooldown())
	_fit_slots()
	_hover(null)

func _fit_slots() -> void:
	var count := _slots.get_child_count()
	var gaps := _slots.get_theme_constant("separation") * (count - 1)
	for slot: SequenceSlot in _slots.get_children():
		slot.set_diameter(minf(floorf((_slots_area.size.x - gaps) / count), MAX_DIAMETER))

func is_charged(index: int) -> bool:
	var bonus := chain.abilities[index].combo_bonus
	return bonus != null and bonus.is_charged(bonus.charging_moves(chain.abilities, index).size())

func _hover(slot: SequenceSlot) -> void:
	var combo := -1 if slot == null or slot.ability.combo_bonus == null else slot.get_index()
	var charging: Array[int] = []
	if combo >= 0:
		charging = slot.ability.combo_bonus.charging_moves(chain.abilities, combo)
	for i in _slots.get_child_count():
		var other := _slots.get_child(i) as SequenceSlot
		other.set_charged(is_charged(i) and (combo < 0 or i == combo))
		other.set_dimmed(combo >= 0 and i != combo and not charging.has(i))
	hovered.emit(slot)

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is SequenceSlot and not data is AbilityCard:
		return false
	_set_drop_index(_insert_index(at_position))
	return true

func _drop_data(at_position: Vector2, data: Variant) -> void:
	dropped.emit(data.ability, chain, _insert_index(at_position))

func _insert_index(at_position: Vector2) -> int:
	return _slots.get_children().filter(func(slot: SequenceSlot) -> bool:
		return slot.get_global_rect().get_center().x - global_position.x < at_position.x).size()

func _set_drop_index(index: int) -> void:
	_drop_index = index
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_set_drop_index(-1)

func _process(_delta: float) -> void:
	if _drop_index >= 0 and not get_global_rect().has_point(get_global_mouse_position()):
		_set_drop_index(-1)

func _draw() -> void:
	if _drop_index < 0:
		return
	var gap := _slots.get_theme_constant("separation")
	var x := _slots.global_position.x - global_position.x - gap * 0.5
	if _drop_index > 0:
		x = (_slots.get_child(_drop_index - 1) as Control).get_global_rect().end.x - global_position.x + gap * 0.5
	draw_line(Vector2(x, gap), Vector2(x, size.y - gap), UIStyle.PLAYER, MARKER_WIDTH)
