class_name GameMenu
extends Control

## The game menu (mockup 01c), dropped down from the nav bar's ☰ button:
## where you are in the season, Save game and Settings (not built yet, so
## shown disabled), How to play, and Quit to title. Clicking outside closes it.

signal quit_to_title

const WIDTH := 360.0

var _anchor_rect: Rect2


## `anchor_rect` is the menu button's rect, in screen coordinates.
static func create(anchor_rect: Rect2) -> GameMenu:
	var menu := GameMenu.new()
	menu._anchor_rect = anchor_rect
	return menu


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			queue_free())

	var v := UIStyle.vbox(2)
	var status := UIStyle.hbox(8)
	status.custom_minimum_size.y = 34
	var dot := UIStyle.label("●", 12, UIStyle.WIN)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(dot)
	var where := UIStyle.label(_where(), 15, UIStyle.TEXT.darkened(0.1))
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(where)
	v.add_child(_padded(status))
	v.add_child(RosterScreen._rule())
	v.add_child(_item("Save game", "Coming later", Callable()))
	v.add_child(_item("Settings", "Coming later", Callable()))
	v.add_child(_item("How to play", "", _open_how_to_play))
	v.add_child(RosterScreen._rule())
	var quit := _item("Quit to title", "", func() -> void: quit_to_title.emit())
	quit.add_theme_color_override("font_color", UIStyle.LOSS)
	quit.add_theme_color_override("font_hover_color", UIStyle.LOSS.lightened(0.15))
	v.add_child(quit)

	var panel := UIStyle.panel(v, 12, UIStyle.PANEL_RAISED)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UIStyle.MUTED.darkened(0.35)
	panel.custom_minimum_size.x = WIDTH
	panel.position = Vector2(_anchor_rect.end.x - WIDTH, _anchor_rect.end.y + 10)
	add_child(panel)


## "Season 1 · Week 7", or the post-season round.
static func _where() -> String:
	var text := "Season %d · " % League.season
	match League.phase:
		League.Phase.REGULAR_SEASON:
			return text + "Week %d" % League.current_week
		League.Phase.POST_SEASON:
			return text + League.bracket.round_name(League.bracket.current_round_index())
	return text + "Season over"


static func _padded(content: Control) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_child(content)
	return m


## A menu row. With no action it's disabled and shows `note` on the right.
func _item(text: String, note: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 54
	b.add_theme_font_override("font", UIStyle.font(600))
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", UIStyle.TEXT)
	b.add_theme_color_override("font_hover_color", UIStyle.TEXT)
	b.add_theme_color_override("font_disabled_color", UIStyle.DIM)
	var normal := UIStyle.box(Color(0, 0, 0, 0), 8, UIStyle.BORDER, 0)
	normal.content_margin_left = 14
	var hover := UIStyle.box(UIStyle.PANEL, 8, UIStyle.BORDER, 0)
	hover.content_margin_left = 14
	for state in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	if action.is_valid():
		b.pressed.connect(action)
	else:
		b.disabled = true
		# The note sits at the button's right edge.
		var tag := UIStyle.label(note, 14, UIStyle.DIM)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		tag.anchor_bottom = 1.0
		tag.offset_left = -140
		tag.offset_right = -14
		b.add_child(tag)
	return b


func _open_how_to_play() -> void:
	var dialog := HowToPlayDialog.new()
	get_parent().add_child(dialog)
	queue_free()


## A short rules summary.
class HowToPlayDialog extends Control:
	static func _sections() -> Array:
		var supports := League.fight_size() - 1
		return [
			["The season", "%d teams, %d matches, one against each team. The top %d make the post-season. %s" % [League.teams.size(),
				League.teams.size() - 1, League.playoff_teams(), "Win the final to take the title." if LeagueRules.is_top_tier(League.tier)
				else "Win the final to move up to the %s." % LeagueRules.display_name(LeagueRules.next_tier(League.tier))]],
			["Matches", "Best of 3 rounds (best of 5 in the post-season). Your lead fights the whole round; %s on the bench. Each team shares one health bar."
				% ("one support waits" if supports == 1 else "%s supports wait" % ["two", "three"][supports - 2])],
			["Bench", "Tap a support to call their assist: they dash in, use their assist move, and dash out. Support 1 also has a reaction that fires on its own when something happens to your lead. Both recharge after use."],
			["Supers", "Your team's super meter fills from dealing and taking damage. When it's full, tap Super. Supers can be blocked."],
			["Blocking", "Heroes block on their own. Blocked hits drain the hero's poise bar; when it's empty, the guard breaks and the hero is open to hits."],
			["Your heroes", "Pick your lead and supports on the match preview. Every match earns your heroes EXP: each level adds health and poise, and levels 3, 6, 10 and 15 let you pick a new attack, until they know as many as their stars allow (2 at 1★ up to 5). Every move a hero uses earns mastery, from 1 to 4, hitting harder and recharging faster. More stars means faster EXP and mastery, and only 5-star heroes' attacks reach mastery 4. Each league caps levels and mastery."],
		]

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
		var v := UIStyle.vbox(16)
		v.custom_minimum_size.x = 780
		v.add_child(UIStyle.label("How to play", 34, UIStyle.TEXT, 700))
		for section in _sections():
			var block := UIStyle.vbox(2)
			block.add_child(UIStyle.heading(section[0], UIStyle.PLAYER))
			var body := UIStyle.label(section[1], 17, UIStyle.TEXT.darkened(0.05))
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			block.add_child(body)
			v.add_child(block)
		var bottom := UIStyle.hbox(0)
		bottom.add_child(UIStyle.spacer())
		var close := UIStyle.primary_button("GOT IT", 21)
		close.custom_minimum_size = Vector2(180, 56)
		close.pressed.connect(queue_free)
		bottom.add_child(close)
		v.add_child(bottom)
		center.add_child(UIStyle.panel(v, 34))
