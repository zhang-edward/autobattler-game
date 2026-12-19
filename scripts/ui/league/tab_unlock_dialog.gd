class_name TabUnlockDialog
extends Control

## Shown over the hub after a promotion that adds a nav bar tab (Trade or
## Free Agents): what it's for, and a button that opens it.

signal open_pressed(tab: NavBar.Tab)

const PANEL_WIDTH := 620.0
const TITLES := {
	NavBar.Tab.TRADE: "Trading",
	NavBar.Tab.FREE_AGENTS: "Free Agents",
}
const TEXTS := {
	NavBar.Tab.TRADE: "Swap heroes and draft picks with other teams. Sometimes they'll come to you with an offer.",
	NavBar.Tab.FREE_AGENTS: "Sign heroes who don't have a team. Each one costs a one-time fee on top of their salary.",
}

var tab: NavBar.Tab


static func create(tab_: NavBar.Tab) -> TabUnlockDialog:
	var dialog := TabUnlockDialog.new()
	dialog.tab = tab_
	return dialog


## The tabs the player's promotion to `tier` unlocked.
static func unlocked_by(tier: LeagueRules.Tier) -> Array[NavBar.Tab]:
	var tabs: Array[NavBar.Tab] = []
	if tier == LeagueRules.TRADING_UNLOCKS_IN:
		tabs.append(NavBar.Tab.TRADE)
	if tier == LeagueRules.FREE_AGENTS_UNLOCK_IN:
		tabs.append(NavBar.Tab.FREE_AGENTS)
	return tabs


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

	var v := UIStyle.vbox(14)
	v.custom_minimum_size.x = PANEL_WIDTH - 72
	var title := UIStyle.vbox(2)
	title.add_child(UIStyle.label("UNLOCKED", 14, UIStyle.GOLD, 700))
	title.add_child(UIStyle.label(TITLES[tab], 34, UIStyle.TEXT, 700))
	v.add_child(title)
	var text := UIStyle.label(TEXTS[tab], 18, UIStyle.TEXT.darkened(0.05))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text)
	v.add_child(RosterScreen._gap(6))
	var buttons := UIStyle.hbox(12)
	buttons.add_child(UIStyle.spacer())
	var later := UIStyle.secondary_button("Later", 19)
	later.custom_minimum_size = Vector2(130, 56)
	later.pressed.connect(queue_free)
	buttons.add_child(later)
	var open := UIStyle.primary_button("TAKE A LOOK", 20)
	open.custom_minimum_size = Vector2(200, 56)
	open.pressed.connect(func() -> void:
		open_pressed.emit(tab)
		queue_free())
	buttons.add_child(open)
	v.add_child(buttons)

	var panel := UIStyle.panel(v, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD.darkened(0.2)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	center.add_child(panel)
