class_name RetirementDialog
extends Control

## The end-of-season pop-up for a player hero who's retiring (mockup
## Retirements): pay to delay it a season, pay to retire them into the Hall
## of Fame, or let them retire. Emits `finished` and closes.

signal finished

const PANEL_WIDTH := 660.0
const BUTTON_HEIGHT := 76.0

var hero: Hero


static func create(hero_: Hero) -> RetirementDialog:
	var dialog := RetirementDialog.new()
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
	var content := _content()
	content.custom_minimum_size.x = PANEL_WIDTH - 60
	var panel := UIStyle.panel(content, 30)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.PLAYER
	s.set_corner_radius_all(14)
	panel.custom_minimum_size.x = PANEL_WIDTH
	center.add_child(panel)


func _content() -> Control:
	var v := UIStyle.vbox(20)
	var title := UIStyle.vbox(4)
	title.add_child(UIStyle.label("END OF SEASON %d" % League.season, 12, UIStyle.PLAYER, 800))
	title.add_child(UIStyle.label("%s is retiring" % hero.hero_name, 28, UIStyle.TEXT, 800))
	v.add_child(title)
	v.add_child(_hero_card())
	var buttons := UIStyle.hbox(10)
	if RetirementRules.can_delay(hero):
		var delay := _choice("Delay a season", RetirementRules.delay_fee(hero), false)
		delay.disabled = League.delay_blocked_reason(hero) != ""
		delay.pressed.connect(func() -> void:
			if League.delay_retirement(hero):
				_close())
		buttons.add_child(delay)
	var hall_fee := RetirementRules.hall_of_fame_fee(hero)
	var hall := _choice("Retire into Hall of Fame", hall_fee, true)
	hall.disabled = hall_fee > League.money
	hall.pressed.connect(func() -> void:
		if League.retire_player_hero(hero, true):
			_close())
	buttons.add_child(hall)
	var retire := UIStyle.primary_button("Let them retire", 16)
	retire.custom_minimum_size.y = BUTTON_HEIGHT
	retire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retire.pressed.connect(func() -> void:
		if League.retire_player_hero(hero):
			_close())
	buttons.add_child(retire)
	v.add_child(buttons)
	return v


## Portrait, name, stars, archetype and seasons with the team.
func _hero_card() -> Control:
	var h := UIStyle.hbox(14)
	h.add_child(UIStyle.portrait(hero, 56))
	var v := UIStyle.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UIStyle.label(hero.hero_name, 18, UIStyle.TEXT, 800))
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero.stars, 13))
	var seasons := hero.player_seasons
	var with_you := "%d season%s with you" % [seasons, "" if seasons == 1 else "s"]
	sub.add_child(UIStyle.label("%s · %s" % [hero.type_text(), with_you], 13, UIStyle.MUTED))
	v.add_child(sub)
	h.add_child(v)
	var panel := UIStyle.panel(h, 16, UIStyle.PANEL_RAISED)
	return panel


## A button with a title and its fee under it, in gold.
func _choice(text: String, fee: int, gold_border: bool) -> Button:
	var b := UIStyle.secondary_button("", 16)
	b.custom_minimum_size.y = BUTTON_HEIGHT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UIStyle.vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var name := UIStyle.label(text, 16, UIStyle.TEXT, 800)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	var price := UIStyle.label(UIStyle.money(fee), 14, UIStyle.GOLD, 700)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(price)
	b.add_child(v)
	UIStyle.ignore_mouse(v)
	if gold_border:
		for state in ["normal", "hover", "pressed"]:
			var s := UIStyle.box(Color("2b2516"), 10, UIStyle.GOLD, 1)
			b.add_theme_stylebox_override(state, s)
	return b


func _close() -> void:
	finished.emit()
	queue_free()
