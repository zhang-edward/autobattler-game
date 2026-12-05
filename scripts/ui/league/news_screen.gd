class_name NewsScreen
extends Control

## The News tab: League.news, newest first, grouped by season and week.
## Filters across the top narrow it to the player's team, injuries, roster
## moves (signings, releases, raises), the draft (hype and picks), or
## awards. Also opens as an overlay (NewsScreen.overlay) where there's no
## nav bar, e.g. during the offseason.

signal closed

const FILTERS := ["All", "Your team", "Injuries", "Moves", "Draft", "Awards"]
const KIND_FILTERS := {
	"Injuries": [League.NewsKind.INJURY],
	"Moves": [League.NewsKind.SIGNING, League.NewsKind.RELEASE, League.NewsKind.RAISE, League.NewsKind.TRADE],
	"Draft": [League.NewsKind.HYPE, League.NewsKind.DRAFT],
	"Awards": [League.NewsKind.AWARD],
}
const KIND_TAGS := {
	League.NewsKind.INJURY: ["INJURY", UIStyle.LOSS],
	League.NewsKind.SIGNING: ["SIGNING", UIStyle.WIN],
	League.NewsKind.RELEASE: ["RELEASE", UIStyle.MUTED],
	League.NewsKind.DRAFT: ["DRAFT", UIStyle.OPPONENT],
	League.NewsKind.HYPE: ["DRAFT BUZZ", UIStyle.PSYCHIC],
	League.NewsKind.AWARD: ["AWARD", UIStyle.GOLD],
	League.NewsKind.RAISE: ["CONTRACT", UIStyle.PLAYER],
	League.NewsKind.TRADE: ["TRADE", UIStyle.EXP],
}
const TAG_WIDTH := 118.0

## Which filter opens first ("All" unless set before adding).
var start_filter := "All"
var _filter := "All"
var _filter_buttons := {}
var _list: VBoxContainer
var _scroll: ScrollContainer
var _closable := false


## The news as a full-screen overlay with a Close button. Emits `closed`
## and frees itself when closed.
static func overlay(filter := "All") -> NewsScreen:
	var screen := NewsScreen.new()
	screen._closable = true
	screen.start_filter = filter
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	_filter = start_filter
	var root: Control = self
	if _closable:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var dim := ColorRect.new()
		dim.color = Color(0.02, 0.03, 0.06, 0.8)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			margin.add_theme_constant_override("margin_" + side, 220)
		for side in ["top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 60)
		add_child(margin)
		root = margin

	var v := UIStyle.vbox(16)
	var header := UIStyle.hbox(10)
	var title := UIStyle.label("LEAGUE NEWS", 28, UIStyle.TEXT, 800)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(UIStyle.spacer())
	for filter: String in FILTERS:
		var b := UIStyle.secondary_button(filter, 16)
		b.custom_minimum_size.y = 42
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_filter.bind(filter))
		_filter_buttons[filter] = b
		header.add_child(b)
	if _closable:
		var close := UIStyle.primary_button("CLOSE", 17)
		close.custom_minimum_size = Vector2(120, 42)
		close.pressed.connect(func() -> void:
			closed.emit()
			queue_free())
		header.add_child(close)
	v.add_child(header)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = UIStyle.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	v.add_child(_scroll)
	var panel := UIStyle.panel(v, 24)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(panel)
	_refresh()


func _set_filter(filter: String) -> void:
	_filter = filter
	_refresh()


func _refresh() -> void:
	for filter: String in _filter_buttons:
		var b: Button = _filter_buttons[filter]
		var on := filter == _filter
		b.add_theme_color_override("font_color", UIStyle.PLAYER if on else UIStyle.MUTED)
		# Every state gets the same padding, so hovering doesn't change the
		# button's size (the hover style's wider padding cut the text off).
		var bg := UIStyle.PLAYER_ROW if on else UIStyle.PANEL
		var border := UIStyle.PLAYER if on else UIStyle.BORDER
		b.add_theme_stylebox_override("normal", UIStyle._padded(UIStyle.box(bg, 10, border, 1), 16))
		b.add_theme_stylebox_override("hover", UIStyle._padded(UIStyle.box(UIStyle.PANEL_RAISED if not on else bg, 10,
			border if on else UIStyle.MUTED, 1), 16))
		b.add_theme_stylebox_override("pressed", UIStyle._padded(UIStyle.box(UIStyle.BG, 10, border if on else UIStyle.MUTED, 1), 16))
		b.add_theme_color_override("font_hover_color", UIStyle.PLAYER if on else UIStyle.TEXT)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var items := _filtered()
	if items.is_empty():
		var empty := UIStyle.label("No news yet." if _filter == "All" else "Nothing here yet.", 18, UIStyle.MUTED)
		_list.add_child(empty)
		return
	var group := ""
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		var item_group := "Season %d · %s" % [item["season"], item["when"]]
		if item_group != group:
			group = item_group
			if _list.get_child_count() > 0:
				_list.add_child(RosterScreen._gap(6))
			_list.add_child(UIStyle.heading(group))
		_list.add_child(_row(item))
	_scroll.scroll_vertical = 0


func _filtered() -> Array[Dictionary]:
	var player := League.player_team()
	var result: Array[Dictionary] = []
	for item in League.news:
		match _filter:
			"All":
				pass
			"Your team":
				if item["team"] != player:
					continue
			_:
				if not (KIND_FILTERS[_filter] as Array).has(item["kind"]):
					continue
		result.append(item)
	return result


func _row(item: Dictionary) -> Control:
	var team: Team = item["team"]
	var mine := team != null and team.is_player
	var h := UIStyle.hbox(14)
	var tag: Array = KIND_TAGS[item["kind"]]
	var pill := UIStyle.pill(tag[0], tag[1], false, 12, TAG_WIDTH)
	h.add_child(pill)
	if team != null:
		var badge := TeamBadge.create(team, 30)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(badge)
	else:
		var gap := Control.new()
		gap.custom_minimum_size.x = 30
		h.add_child(gap)
	var text := UIStyle.label(item["text"], 17, UIStyle.TEXT if mine or item["kind"] == League.NewsKind.HYPE else UIStyle.TEXT.darkened(0.12), 600 if mine else 400)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(text)
	var p := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if mine else UIStyle.PANEL_RAISED, 8, UIStyle.PLAYER.darkened(0.3) if mine else UIStyle.PANEL_RAISED, 1)
	s.content_margin_left = 12
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	return p
