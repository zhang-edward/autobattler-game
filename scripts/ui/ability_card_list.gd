class_name AbilityCardList
extends HFlowContainer

signal changed

func cards() -> Array[AbilityCard]:
	var found: Array[AbilityCard] = []
	found.assign(get_children())
	return found

func add_card(card: AbilityCard) -> void:
	if card.get_parent() == null:
		add_child(card)
	else:
		card.reparent(self)
	changed.emit()

# Within a list, cards move as they're dragged
func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var card := data as AbilityCard
	if card == null:
		return false
	if card.get_parent() == self:
		_place(card, at_position)
	return true

func _drop_data(at_position: Vector2, data: Variant) -> void:
	var card := data as AbilityCard
	if card.get_parent() != self:
		var index := _index_at(at_position, card)
		card.reparent(self)
		move_child(card, index)
		changed.emit()

func _place(card: AbilityCard, at_position: Vector2) -> void:
	var index := _index_at(at_position, card)
	if index != card.get_index():
		move_child(card, index)
		changed.emit()

# How many of the other cards come before `at_position`
func _index_at(at_position: Vector2, dragged: AbilityCard) -> int:
	var index := 0
	for card in cards():
		if card == dragged:
			continue
		var rect := card.get_rect()
		if at_position.y < rect.position.y or (at_position.y < rect.end.y and at_position.x < rect.get_center().x):
			break
		index += 1
	return index
