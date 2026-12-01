class_name ExtendContractDialog
extends Control

## Extend Contract (mockup 06b): pick a length, see the salary and what it
## does to the payroll, then extend. The new deal starts when the current
## one ends. Lengths that wouldn't fit under the cap can't be picked.

signal finished(extended: bool)

const PANEL_WIDTH := 930.0
const BAR_HEIGHT := 10.0

var hero: Hero
var _length := 0
var _cards := {}
var _salary_value: Label
var _total_value: Label
var _payroll_title: Label
var _payroll_value: Label
var _payroll_bar: PayrollBar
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
	# Start on the longest length that fits, like the mockup's pick.
	for length in ContractRules.EXTENSION_LENGTHS:
		if _fits(length):
			_length = length
	_refresh()


func _start() -> int:
	return ContractRules.extension_start(hero, League.season)


func _salary(length: int) -> int:
	return ContractRules.extension_salary(hero, League.tier, length)


func _payroll_with(length: int) -> int:
	var extension := Contract.create(Contract.Kind.STANDARD, _salary(length), length, _start())
	return ContractRules.payroll_in_season(League.player_team(), _start(), {hero: extension})


func _fits(length: int) -> bool:
	return _payroll_with(length) <= LeagueTier.payroll_cap(League.tier)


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
	sub.add_child(UIStyle.label("Lv %d · %s · " % [hero.level, Hero.power_type_name(hero.power_type)], 19, UIStyle.TEXT.darkened(0.1)))
	var remaining := hero.contract.seasons_remaining(League.season)
	sub.add_child(UIStyle.label("Final season" if remaining <= 1 else "%d seasons remaining" % remaining, 19,
		UIStyle.PLAYER if remaining <= 1 else UIStyle.TEXT.darkened(0.1), 700 if remaining <= 1 else 400))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	v.add_child(UIStyle.heading("Choose a length", UIStyle.TEXT.darkened(0.1)))
	var cards := UIStyle.hbox(12)
	for length in ContractRules.EXTENSION_LENGTHS:
		cards.add_child(_length_card(length))
	v.add_child(cards)
	v.add_child(_summary())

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
	var fits := _fits(length)
	var v := UIStyle.vbox(2)
	v.add_child(UIStyle.label(RosterScreen._seasons(length), 15, UIStyle.TEXT.darkened(0.08)))
	v.add_child(UIStyle.label(UIStyle.money(_salary(length)), 27, UIStyle.TEXT, 700))
	v.add_child(UIStyle.label("per season" if fits else "Over the cap", 14, UIStyle.MUTED if fits else UIStyle.LOSS))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	if fits:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_length = length
				_refresh())
	else:
		card.modulate.a = 0.5
	_cards[length] = card
	return card


## New salary (and the change), the total, and the payroll the season the
## deal starts.
func _summary() -> Control:
	var v := UIStyle.vbox(8)
	var salary_row := UIStyle.hbox(8)
	salary_row.add_child(UIStyle.label("New salary", 18, UIStyle.TEXT.darkened(0.05)))
	salary_row.add_child(UIStyle.spacer())
	_salary_value = UIStyle.label("", 18, UIStyle.TEXT, 700)
	salary_row.add_child(_salary_value)
	v.add_child(salary_row)
	var total_row := UIStyle.hbox(8)
	total_row.add_child(UIStyle.label("Total", 18, UIStyle.TEXT.darkened(0.05)))
	total_row.add_child(UIStyle.spacer())
	_total_value = UIStyle.label("", 18, UIStyle.TEXT, 700)
	total_row.add_child(_total_value)
	v.add_child(total_row)
	var payroll_row := UIStyle.hbox(8)
	_payroll_title = UIStyle.label("", 16, UIStyle.TEXT.darkened(0.05))
	payroll_row.add_child(_payroll_title)
	payroll_row.add_child(UIStyle.spacer())
	_payroll_value = UIStyle.label("", 16, UIStyle.TEXT, 700)
	payroll_row.add_child(_payroll_value)
	v.add_child(payroll_row)
	_payroll_bar = PayrollBar.new()
	_payroll_bar.custom_minimum_size.y = BAR_HEIGHT
	v.add_child(_payroll_bar)
	return UIStyle.panel(v, 18, UIStyle.PANEL_RAISED)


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
	var cap := LeagueTier.payroll_cap(League.tier)
	var start := _start()
	_payroll_title.text = "Payroll next season" if start == League.season + 1 else "Payroll in Season %d" % start
	if _length == 0:
		_salary_value.text = "—"
		_total_value.text = "—"
		_payroll_value.text = "Over the cap"
		_confirm.text = "EXTEND"
		_confirm.disabled = true
		return
	var salary := _salary(_length)
	var change := salary - hero.contract.salary
	_salary_value.text = "%s (%s%s)" % [UIStyle.money(salary), "+" if change >= 0 else "−", UIStyle.money(absi(change))]
	_total_value.text = "%s over %s" % [UIStyle.money(salary * _length), RosterScreen._seasons(_length)]
	var payroll := _payroll_with(_length)
	_payroll_value.text = "%s of %s cap" % [UIStyle.money(payroll), UIStyle.money(cap)]
	_payroll_bar.set_values(float(payroll - salary) / cap, float(payroll) / cap)
	_confirm.text = "EXTEND FOR %s" % RosterScreen._seasons(_length).to_upper()
	_confirm.disabled = false


func _close(extended: bool) -> void:
	finished.emit(extended)
	queue_free()


## The payroll bar: everyone else's salaries in orange, this hero's new
## salary in a lighter orange on top.
class PayrollBar extends Control:
	var others := 0.0
	var total := 0.0

	func set_values(others_: float, total_: float) -> void:
		others = others_
		total = total_
		queue_redraw()

	func _draw() -> void:
		var r := size.y * 0.5
		draw_style_box(UIStyle.box(UIStyle.BG, int(r), UIStyle.BORDER, 0), Rect2(Vector2.ZERO, size))
		if total > 0.0:
			draw_style_box(UIStyle.box(UIStyle.PLAYER.lightened(0.35), int(r), UIStyle.PLAYER, 0), Rect2(0, 0, size.x * clampf(total, 0.0, 1.0), size.y))
		if others > 0.0:
			draw_style_box(UIStyle.box(UIStyle.PLAYER, int(r), UIStyle.PLAYER, 0), Rect2(0, 0, size.x * clampf(others, 0.0, 1.0), size.y))
