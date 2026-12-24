class_name MasteryRow
extends PanelContainer

## One move on the Roster and team pages: its tag (super, assist,
## reaction), name, mastery badge, roles and power, and under it the bar to its
## next rank with "pts / next" or "Max". Hovering shows the move's
## description and power (MoveTooltip).

var info: MoveInfo


static func create(hero: Hero, info_: MoveInfo) -> MasteryRow:
	var row := MasteryRow.new()
	row.info = info_
	row.tooltip_text = info_.move_name
	var is_super := info_.kind == MoveInfo.Kind.SUPER
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 8, UIStyle.GOLD.darkened(0.55) if is_super else UIStyle.BORDER, 1)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	row.add_theme_stylebox_override("panel", s)

	var v := UIStyle.vbox(8)
	var top := UIStyle.hbox(10)
	if info_.tag() != "":
		top.add_child(UIStyle.pill(info_.tag(), info_.tag_color(), true, 10))
	var name := UIStyle.label(info_.move_name, 16, UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name)
	top.add_child(UIStyle.rank_badge(info_.rank, 12, true))
	if info_.kind == MoveInfo.Kind.ATTACK and info_.subline != "":
		var roles := UIStyle.label(info_.subline, 12, UIStyle.MUTED)
		roles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(roles)
	top.add_child(UIStyle.spacer())
	var power := UIStyle.label(info_.short_power(), 13, UIStyle.MUTED)
	power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(power)
	v.add_child(top)
	# Other teams' heroes don't show their progress (League.shows_progress).
	if not League.shows_progress(hero):
		row.add_child(v)
		UIStyle.ignore_mouse(v)
		return row

	var bottom := UIStyle.hbox(12)
	var top_rank := hero.max_rank_for(info_.key)
	var points := hero.points_of(info_.key)
	var maxed := info_.rank >= top_rank
	var capped := not maxed and info_.rank >= League.rank_cap()
	var bar := UIStyle.thin_bar(Mastery.progress(points, info_.rank, top_rank), UIStyle.GOLD if maxed else (UIStyle.DIM if capped else UIStyle.EXP), 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(bar)
	var text := "Max" if maxed else "%d / %d" % [points, Mastery.points_for_next(info_.rank)]
	var progress := UIStyle.label(text, 12, UIStyle.MUTED)
	progress.custom_minimum_size.x = 96
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(progress)
	v.add_child(bottom)
	row.add_child(v)
	UIStyle.ignore_mouse(v)
	return row


func _make_custom_tooltip(_for_text: String) -> Object:
	return MoveTooltip.create(info)
