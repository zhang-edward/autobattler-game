class_name HallOfFamePage
extends VBoxContainer

## The History tab's Hall of Fame (mockups Team history and Team history:
## hero drilldown): the player's Hall of Famers as cards, and a hero's own
## page when one is picked: their moveset and ranks as they retired, the
## awards they won and their career totals, and Unretire.

const CARD_WIDTH := 210.0
const COLUMNS := 6
const SIDE_WIDTH := 640.0

## The Hall of Famer whose page is open, or null for the cards.
static var _open: Hero


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 18)
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _open != null and League.hall_of_fame.has(_open):
		_add_hero_page(_open)
	else:
		_open = null
		_add_cards()


func _show(hero: Hero) -> void:
	_open = hero
	_build.call_deferred()


# ----- the cards -----

func _add_cards() -> void:
	var v := UIStyle.vbox(16)
	v.add_child(UIStyle.section_header("Hall of Fame"))
	if League.hall_of_fame.is_empty():
		v.add_child(UIStyle.label("No Hall of Famers yet", 17, UIStyle.MUTED))
	else:
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		for hero in League.hall_of_fame:
			grid.add_child(_card(hero))
		v.add_child(grid)
	var panel := UIStyle.panel(v, 20)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(panel)


func _card(hero: Hero) -> Control:
	var v := UIStyle.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var portrait := UIStyle.portrait(hero, 96)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(portrait)
	var name := UIStyle.label(hero.hero_name, 17, UIStyle.TEXT, 700)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	var stars := UIStyle.stars(hero.stars, 14)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(stars)
	var card := UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)
	card.custom_minimum_size.x = CARD_WIDTH
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_show(hero))
	UIStyle.ignore_mouse(v)
	return card


# ----- a Hall of Famer's page -----

func _add_hero_page(hero: Hero) -> void:
	var back := UIStyle.secondary_button("‹ Hall of Fame", 16)
	back.custom_minimum_size.y = 40
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void: _show(null))
	add_child(back)
	add_child(_header(hero))
	var body := UIStyle.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var moves := _moveset(hero)
	moves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(moves)
	var side := UIStyle.vbox(18)
	side.custom_minimum_size.x = SIDE_WIDTH
	side.add_child(_awards(hero))
	var career := _career(hero)
	career.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(career)
	body.add_child(side)
	add_child(body)


func _header(hero: Hero) -> Control:
	var h := UIStyle.hbox(20)
	h.add_child(UIStyle.portrait(hero, 100))
	var v := UIStyle.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(12)
	name_row.add_child(UIStyle.label(hero.hero_name, 36, UIStyle.TEXT, 800))
	var pill := UIStyle.archetype_pill(hero.archetype, 13)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(pill)
	v.add_child(name_row)
	var sub := UIStyle.hbox(14)
	sub.add_child(UIStyle.stars(hero.stars, 22))
	var when := "Retired %s" % hero.retired_text if hero.retired_text != "" else "Back for one more season"
	var meta := UIStyle.label(when, 15, UIStyle.MUTED)
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(meta)
	v.add_child(sub)
	h.add_child(v)
	h.add_child(_unretire(hero))
	return UIStyle.panel(h, 20)


## "Unretire · $96", or why they can't come back.
func _unretire(hero: Hero) -> Control:
	if hero.unretired:
		var used := UIStyle.label("Already unretired", 15, UIStyle.MUTED)
		used.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return used
	var b := UIStyle.secondary_button("Unretire · %s" % UIStyle.money(RetirementRules.unretire_fee(hero)), 16)
	b.custom_minimum_size = Vector2(220, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_color_override("font_color", UIStyle.GOLD)
	var reason := League.unretire_blocked_reason(hero)
	b.disabled = reason != ""
	b.tooltip_text = reason
	b.pressed.connect(func() -> void:
		if League.unretire(hero):
			_build.call_deferred())
	return b


func _moveset(hero: Hero) -> Control:
	var v := UIStyle.vbox(8)
	v.add_child(UIStyle.section_header("Moveset"))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info, true, true))
	return UIStyle.panel(v, 20)


## "Championship ×2", then each award they won.
func _awards(hero: Hero) -> Control:
	var counts := {}
	if hero.career.championships > 0:
		counts["Championship"] = hero.career.championships
	for season in League.history.seasons:
		for award in season.awards:
			var entry: Dictionary = season.awards[award]
			if entry.get("hero") == hero:
				var title: String = LeagueHistory.AWARDS[award]
				counts[title] = counts.get(title, 0) + 1
	var v := UIStyle.vbox(8)
	v.add_child(UIStyle.section_header("Awards"))
	if counts.is_empty():
		v.add_child(UIStyle.label("None", 16, UIStyle.MUTED))
	for title: String in counts:
		var row := UIStyle.hbox(8)
		row.add_child(UIStyle.label(title, 16, UIStyle.GOLD if title == "Championship" else UIStyle.TEXT, 700))
		row.add_child(UIStyle.spacer())
		row.add_child(UIStyle.label("×%d" % counts[title], 16, UIStyle.MUTED, 700))
		v.add_child(row)
	return UIStyle.panel(v, 20)


func _career(hero: Hero) -> Control:
	var c := hero.career
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.section_header("Career"))
	v.add_child(UIStyle.tile_grid([
		["Seasons", str(c.seasons)],
		["Fights", str(c.fights)],
		["Wins", str(c.wins)],
		["Knockouts", str(c.knockouts)],
		["Damage dealt", UIStyle.thousands(c.damage_dealt)],
		["Avg dmg per fight", "—" if c.fights == 0 else UIStyle.thousands(c.avg_damage_dealt())],
		["Longest combo", "—" if c.best_combo == 0 else "%d hits" % c.best_combo],
		["MVPs", str(c.mvps)],
		["Flawless rounds", str(c.flawless)],
	], 3))
	return UIStyle.panel(v, 20)
