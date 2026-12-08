class_name TradeOfferDialog
extends Control

## Shown over the hub when an AI team offers the player a trade
## (League.trade_offer): what they'd give and what they want, with Accept
## and Decline. Reuses the Trade screen's deal rows.

signal answered(accepted: bool)

const PANEL_WIDTH := 900.0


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
	center.add_child(_panel())


func _panel() -> Control:
	var offer := League.trade_offer
	var team: Team = offer["team"]
	var player := League.player_team()
	var v := UIStyle.vbox(18)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(20)
	top.add_child(TeamBadge.create(team, 76, UIStyle.OPPONENT))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label("TRADE OFFER", 14, UIStyle.OPPONENT, 800))
	title.add_child(UIStyle.label("The %s want to make a deal" % team.team_name, 30, UIStyle.TEXT, 700))
	title.add_child(UIStyle.label(TradeScreen._team_subtitle(team), 16, UIStyle.MUTED))
	top.add_child(title)
	v.add_child(top)

	v.add_child(_side("They give", offer["give_heroes"], offer["give_picks"], team, false))
	v.add_child(_side("They want", offer["get_heroes"], offer["get_picks"], player, true))

	var buttons := UIStyle.hbox(14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var decline := UIStyle.secondary_button("Decline", 20)
	decline.custom_minimum_size = Vector2(150, 60)
	decline.pressed.connect(func() -> void:
		League.decline_trade_offer()
		_close(false))
	buttons.add_child(decline)
	var accept := UIStyle.primary_button("ACCEPT TRADE", 22)
	accept.custom_minimum_size = Vector2(240, 60)
	accept.pressed.connect(func() -> void: _close(League.accept_trade_offer()))
	buttons.add_child(accept)
	v.add_child(buttons)

	var panel := UIStyle.panel(v, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.OPPONENT.darkened(0.2)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	return panel


## "THEY GIVE   Total value ◆ 2½" and a row per hero and pick.
func _side(title: String, heroes: Array, picks: Array, owner: Team, mine: bool) -> Control:
	var v := UIStyle.vbox(8)
	var typed_heroes: Array[Hero] = []
	typed_heroes.assign(heroes)
	var typed_picks: Array[DraftPick] = []
	typed_picks.assign(picks)
	v.add_child(TradeScreen._deal_header(title, UIStyle.PLAYER if mine else UIStyle.OPPONENT,
		League.trade_side_gems(typed_heroes, typed_picks), TradeScreen._any_projection(typed_picks)))
	for hero: Hero in typed_heroes:
		var contract := hero.contract_for_season(League.signing_start())
		var sub := "Lv %d · %s · %s" % [hero.level, Hero.power_type_name(hero.power_type),
			UIStyle.money(contract.salary) if contract != null else "expiring"]
		var row := TradeScreen._deal_row(UIStyle.portrait(hero, 34), hero.hero_name, sub, ValueGems.text(League.hero_gems(hero)), mine)
		var info := UIStyle.secondary_button("ⓘ", 18)
		info.custom_minimum_size = Vector2(36, 36)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.tooltip_text = "Stats and moves"
		info.pressed.connect(func() -> void: HeroInfoDialog.open(get_tree(), hero, owner))
		(row.get_child(0) as HBoxContainer).add_child(info)
		v.add_child(row)
	for pick: DraftPick in typed_picks:
		v.add_child(TradeScreen._pick_deal_row(pick, owner, mine))
	return v


func _close(accepted: bool) -> void:
	answered.emit(accepted)
	queue_free()
