class_name MoveRow
extends PanelContainer

## One move in a moveset list: a coloured tag and the name, with an ⓘ.
## Hovering shows the move's description and power. Supers get a gold row.

var info: MoveInfo



## `show_power` puts the move's power on the right (the match preview), in
## place of the ⓘ.
static func create(info_: MoveInfo, compact := false, show_power := false) -> MoveRow:
	var row := MoveRow.new()
	row.info = info_
	var is_super := info_.kind == MoveInfo.Kind.SUPER
	var bg := UIStyle.GOLD.darkened(0.78) if is_super else UIStyle.PANEL_RAISED
	var border := UIStyle.GOLD.darkened(0.35) if is_super else UIStyle.BORDER
	var s := UIStyle.box(bg, 6, border, 1)
	s.content_margin_left = 10
	s.content_margin_right = 12
	s.content_margin_top = 6 if compact else 9
	s.content_margin_bottom = 6 if compact else 9
	row.add_theme_stylebox_override("panel", s)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	# Needs some tooltip text for the custom tooltip to show.
	row.tooltip_text = info_.move_name

	var h := UIStyle.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := UIStyle.pill(MoveInfo.tag(info_.kind), MoveInfo.color(info_.kind), true, 11, 58)
	h.add_child(tag)
	var name := UIStyle.label(info_.move_name, 15 if compact else 17, UIStyle.TEXT, 600)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name)
	if show_power:
		var power := UIStyle.label(info_.short_power(), 15, UIStyle.MUTED)
		power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(power)
	else:
		h.add_child(UIStyle.label("ⓘ", 15, UIStyle.DIM))
	row.add_child(h)
	for child in h.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## The big gold super box at the top of a match preview lead card.
static func create_super_card(info_: MoveInfo) -> MoveRow:
	var card := MoveRow.new()
	card.info = info_
	var s := UIStyle.box(UIStyle.GOLD.darkened(0.8), 8, UIStyle.GOLD.darkened(0.15), 1)
	s.content_margin_left = 18
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", s)
	card.tooltip_text = info_.move_name
	var h := UIStyle.hbox(16)
	var bolt := UIStyle.label("⚡", 26, UIStyle.GOLD)
	bolt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bolt)
	var left := UIStyle.vbox(0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(UIStyle.label("SUPER", 12, UIStyle.GOLD, 700))
	left.add_child(UIStyle.label(info_.move_name, 21, UIStyle.TEXT, 700))
	h.add_child(left)
	h.add_child(UIStyle.spacer())
	var right := UIStyle.vbox(0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	var power := UIStyle.label(info_.short_power(), 16, UIStyle.TEXT)
	power.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(power)
	var cost := UIStyle.label("Full meter", 15, UIStyle.TEXT.darkened(0.1))
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(cost)
	h.add_child(right)
	card.add_child(h)
	UIStyle.ignore_mouse(h)
	return card


func _make_custom_tooltip(_for_text: String) -> Object:
	var v := UIStyle.vbox(6)
	v.custom_minimum_size.x = 380
	var title := UIStyle.hbox(8)
	title.add_child(UIStyle.pill(MoveInfo.tag(info.kind), MoveInfo.color(info.kind), true, 11))
	title.add_child(UIStyle.label(info.move_name, 18, UIStyle.TEXT, 700))
	v.add_child(title)
	var description := UIStyle.label(info.description, 15, UIStyle.TEXT.darkened(0.1))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 360
	v.add_child(description)
	if info.power != "":
		var power := UIStyle.hbox(6)
		power.add_child(UIStyle.label("Power", 14, UIStyle.MUTED))
		power.add_child(UIStyle.label(info.power, 14, UIStyle.TEXT, 700))
		v.add_child(power)
	var panel := UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UIStyle.MUTED.darkened(0.3)
	return panel
