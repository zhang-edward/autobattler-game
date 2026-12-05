class_name NavBar
extends PanelContainer

## The bar across the top of the season screens: the player's team and
## record, the screen tabs, payroll, roster count and the menu button.

signal tab_selected(tab: Tab)
signal menu_pressed

enum Tab { NEXT_MATCH, ROSTER, STANDINGS, FREE_AGENTS, TRADE }

const TAB_NAMES := {
	Tab.NEXT_MATCH: "NEXT MATCH",
	Tab.ROSTER: "ROSTER",
	Tab.STANDINGS: "STANDINGS",
	Tab.FREE_AGENTS: "FREE AGENTS",
	Tab.TRADE: "TRADE",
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
	name_box.add_child(UIStyle.label("%d–%d · %s" % [row_data.wins, row_data.losses, LeagueTier.display_name(League.tier)], 14, UIStyle.MUTED))
	team_box.add_child(name_box)
	team_box.custom_minimum_size.x = 240
	row.add_child(team_box)

	for tab in Tab.values():
		row.add_child(_make_tab(tab))

	row.add_child(UIStyle.spacer())

	# Payroll
	var cap := LeagueTier.payroll_cap(League.tier)
	var payroll := team.payroll()
	var payroll_box := UIStyle.vbox(6)
	payroll_box.alignment = BoxContainer.ALIGNMENT_CENTER
	payroll_box.custom_minimum_size.x = 300
	var payroll_row := UIStyle.hbox(4)
	payroll_row.add_child(UIStyle.label("Payroll", 15, UIStyle.MUTED))
	payroll_row.add_child(UIStyle.spacer())
	payroll_row.add_child(UIStyle.label(UIStyle.money(payroll), 15, UIStyle.TEXT, 700))
	payroll_row.add_child(UIStyle.label("/ " + UIStyle.money(cap), 15, UIStyle.MUTED))
	payroll_box.add_child(payroll_row)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.max_value = cap
	bar.value = mini(payroll, cap)
	bar.add_theme_stylebox_override("background", UIStyle.box(UIStyle.BG, 3, UIStyle.BG, 0))
	bar.add_theme_stylebox_override("fill", UIStyle.box(UIStyle.LOSS if payroll > cap else UIStyle.PLAYER, 3, UIStyle.PLAYER, 0))
	payroll_box.add_child(bar)
	row.add_child(payroll_box)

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
	var locked := _is_locked(tab)
	var b := Button.new()
	b.text = ("🔒 " if locked else "") + tab_title(tab)
	b.disabled = locked
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UIStyle.font(700))
	b.add_theme_font_size_override("font_size", 17)
	b.custom_minimum_size = Vector2(0, HEIGHT)
	b.add_theme_color_override("font_disabled_color", UIStyle.DIM)
	b.add_theme_color_override("font_color", UIStyle.MUTED)
	b.add_theme_color_override("font_hover_color", UIStyle.TEXT)
	for state in ["hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, _tab_box(false))
	if locked:
		b.tooltip_text = "Unlocks in the Pro League"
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


## The tab's label. Standings becomes Bracket once the post-season starts.
static func tab_title(tab: Tab) -> String:
	if tab == Tab.STANDINGS and League.bracket != null:
		return "BRACKET"
	return TAB_NAMES[tab]


static func _is_locked(tab: Tab) -> bool:
	match tab:
		Tab.FREE_AGENTS:
			return not LeagueTier.free_agency_unlocked(League.tier)
		Tab.TRADE:
			return not LeagueTier.trades_unlocked(League.tier)
	return false
