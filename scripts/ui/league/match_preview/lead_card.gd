class_name LeadCard
extends PanelContainer

## A match preview side's lead (mockup "Match preview: option B"): name,
## archetype and stars, the lead's attacks one per row with their power and
## rank, then at the bottom the Specials the side brings: the lead's super,
## each support's assist, and Support 1's reaction. The player's card has a
## ⇅ button to change the lead.

signal swap_pressed(button: Button)

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/match_preview/lead_card.tscn"
const SPECIALS_COLUMNS := 3
const SPECIAL_MIN_HEIGHT := 96.0
const SUPER_BG := Color("2b2516")


static func create(hero: Hero, is_player: bool, supports: Array[Hero] = []) -> LeadCard:
	var card := (load(SCENE) as PackedScene).instantiate() as LeadCard
	card.setup(hero, is_player, supports)
	return card


func _ready() -> void:
	%Swap.pressed.connect(func() -> void: swap_pressed.emit(%Swap))


## `supports` is the rest of the lineup, Support 1 first.
func setup(hero: Hero, is_player: bool, _supports: Array[Hero] = []) -> void:
	(%Name as Label).text = hero.hero_name
	var injured := %Injured as Control
	injured.visible = League.is_injured(hero)
	if injured.visible:
		injured.tooltip_text = "Injured (%s): has to play, so fights at %d%% health and damage" % [League.injury_text(hero).to_lower(), roundi(League.INJURY_MULTIPLIER * 100)]
	var archetype := %ArchetypePill as Pill
	archetype.text = hero.type_text()
	archetype.color = UIStyle.ARCHETYPE_COLORS[hero.archetype]
	var stars := %Stars as Label
	stars.text = UIStyle.star_text(hero.stars)
	var level := stars.get_parent().get_node_or_null("Level") as Label
	if level == null:
		level = UIStyle.label("", 16, UIStyle.TEXT, 700)
		level.name = "Level"
		level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stars.get_parent().add_child(level)
		stars.get_parent().move_child(level, stars.get_index())
	level.text = "Lv %d" % hero.level
	(%Swap as Control).visible = is_player
	var moves := %Moves as VBoxContainer
	moves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for child in moves.get_children():
		child.queue_free()

	moves.add_child(UIStyle.heading("ATTACKS"))
	var specials: Array[Control] = []
	# The lead's own super, assist and reaction (the supports' show on their
	# bench rows).
	for info in MoveInfo.moveset(hero):
		if info.kind == MoveInfo.Kind.ATTACK:
			moves.add_child(PreviewMove.attack(info))
		elif info.kind == MoveInfo.Kind.SUPER:
			specials.append(PreviewMove.special(info, info.short_power(), "Full meter"))
		else:
			specials.append(PreviewMove.special(info, info.short_power(), "%s cooldown" % RankUpDialog.seconds(info.cooldown) if info.cooldown > 0.0 else ""))
	# The specials sit at the bottom, so both sides line up whatever their
	# number of attacks.
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	moves.add_child(filler)
	moves.add_child(UIStyle.heading("SPECIALS"))
	var grid := GridContainer.new()
	grid.columns = SPECIALS_COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for special in specials:
		grid.add_child(special)
	moves.add_child(grid)


## One move on the card. Hovering shows its description and power
## (MoveTooltip).
class PreviewMove extends PanelContainer:
	var info: MoveInfo

	## An attack on one line: name, roles, power, and its rank badge on the
	## right.
	static func attack(info_: MoveInfo) -> PreviewMove:
		var row := PreviewMove.new()
		row.info = info_
		row._style(UIStyle.PANEL_RAISED, UIStyle.BORDER, 8, 14, 6)
		var h := UIStyle.hbox(12)
		var name := UIStyle.label(info_.move_name, 16, UIStyle.TEXT, 600)
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(name)
		var roles := UIStyle.label(info_.subline, 12, UIStyle.MUTED)
		roles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		roles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		roles.clip_text = true
		h.add_child(roles)
		var power := UIStyle.label(info_.short_power(), 13, UIStyle.TEXT.darkened(0.2))
		power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(power)
		h.add_child(_badge_box(info_.rank))
		row.add_child(h)
		UIStyle.ignore_mouse(h)
		return row

	## The super, an assist or a reaction: its tag and rank badge, its name,
	## its power, and `footer` (the super's cost, or who it's from).
	static func special(info_: MoveInfo, power: String, footer: String) -> PreviewMove:
		var row := PreviewMove.new()
		row.info = info_
		var is_super := info_.kind == MoveInfo.Kind.SUPER
		row._style(SUPER_BG if is_super else UIStyle.PANEL_RAISED, UIStyle.GOLD if is_super else UIStyle.BORDER, 10, 16, 14)
		row.custom_minimum_size.y = SPECIAL_MIN_HEIGHT
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UIStyle.vbox(6)
		var top := UIStyle.hbox(6)
		top.add_child(UIStyle.pill(info_.tag(), info_.tag_color(), true, 10))
		top.add_child(UIStyle.spacer())
		# Assists' and reactions' mastery shows in the tooltip.
		if is_super:
			top.add_child(UIStyle.rank_badge(info_.rank, 11))
		v.add_child(top)
		var name := UIStyle.label(info_.move_name, 18, UIStyle.TEXT, 700)
		name.clip_text = true
		v.add_child(name)
		var power_label := UIStyle.label(power, 13, UIStyle.TEXT.darkened(0.2))
		power_label.clip_text = true
		v.add_child(power_label)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		v.add_child(UIStyle.label(footer, 12, UIStyle.MUTED))
		row.add_child(v)
		UIStyle.ignore_mouse(v)
		return row

	static func _badge_box(rank: int) -> Control:
		var box := HBoxContainer.new()
		box.custom_minimum_size.x = 40
		box.alignment = BoxContainer.ALIGNMENT_END
		var badge := UIStyle.rank_badge(rank, 11)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(badge)
		return box

	func _style(color: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> void:
		var s := UIStyle.box(color, radius, border, 1)
		s.content_margin_left = pad_x
		s.content_margin_right = pad_x
		s.content_margin_top = pad_y
		s.content_margin_bottom = pad_y
		add_theme_stylebox_override("panel", s)
		tooltip_text = info.move_name

	func _make_custom_tooltip(_for_text: String) -> Object:
		return MoveTooltip.create(info)
