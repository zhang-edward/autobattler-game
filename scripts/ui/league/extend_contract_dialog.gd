class_name ExtendContractDialog
extends Control

## Extend Contract: pick a length (each card shows that length's salary),
## see "$64 → $72 a season (+$8) · through Season 5", then extend. The new
## deal starts when the current one ends.

signal finished(extended: bool)

const PANEL_WIDTH := 930.0

var hero: Hero
var _length := 0
var _cards := {}
var _change: HBoxContainer
var _confirm: Button


static func create(hero_: Hero) -> ExtendContractDialog:
	var dialog := ExtendContractDialog.new()
	dialog.hero = hero_
	return dialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(_panel())
	_length = _lengths()[-1]
	_refresh()


## The lengths on offer: none past the hero's retirement.
func _lengths() -> Array[int]:
	var max_length := ContractRules.max_extension(hero, League.season)
	var lengths: Array[int] = []
	for length in ContractRules.EXTENSION_LENGTHS:
		if length <= max_length:
			lengths.append(length)
	if lengths.is_empty():
		lengths.append(ContractRules.EXTENSION_LENGTHS[0])
	return lengths


func _start() -> int:
	return ContractRules.extension_start(hero, League.season)


func _salary(length: int) -> int:
	return ContractRules.extension_salary(hero, length)


func _panel() -> Control:
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(20)
	top.add_child(UIStyle.portrait(hero, 76))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label("EXTEND CONTRACT", 14, UIStyle.PLAYER, 700))
	title.add_child(UIStyle.label(hero.hero_name, 34, UIStyle.TEXT, 700))
	var sub := UIStyle.hbox(0)
	sub.add_child(UIStyle.label("%s · %s · " % [UIStyle.star_text(hero.stars), hero.type_text()], 19, UIStyle.TEXT.darkened(0.1)))
	var remaining := hero.contract.seasons_remaining(League.season)
	sub.add_child(UIStyle.label("Final season" if remaining <= 1 else "%d seasons remaining" % remaining, 19,
		UIStyle.PLAYER if remaining <= 1 else UIStyle.TEXT.darkened(0.1), 700 if remaining <= 1 else 400))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	var cards := UIStyle.hbox(12)
	for length in _lengths():
		cards.add_child(_length_card(length))
	v.add_child(cards)
	_change = UIStyle.hbox(8)
	v.add_child(_change)

	var bottom := UIStyle.hbox(12)
	bottom.add_child(UIStyle.spacer())
	var cancel := UIStyle.secondary_button("Cancel", 19)
	cancel.custom_minimum_size = Vector2(130, 60)
	cancel.pressed.connect(_close.bind(false))
	bottom.add_child(cancel)
	_confirm = UIStyle.primary_button("", 21)
	_confirm.custom_minimum_size = Vector2(300, 60)
	_confirm.pressed.connect(func() -> void:
		if League.extend_contract(hero, _length):
			_close(true))
	bottom.add_child(_confirm)
	v.add_child(bottom)

	var panel := UIStyle.panel(v, 32)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.PLAYER.darkened(0.15)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	return panel


func _length_card(length: int) -> Control:
	var v := UIStyle.vbox(2)
	v.add_child(UIStyle.label(RosterScreen._seasons(length), 15, UIStyle.TEXT.darkened(0.08)))
	v.add_child(UIStyle.label(UIStyle.money(_salary(length)), 27, UIStyle.TEXT, 700))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_length = length
			_refresh())
	_cards[length] = card
	return card


func _refresh() -> void:
	for length in _cards:
		var picked: bool = length == _length
		var s := UIStyle.box(UIStyle.PLAYER_ROW if picked else UIStyle.PANEL_RAISED, 10,
			UIStyle.PLAYER if picked else UIStyle.BORDER, 2 if picked else 1)
		s.content_margin_left = 16
		s.content_margin_right = 12
		s.content_margin_top = 12
		s.content_margin_bottom = 12
		(_cards[length] as Control).add_theme_stylebox_override("panel", s)
	# "$64 → $72 a season (+$8) · through Season 5"
	for child in _change.get_children():
		_change.remove_child(child)
		child.queue_free()
	var salary := _salary(_length)
	var change := salary - hero.contract.salary
	_change.add_child(UIStyle.label("%s →" % UIStyle.money(hero.contract.salary), 20, UIStyle.TEXT.darkened(0.1)))
	_change.add_child(UIStyle.label("%s a season" % UIStyle.money(salary), 20, UIStyle.TEXT, 700))
	if change != 0:
		_change.add_child(UIStyle.label("(%s)" % Finances.signed_money(change), 20, UIStyle.PLAYER if change > 0 else UIStyle.WIN))
	_change.add_child(UIStyle.label("· through %s" % League.season_text(_start() + _length - 1), 20, UIStyle.MUTED))
	_confirm.text = "EXTEND FOR %s" % RosterScreen._seasons(_length).to_upper()


func _close(extended: bool) -> void:
	finished.emit(extended)
	queue_free()
