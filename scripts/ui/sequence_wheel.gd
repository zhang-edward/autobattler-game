class_name SequenceWheel
extends Control

## The player's sequence as a wheel, clockwise from the top. Drop a card to add
## it, drag a move around to reorder, click one to select it. Selecting a combo
## move wraps a band around it and the moves that charge it.

signal changed(sequence: Array[Ability])
signal selection_changed

const CHEVRON_SIZE := 7.0
# How far the band reaches past the moves in it
const BAND_MARGIN := 12.0
const BAND_BORDER := 3.0
const BAND_STEPS := 64
# The most of the space between two moves that a move can take up
const SLOT_SHARE := 0.8
const MOVE_SECONDS := 0.12

@export var slot_scene: PackedScene

var abilities: Array[Ability] = []
var slots: Array[SequenceSlot] = []
var selected: SequenceSlot

var _radius := 0.0
var _slot_size := Vector2.ZERO
var _drop_index := -1

func _ready() -> void:
	resized.connect(_layout)

func set_abilities(abilities_: Array[Ability]) -> void:
	abilities = abilities_.duplicate()
	var old_slots := slots.duplicate()
	slots.clear()
	for ability in abilities:
		var found := old_slots.filter(func(s: SequenceSlot) -> bool: return s.ability == ability)
		var slot: SequenceSlot
		if found.is_empty():
			slot = slot_scene.instantiate() as SequenceSlot
			add_child(slot)
			slot.configure(ability)
			slot.pressed.connect(func() -> void: select(null if slot == selected else slot))
		else:
			slot = found[0]
			old_slots.erase(slot)
		slot.set_order(slots.size())
		slots.append(slot)
	for slot in old_slots:
		remove_child(slot)
		slot.queue_free()
	if selected != null and not slots.has(selected):
		select(null)
	_layout()
	_update_slots()

func add(ability: Ability, index := abilities.size()) -> void:
	var sequence := abilities.duplicate()
	sequence.insert(index, ability)
	changed.emit(sequence)

func remove(slot: SequenceSlot) -> void:
	var sequence := abilities.duplicate()
	sequence.remove_at(slots.find(slot))
	changed.emit(sequence)

func select(slot: SequenceSlot) -> void:
	selected = slot
	_update_slots()
	queue_redraw()
	selection_changed.emit()

# Clicking empty space deselects. Presses on a move come through here too.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not slots.any(func(s: SequenceSlot) -> bool: return s.get_rect().has_point(event.position)):
		select(null)

# With a combo move selected, only it glows, and only the moves charging it stay bright
func _update_slots() -> void:
	var combo := _selected_combo()
	for i in slots.size():
		slots[i].set_charged(_is_charged(i) and (combo < 0 or i == combo))
		slots[i].set_selected(slots[i] == selected)
		slots[i].set_dimmed(combo >= 0 and i != combo and not _charges(i, combo))

# The index of the selected move if it has a combo bonus, or -1
func _selected_combo() -> int:
	return slots.find(selected) if selected != null and selected.ability.combo_bonus != null else -1

func _charges(index: int, combo: int) -> bool:
	var steps_before := posmod(combo - index, abilities.size())
	return steps_before <= abilities[combo].combo_bonus.marked_moves(abilities, combo) and abilities[index].attack_type == abilities[combo].combo_bonus.attack_type

# A move already on the wheel swaps along as it's dragged
func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if data is SequenceSlot:
		var from := slots.find(data)
		var to := posmod(roundi(_turn(at_position) * abilities.size()), abilities.size())
		if from != to:
			var sequence := abilities.duplicate()
			sequence.insert(to, sequence.pop_at(from))
			changed.emit(sequence)
		return true
	if data is AbilityCard:
		_drop_index = _insert_index(at_position)
		queue_redraw()
		return true
	return false

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if data is AbilityCard:
		add((data as AbilityCard).ability, _insert_index(at_position))

func _insert_index(at_position: Vector2) -> int:
	return 0 if abilities.is_empty() else floori(_turn(at_position) * abilities.size()) + 1

# How far around the loop a point is, 0 to 1 clockwise from the top
func _turn(at: Vector2) -> float:
	var offset := at - size * 0.5
	return fposmod(atan2(offset.x, -offset.y) / TAU, 1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_drop()

func _process(_delta: float) -> void:
	if _drop_index >= 0 and not get_global_rect().has_point(get_global_mouse_position()):
		_clear_drop()

func _clear_drop() -> void:
	_drop_index = -1
	queue_redraw()

func _is_charged(index: int) -> bool:
	return abilities[index].combo_bonus != null and abilities[index].combo_bonus.is_charged_at(abilities, index)

func _layout() -> void:
	if slots.is_empty():
		queue_redraw()
		return
	var full_size := slots[0].custom_minimum_size
	var space := minf(size.x, size.y) - (BAND_MARGIN + BAND_BORDER) * 2.0
	var share := SLOT_SHARE * sin(PI / maxi(slots.size(), 2))
	var fit_scale := minf(1.0, share * space / (1.0 + share) / full_size.x)
	_slot_size = full_size * fit_scale
	_radius = (space - _slot_size.x) * 0.5
	for i in slots.size():
		slots[i].size = full_size
		slots[i].pivot_offset = full_size * 0.5
		slots[i].set_fit_scale(fit_scale)
		slots[i].set_selected(slots[i] == selected)
		slots[i].move_to(_point(i) - full_size * 0.5, MOVE_SECONDS)
	queue_redraw()

# `index` counts slots around the wheel and can be in between two
func _point(index: float) -> Vector2:
	return size * 0.5 + Vector2.UP.rotated(TAU * index / abilities.size()) * _radius

func _draw() -> void:
	if abilities.is_empty():
		return
	draw_circle(size * 0.5, _radius, UIStyle.BORDER, false, 3.0, true)
	var combo := _selected_combo()
	if combo >= 0:
		_draw_band(combo)
	for i in abilities.size():
		_draw_chevron(i + 0.5)
	if _drop_index > 0:
		draw_circle(_point(_drop_index - 0.5), 13.0, UIStyle.PLAYER, true, -1.0, true)

func _draw_band(combo: int) -> void:
	var length := abilities[combo].combo_bonus.marked_moves(abilities, combo)
	var points := PackedVector2Array()
	for step in BAND_STEPS + 1:
		points.append(_point(combo - length + length * float(step) / BAND_STEPS))
	var charged := _is_charged(combo)
	var width := _slot_size.x + BAND_MARGIN * 2.0
	_draw_thick(points, width + BAND_BORDER * 2.0, UIStyle.GOLD if charged else UIStyle.DIM)
	_draw_thick(points, width, UIStyle.PLAYER_ROW if charged else UIStyle.BG)

func _draw_thick(points: PackedVector2Array, width: float, color: Color) -> void:
	if points[0] != points[-1]:
		draw_polyline(points, color, width, true)
	draw_circle(points[0], width * 0.5, color, true, -1.0, true)
	draw_circle(points[-1], width * 0.5, color, true, -1.0, true)

func _draw_chevron(index: float) -> void:
	var tip := _point(index)
	var forward := (_point(index + 0.02) - _point(index - 0.02)).normalized()
	var side := forward.orthogonal()
	draw_polyline(PackedVector2Array([tip - (forward + side) * CHEVRON_SIZE, tip, tip - (forward - side) * CHEVRON_SIZE]), UIStyle.DIM, 3.0, true)
