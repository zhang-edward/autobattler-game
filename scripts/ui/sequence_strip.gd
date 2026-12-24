class_name SequenceStrip
extends HFlowContainer

# Shows a move sequence as cards. Drop a card to insert or move it, click one to remove it.

signal changed

@export var card_scene: PackedScene

var _sequence: Array[Ability] = []
var _drop_index := -1

# Edits `sequence` in place
func configure(sequence: Array[Ability]) -> void:
	_sequence = sequence
	_rebuild()

func add(ability: Ability) -> void:
	_sequence.append(ability)
	_rebuild()

func remove(index: int) -> void:
	_sequence.remove_at(index)
	_rebuild()

func clear() -> void:
	_sequence.clear()
	_rebuild()

func _rebuild() -> void:
	for card in get_children():
		remove_child(card)
		card.queue_free()
	for i in _sequence.size():
		var card := card_scene.instantiate() as MoveCard
		add_child(card)
		card.configure(_sequence[i])
		card.pressed.connect(remove.bind(i))
	changed.emit()

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is MoveCard:
		return false
	_set_drop_index(_index_at(at_position))
	return true

func _drop_data(at_position: Vector2, data: Variant) -> void:
	var card := data as MoveCard
	var index := _index_at(at_position)
	if card.get_parent() == self:
		var from := card.get_index()
		_sequence.remove_at(from)
		if from < index:
			index -= 1
	_sequence.insert(index, card.ability)
	_rebuild()

func _index_at(at_position: Vector2) -> int:
	var row_margin := get_theme_constant("v_separation") * 0.5
	for i in get_child_count():
		var rect := (get_child(i) as Control).get_rect()
		if at_position.y < rect.position.y - row_margin:
			return i
		if at_position.y <= rect.end.y + row_margin and at_position.x < rect.get_center().x:
			return i
	return get_child_count()

func _set_drop_index(index: int) -> void:
	if index != _drop_index:
		_drop_index = index
		queue_redraw()

func _process(_delta: float) -> void:
	if _drop_index >= 0 and not (get_viewport().gui_is_dragging() and get_global_rect().has_point(get_global_mouse_position())):
		_set_drop_index(-1)

func _draw() -> void:
	if _drop_index < 0 or get_child_count() == 0:
		return
	var at_end := _drop_index == get_child_count()
	var rect := (get_child(_drop_index - 1 if at_end else _drop_index) as Control).get_rect()
	var gap := get_theme_constant("h_separation") * 0.5
	var x := rect.end.x + gap if at_end else rect.position.x - gap
	draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), UIStyle.PLAYER, 4.0)
