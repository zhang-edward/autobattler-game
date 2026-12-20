class_name NavBar
extends PanelContainer

## The bar across the top of the season screens: the player's team and
## record, the screen tabs, money (and the salaries due at season's end),
## roster count and the menu button.

signal tab_selected(tab: Tab)
signal menu_pressed

enum Tab { NEXT_MATCH, ROSTER, STANDINGS, NEWS, FREE_AGENTS, TRADE, DRAFT, HISTORY }

const TAB_NAMES := {
	Tab.NEXT_MATCH: "NEXT MATCH",
	Tab.ROSTER: "ROSTER",
	Tab.STANDINGS: "STANDINGS",
	Tab.NEWS: "NEWS",
	Tab.FREE_AGENTS: "FREE AGENTS",
	Tab.TRADE: "TRADE",
	Tab.DRAFT: "DRAFT",
	Tab.HISTORY: "HISTORY",
}

const HEIGHT := 72.0

var _tab_buttons := {}
var _menu_button: Button
var _current: Tab = Tab.STANDINGS


func _init() -> void:
	var s := UIStyle.box(UIStyle.PANEL)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	add_theme_stylebox_override("panel", s)
	custom_minimum_size.y = HEIGHT


func _ready() -> void:
	var row := UIStyle.hbox(0)
	add_child(row)

	var team := League.player_team()
	var standings := League.standings()
	var team_box := UIStyle.hbox(12)
	team_box.add_child(TeamBadge.create(team, 46))
	var name_box := UIStyle.vbox(0)
	name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	name_box.add_child(UIStyle.label(team.team_name, 19, UIStyle.TEXT, 700))
	var row_data := standings.row_for(team)
	name_box.add_child(UIStyle.label("%d–%d · %s · %s" % [row_data.wins, row_data.losses, UIStyle.ordinal(standings.rank_of(team)), League.league_name()], 14, UIStyle.MUTED))
	team_box.add_child(name_box)
	team_box.custom_minimum_size.x = 240
	row.add_child(team_box)

	for tab in Tab.values():
		if not is_locked(tab):
			row.add_child(_make_tab(tab))

	row.add_child(UIStyle.spacer())

	# Money, and what's due at payday.
	var money_box := UIStyle.vbox(2)
	money_box.alignment = BoxContainer.ALIGNMENT_CENTER
	money_box.custom_minimum_size.x = 300
	var money_row := UIStyle.hbox(6)
	money_row.add_child(UIStyle.label("Money", 15, UIStyle.MUTED))
	money_row.add_child(UIStyle.spacer())
	money_row.add_child(UIStyle.label(UIStyle.money(League.money) if League.money >= 0 else "−" + UIStyle.money(-League.money), 19,
		UIStyle.GOLD if League.money >= 0 else UIStyle.LOSS, 800))
	money_box.add_child(money_row)
	var due := League.next_salaries()
	var due_row := UIStyle.hbox(6)
	due_row.add_child(UIStyle.label("Salaries at season's end", 13, UIStyle.MUTED))
	due_row.add_child(UIStyle.spacer())
	due_row.add_child(UIStyle.label(UIStyle.money(due), 13, UIStyle.LOSS if due > League.money else UIStyle.TEXT.darkened(0.1), 700))
	money_box.add_child(due_row)
	money_box.tooltip_text = "Matches earn money (more for wins, plus bonuses for post-season wins).\nEvery hero's salary is paid at the end of the season."
	row.add_child(money_box)

	var roster_gap := Control.new()
	roster_gap.custom_minimum_size.x = 28
	row.add_child(roster_gap)
	var roster_row := UIStyle.hbox(6)
	roster_row.alignment = BoxContainer.ALIGNMENT_CENTER
	roster_row.add_child(UIStyle.label("Roster", 15, UIStyle.MUTED))
	roster_row.add_child(UIStyle.label("%d / %d" % [team.roster_count(), Team.MAX_ROSTER], 15, UIStyle.TEXT, 700))
	row.add_child(roster_row)

	var menu_gap := Control.new()
	menu_gap.custom_minimum_size.x = 28
	row.add_child(menu_gap)
	var menu := UIStyle.secondary_button("☰", 20)
	_menu_button = menu
	menu.custom_minimum_size = Vector2(46, 46)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(menu_pressed.emit)
	row.add_child(menu)

	_refresh_tabs()


## Where the ☰ button is on screen, for placing the game menu under it.
func menu_button_rect() -> Rect2:
	return _menu_button.get_global_rect()


func select(tab: Tab) -> void:
	_current = tab
	_refresh_tabs()


func _make_tab(tab: Tab) -> Button:
	var b := Button.new()
	b.text = tab_title(tab)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UIStyle.font(700))
	b.add_theme_font_size_override("font_size", 17)
	b.custom_minimum_size = Vector2(0, HEIGHT)
	b.add_theme_color_override("font_color", UIStyle.MUTED)
	b.add_theme_color_override("font_hover_color", UIStyle.TEXT)
	for state in ["hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, _tab_box(false))
	b.pressed.connect(func() -> void:
		select(tab)
		tab_selected.emit(tab))
	_tab_buttons[tab] = b
	return b


func _tab_box(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = UIStyle.PANEL_RAISED if selected else Color(0, 0, 0, 0)
	s.content_margin_left = 22
	s.content_margin_right = 22
	if selected:
		s.border_color = UIStyle.PLAYER
		s.border_width_bottom = 3
		# Balance the underline so the label stays level with the others.
		s.content_margin_top = 3
	return s


func _refresh_tabs() -> void:
	for tab in _tab_buttons:
		var b: Button = _tab_buttons[tab]
		var selected: bool = tab == _current
		b.add_theme_stylebox_override("normal", _tab_box(selected))
		b.add_theme_stylebox_override("hover", _tab_box(selected))
		b.add_theme_color_override("font_color", UIStyle.TEXT if selected else UIStyle.MUTED)


## Whether `tab` isn't in the player's league yet. It's left out of the bar
## until a promotion unlocks it (see TabUnlockDialog).
static func is_locked(tab: Tab) -> bool:
	match tab:
		Tab.TRADE:
			return not League.trading_unlocked()
		Tab.FREE_AGENTS:
			return not League.free_agents_unlocked()
	return false


## The tab's label. Standings becomes Bracket once the post-season starts.
static func tab_title(tab: Tab) -> String:
	if tab == Tab.STANDINGS and League.bracket != null:
		return "BRACKET"
	return TAB_NAMES[tab]

