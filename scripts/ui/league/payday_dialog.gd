class_name PaydayDialog
extends Control

## Payday, at the end of the season (from the season-end screen): what the
## team earned this season, the money in the bank, the salaries due, and
## what's left. If the player can't cover the salaries they have to waive
## heroes until they can (down to a full fight's worth). What that costs can
## put them in debt. Pay salaries emits `paid`.

signal paid

const PANEL_WIDTH := 760.0

var _content: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL, 18, UIStyle.GOLD.darkened(0.3), 2)
	s.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)
	_content = UIStyle.vbox(14)
	_content.custom_minimum_size.x = PANEL_WIDTH
	panel.add_child(_content)
	_build()


func _build() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var due := League.salaries_due()
	var after := League.money - due
	var title := UIStyle.label("PAYDAY", 40, UIStyle.GOLD, 800, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(title)

	var ledger := UIStyle.vbox(8)
	ledger.add_child(_line("Earned this season", Finances.signed_money(League.season_earnings), UIStyle.WIN))
	ledger.add_child(_line("Money now", UIStyle.money(League.money + League.payday_waive_costs), UIStyle.TEXT))
	ledger.add_child(_line("Salaries due", Finances.signed_money(-due), UIStyle.LOSS))
	if League.payday_waive_costs > 0:
		ledger.add_child(_line("Waived contracts", Finances.signed_money(-League.payday_waive_costs), UIStyle.LOSS))
	ledger.add_child(RosterScreen._rule())
	ledger.add_child(_line("After payday", UIStyle.money(after), UIStyle.GOLD if after >= 0 else UIStyle.LOSS, 24))
	_content.add_child(UIStyle.panel(ledger, 18, UIStyle.PANEL_RAISED))

	var must_waive := League.payday_needs_waive()
	if must_waive:
		_content.add_child(UIStyle.label("Waive heroes to cover the salaries: %s short" % UIStyle.money(League.payday_shortfall()), 18, UIStyle.LOSS, 700))
		_content.add_child(_waive_list())

	var pay := UIStyle.primary_button("PAY SALARIES · %s" % UIStyle.money(due), 22)
	pay.custom_minimum_size.y = 62
	pay.disabled = must_waive
	pay.pressed.connect(func() -> void:
		League.pay_salaries()
		paid.emit()
		queue_free())
	_content.add_child(pay)


func _line(label: String, value: String, color: Color, size := 19) -> Control:
	var h := UIStyle.hbox(8)
	h.add_child(UIStyle.label(label, size, UIStyle.TEXT.darkened(0.05)))
	h.add_child(UIStyle.spacer())
	h.add_child(UIStyle.label(value, size, color, 800))
	return h


## The roster, priciest first, each with what waiving them costs.
func _waive_list() -> Control:
	var v := UIStyle.vbox(8)
	var heroes := League.player_team().roster.duplicate()
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool: return _salary(a) > _salary(b))
	for hero: Hero in heroes:
		var h := UIStyle.hbox(12)
		h.add_child(UIStyle.portrait(hero, 40))
		var who := UIStyle.vbox(0)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(UIStyle.label(hero.hero_name, 18, UIStyle.TEXT, 700))
		who.add_child(UIStyle.label("Lv %d · %s" % [hero.level, hero.type_text()], 14, UIStyle.MUTED))
		h.add_child(who)
		var salary := UIStyle.label(UIStyle.money(_salary(hero)), 18, UIStyle.TEXT, 700)
		salary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(salary)
		var waive := UIStyle.secondary_button("Waive · %s" % UIStyle.money(League.waive_cost(hero)), 16)
		waive.custom_minimum_size = Vector2(150, 44)
		waive.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		waive.add_theme_color_override("font_color", UIStyle.LOSS)
		waive.pressed.connect(func() -> void:
			League.waive(hero)
			_build())
		h.add_child(waive)
		v.add_child(UIStyle.panel(h, 10, UIStyle.PANEL_RAISED))
	return v


static func _salary(hero: Hero) -> int:
	var c := hero.contract_for_season(League.season)
	return c.salary if c != null else 0
