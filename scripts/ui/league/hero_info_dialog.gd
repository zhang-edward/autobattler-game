class_name HeroInfoDialog
extends Control

## A quick look at a hero over the current screen: name, Overall, type and
## contract, their stats with growth potential, and their moveset. Opened
## from the Trade screen's ⓘ buttons. During a fight it shows what they've
## done in the match instead of their stats and contract. Closes with Close,
## Esc, or a click outside.

const PANEL_WIDTH := 880.0

var hero: Hero
## The team the hero plays for, for the colour (null: neutral).
var team: Team
## Their numbers for the match so far, when opened during a fight.
var match_line: BoxScore.Line


## Opens the dialog in `parent`, or over the current scene.
static func open(tree: SceneTree, hero_: Hero, team_: Team = null, parent: Node = null, match_line_: BoxScore.Line = null) -> HeroInfoDialog:
	var dialog := HeroInfoDialog.new()
	dialog.hero = hero_
	dialog.team = team_
	dialog.match_line = match_line_
	(parent if parent != null else tree.current_scene).add_child(dialog)
	return dialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			queue_free())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	var accent := UIStyle.MUTED
	if team != null:
		accent = UIStyle.PLAYER if team.is_player else UIStyle.OPPONENT
	var s := UIStyle.box(UIStyle.PANEL, 18, accent.darkened(0.2), 2)
	s.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(_content())
	center.add_child(panel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _content() -> Control:
	var v := UIStyle.vbox(18)
	v.custom_minimum_size.x = PANEL_WIDTH

	var top := UIStyle.hbox(18)
	top.add_child(UIStyle.portrait(hero, 84))
	var title := UIStyle.vbox(4)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(12)
	name_row.add_child(UIStyle.label(hero.hero_name, 34, UIStyle.TEXT, 800))
	var pill := UIStyle.archetype_pill(hero.archetype, 14)
	name_row.add_child(pill)
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED · " + League.injury_text(hero).to_upper(), UIStyle.LOSS, true, 13))
	title.add_child(name_row)
	title.add_child(UIStyle.label(_subtitle(), 17, UIStyle.TEXT.darkened(0.1)))
	top.add_child(title)
	var close := UIStyle.secondary_button("Close", 18)
	close.custom_minimum_size = Vector2(110, 48)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(queue_free)
	top.add_child(close)
	v.add_child(top)

	var body := UIStyle.hbox(18)
	var stats := _stats() if match_line == null else _match_stats()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(stats)
	var moves := _moves()
	moves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(moves)
	v.add_child(body)
	return v


## "Lv 5 · Rustwater Rams · $34 a season, 2 seasons left"
func _subtitle() -> String:
	var parts: Array[String] = ["Lv %d" % hero.level]
	var where := League.team_of(hero)
	if where != null:
		parts.append(where.team_name)
	if match_line != null:
		return " · ".join(parts)
	var contract := hero.contract_for_season(League.signing_start())
	if contract != null:
		var left := contract.final_season() - League.signing_start() + 1
		parts.append("%s a season, %s left" % [UIStyle.money(contract.salary), RosterScreen._seasons(left)])
	elif hero.contract != null:
		parts.append("Contract ending")
	return " · ".join(parts)


func _stats() -> Control:
	var v := UIStyle.vbox(0)
	v.add_child(UIStyle.section_header("Stats", "Growth potential"))
	v.add_child(RosterScreen._gap(12))
	for stat in Hero.Stat.values():
		var row := UIStyle.vbox(6)
		var line := UIStyle.hbox(8)
		line.add_child(UIStyle.label(Hero.stat_name(stat), 17))
		line.add_child(UIStyle.label(str(hero.get_stat(stat)), 17, UIStyle.TEXT, 700))
		line.add_child(UIStyle.spacer())
		line.add_child(UIStyle.stars(hero.get_potential(stat), 17))
		row.add_child(line)
		row.add_child(UIStyle.thin_bar(hero.get_stat(stat) / UIStyle.STAT_BAR_MAX, UIStyle.PLAYER, 5))
		v.add_child(StatTip.wrap(row, stat, hero.get_stat(stat)))
		v.add_child(RosterScreen._gap(14))
	return UIStyle.panel(v, 20, UIStyle.PANEL_RAISED)


func _match_stats() -> Control:
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.section_header("This match"))
	for entry in [["Damage dealt", match_line.damage_dealt], ["Damage taken", match_line.damage_taken],
			["Poise breaks", match_line.poise_breaks]]:
		var text := UIStyle.vbox(0)
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_child(UIStyle.label(UIStyle.thousands(entry[1]), 40, UIStyle.TEXT, 700))
		text.add_child(UIStyle.label(entry[0], 17, UIStyle.MUTED))
		var tile := UIStyle.panel(text, 20)
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(tile)
	return UIStyle.panel(v, 20, UIStyle.PANEL_RAISED)


func _moves() -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.section_header("Moveset"))
	v.add_child(RosterScreen._gap(2))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info))
	return UIStyle.panel(v, 20, UIStyle.PANEL_RAISED)
