class_name OffseasonScreen
extends Control

## The offseason, between the end-of-season screen and the next season. A
## step bar across the top (Contracts, Draft, Free agency; League
## .offseason_steps skips the ones that don't apply) and the current step:
##   Contracts     the player's heroes whose deals end this season: extend
##                 them, or they leave for free agency when the step ends.
##                 AI teams make their own decisions then.
##   Draft         DraftScreen: pick a prospect (or pass) when on the clock.
##   Free agency   (M5 chunk 4)
## After the last step the next season starts.

const HUB_SCENE := "res://scenes/season_hub.tscn"
const MARGIN := 36.0
const SIDE_WIDTH := 560.0
const ROW_HEIGHT := 88.0

const STEP_NAMES := {
	League.OffseasonStep.CONTRACTS: "Contracts",
	League.OffseasonStep.DRAFT: "Draft",
	League.OffseasonStep.FREE_AGENCY: "Free agency",
}

var _team: Team
## The player's heroes whose contracts end this season without an extension,
## as of opening the screen. Kept for the whole step so heroes extended here
## stay on the list.
var _expiring: Array[Hero] = []
var _body: Control
var _draft_screen: DraftScreen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	_team = League.player_team()
	# Heroes already extended during the season aren't expiring. Ones extended
	# on this screen stay on the list (it's only made once).
	_expiring = ContractRules.expiring_heroes(_team, League.season)

	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN))
	add_child(margin)
	_body = UIStyle.vbox(18)
	margin.add_child(_body)
	_build()


func _build() -> void:
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_header())
	var content: Control
	_draft_screen = null
	match League.offseason_step:
		League.OffseasonStep.CONTRACTS:
			content = _contracts_step()
		League.OffseasonStep.DRAFT:
			# The draft has its own Continue button, to leave it more room.
			_draft_screen = DraftScreen.new()
			_draft_screen.continue_text = _continue_text()
			_draft_screen.continue_pressed.connect(_continue)
			content = _draft_screen
		_:
			content = _placeholder_step()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(content)
	if _draft_screen == null:
		_body.add_child(_footer())


# ----- header -----

func _header() -> Control:
	var h := UIStyle.hbox(18)
	h.add_child(UIStyle.label("OFFSEASON", 32, UIStyle.TEXT, 700))
	h.add_child(UIStyle.spacer())
	var steps := League.offseason_steps()
	var current := steps.find(League.offseason_step)
	for i in steps.size():
		h.add_child(_step_pill(i + 1, STEP_NAMES[steps[i]], i < current, i == current))
	return h


## "1  Contracts": orange for the current step, a tick for finished ones.
static func _step_pill(number: int, step_name: String, done: bool, current: bool) -> Control:
	var h := UIStyle.hbox(10)
	var color := UIStyle.PLAYER if current else (UIStyle.WIN if done else UIStyle.MUTED)
	var badge := UIStyle.label("✓" if done else str(number), 16, UIStyle.DARK_TEXT if current else color, 700)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(26, 26)
	var circle := PanelContainer.new()
	circle.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PLAYER if current else Color(0, 0, 0, 0), 13, color, 0 if current else 2))
	circle.add_child(badge)
	h.add_child(circle)
	var label := UIStyle.label(step_name, 18, UIStyle.TEXT if current else color, 700 if current else 400)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(label)
	var p := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if current else UIStyle.PANEL, 22, UIStyle.PLAYER.darkened(0.2) if current else UIStyle.BORDER, 1)
	s.content_margin_left = 10
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	return p


# ----- contracts -----

func _contracts_step() -> Control:
	var h := UIStyle.hbox(20)
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.section_header("Expiring contracts", "End of Season %d" % League.season))
	if _expiring.is_empty():
		v.add_child(UIStyle.label("No contracts end this season.", 18, UIStyle.MUTED))
	for hero in _expiring:
		v.add_child(_expiring_row(hero))
	var main := UIStyle.panel(v, 22)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(main)
	var side := _next_season_panel()
	side.custom_minimum_size.x = SIDE_WIDTH
	h.add_child(side)
	return h


func _expiring_row(hero: Hero) -> Control:
	var extended := hero.next_contract != null
	var h := UIStyle.hbox(16)
	h.add_child(UIStyle.portrait(hero, 60))
	var who := UIStyle.vbox(2)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UIStyle.label(hero.hero_name, 21, UIStyle.TEXT, 700))
	who.add_child(UIStyle.label("Lv %d · %s · %s now" % [hero.level, Hero.power_type_name(hero.power_type), UIStyle.money(hero.contract.salary)], 15, UIStyle.MUTED))
	h.add_child(who)
	var status := UIStyle.vbox(2)
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	var top: Label
	var bottom: Label
	if extended:
		top = UIStyle.label("Extended", 17, UIStyle.WIN, 700)
		bottom = UIStyle.label("%s × %s" % [UIStyle.money(hero.next_contract.salary), RosterScreen._seasons(hero.next_contract.length)], 15, UIStyle.TEXT.darkened(0.1))
	else:
		top = UIStyle.label("Leaving", 17, UIStyle.LOSS, 700)
		bottom = UIStyle.label("Becomes a free agent", 15, UIStyle.MUTED)
	for label in [top, bottom]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status.add_child(label)
	h.add_child(status)
	var extend := UIStyle.primary_button("Extend", 18)
	extend.custom_minimum_size = Vector2(130, 50)
	extend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	extend.disabled = extended
	extend.pressed.connect(func() -> void:
		var dialog := ExtendContractDialog.create(hero)
		dialog.finished.connect(func(done: bool) -> void:
			if done:
				_build(), CONNECT_DEFERRED)
		add_child(dialog))
	h.add_child(extend)
	var p := PanelContainer.new()
	p.custom_minimum_size.y = ROW_HEIGHT
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.set_content_margin_all(12)
	s.content_margin_right = 16
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	return p


## Who's under contract next season, and the payroll then.
func _next_season_panel() -> Control:
	var v := UIStyle.vbox(12)
	var next_season := League.season + 1
	var staying: Array[Hero] = []
	for hero in _team.roster:
		if hero.contract_for_season(next_season) != null:
			staying.append(hero)
	v.add_child(UIStyle.section_header("Season %d" % next_season, "%d / %d heroes" % [staying.size(), Team.MAX_ROSTER]))
	var cap := LeagueTier.payroll_cap(League.next_season_tier())
	var payroll := ContractRules.payroll_in_season(_team, next_season)
	var payroll_row := UIStyle.hbox(8)
	payroll_row.add_child(UIStyle.label("Payroll", 17, UIStyle.TEXT.darkened(0.05)))
	payroll_row.add_child(UIStyle.spacer())
	payroll_row.add_child(UIStyle.label("%s of %s" % [UIStyle.money(payroll), UIStyle.money(cap)], 17, UIStyle.TEXT, 700))
	v.add_child(payroll_row)
	v.add_child(UIStyle.thin_bar(float(payroll) / cap, UIStyle.PLAYER, 8))
	v.add_child(RosterScreen._gap(4))
	for hero in staying:
		var row := UIStyle.hbox(12)
		row.add_child(UIStyle.portrait(hero, 40))
		var name := UIStyle.label(hero.hero_name, 18, UIStyle.TEXT, 600)
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var salary := UIStyle.label(UIStyle.money(hero.contract_for_season(next_season).salary), 17, UIStyle.TEXT.darkened(0.05))
		salary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(salary)
		v.add_child(row)
	var short := LeagueTier.fight_size(League.next_season_tier()) - staying.size()
	if short > 0:
		var note := UIStyle.label("%d hero%s short of a full team. Level-matched heroes join so you can field one." % [short, "" if short == 1 else "es"], 15, UIStyle.PLAYER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(note)
	return UIStyle.panel(v, 22)


# ----- later steps -----

func _placeholder_step() -> Control:
	var v := UIStyle.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UIStyle.label(STEP_NAMES[League.offseason_step], 30, UIStyle.TEXT, 700)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var text := UIStyle.label("Coming in the next update.", 18, UIStyle.MUTED)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(text)
	return UIStyle.panel(v, 30)


# ----- footer -----

func _footer() -> Control:
	var h := UIStyle.hbox(16)
	h.add_child(UIStyle.spacer())
	if League.offseason_step == League.OffseasonStep.CONTRACTS:
		var leaving := ContractRules.expiring_heroes(_team, League.season).size()
		if leaving > 0:
			var note := UIStyle.label("%d hero%s leave%s when you continue" % [leaving, "" if leaving == 1 else "es", "s" if leaving == 1 else ""], 17, UIStyle.LOSS)
			note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(note)
	var go := UIStyle.primary_button(_continue_text(), 24)
	go.custom_minimum_size = Vector2(340, 66)
	go.pressed.connect(_continue)
	h.add_child(go)
	return h


## "CONTINUE TO DRAFT", or "START SEASON 2" on the last step.
func _continue_text() -> String:
	var steps := League.offseason_steps()
	var next := steps.find(League.offseason_step) + 1
	if next < steps.size():
		return "CONTINUE TO %s" % STEP_NAMES[steps[next]].to_upper()
	return "START SEASON %d" % (League.season + 1)


func _continue() -> void:
	if League.finish_offseason_step():
		_build()
		return
	League.start_next_season()
	SeasonHub.start_tab = NavBar.Tab.NEXT_MATCH
	get_tree().change_scene_to_file(HUB_SCENE)
