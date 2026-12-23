class_name ResultsScreen
extends Control

## The post-match results: Victory or Defeat with the round score, the EXP
## each of the player's heroes earned on the left, and the box score for
## both teams with the MVP on the right. Continue steps the box score on to
## the mastery the player's heroes' moves earned, then the match pay, then
## leaves. On the way out of the mastery step, each hero whose mastery went
## up gets the Mastery Up dialog, then each who levelled up the Level Up
## dialog (with an attack to pick at a teaching level).

signal continue_pressed
signal standings_pressed

const MARGIN := 36.0
const EXP_WIDTH := 500.0

## Box score columns after the hero name: header and width.
const COLUMNS := [["Dmg dealt", 150.0], ["Dmg taken", 150.0], ["Healing", 130.0], ["Best combo", 140.0],
	["Knockouts", 118.0], ["Flawless", 100.0]]
## Match pay columns after what it's for.
const PAY_COLUMNS := [["Count", 150.0], ["Each", 150.0], ["Earned", 150.0]]

## The panels Continue steps through, in order.
enum Step { BOX_SCORE, MASTERY, PAY }

var match_: LeagueMatch
var player: Team
var opponent: Team

var _dialog_layer: Control
var _body: HBoxContainer
## The panel under the header: the box score, then mastery, then the match pay.
var _detail: Control
var _standings_button: Button
## The steps this match has (Step), and which one is showing.
var _steps: Array[Step] = []
var _step_index := 0
## The Mastery Up and Level Up dialogs still to show: callables that make
## the next one, or return null to skip it (an attack pick rolls its choices
## when it opens).
var _popup_queue: Array[Callable] = []
var _popups_shown := false
## Where to go once the pop-ups are done, if View standings opened them.
var _after_popups: Signal


static func create(match__: LeagueMatch) -> ResultsScreen:
	var screen := ResultsScreen.new()
	screen.match_ = match__
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	player = League.player_team()
	opponent = match_.opponent_of(player)
	_steps = [Step.BOX_SCORE]
	if not _player_mastery().is_empty():
		_steps.append(Step.MASTERY)
	if not League.earnings_for(match_).is_empty():
		_steps.append(Step.PAY)

	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN))
	add_child(margin)

	var column := UIStyle.vbox(20)
	margin.add_child(column)
	column.add_child(_header())
	_body = UIStyle.hbox(20)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_exp_panel())
	_detail = _box_score_panel()
	_body.add_child(_detail)
	column.add_child(_body)
	column.add_child(_buttons())

	_dialog_layer = Control.new()
	_dialog_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dialog_layer)


func _won() -> bool:
	return match_.winner() == player


# ----- header -----

func _header() -> Control:
	var h := UIStyle.hbox(20)
	h.custom_minimum_size.y = 128
	h.add_child(_team_title(player, true))
	var middle := UIStyle.vbox(0)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIStyle.label("VICTORY" if _won() else "DEFEAT", 84, UIStyle.PLAYER if _won() else UIStyle.LOSS, 700, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(title)
	var score := UIStyle.hbox(14)
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	score.add_child(UIStyle.label(str(match_.rounds_won_by(player)), 30, UIStyle.PLAYER, 700))
	var rounds := UIStyle.label("rounds", 18, UIStyle.MUTED)
	rounds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score.add_child(rounds)
	score.add_child(UIStyle.label(str(match_.rounds_won_by(opponent)), 30, UIStyle.OPPONENT, 700))
	middle.add_child(score)
	h.add_child(middle)
	h.add_child(_team_title(opponent, false))
	var panel := UIStyle.panel(h, 28)
	if not _won():
		(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UIStyle.LOSS.darkened(0.55)
	return panel


func _team_title(team: Team, left: bool) -> Control:
	var h := UIStyle.hbox(18)
	h.custom_minimum_size.x = 520
	h.alignment = BoxContainer.ALIGNMENT_BEGIN if left else BoxContainer.ALIGNMENT_END
	var badge := TeamBadge.create(team, 88)
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var name := UIStyle.label(team.team_name, 32, UIStyle.TEXT, 700)
	var row := League.standings().row_for(team)
	var record := UIStyle.label("%d–%d" % [row.wins, row.losses], 23, UIStyle.TEXT.darkened(0.1), 700)
	if not left:
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(name)
	v.add_child(record)
	if left:
		h.add_child(badge)
		h.add_child(v)
	else:
		h.add_child(v)
		h.add_child(badge)
	return h


# ----- box score -----

func _box_score_panel() -> Control:
	var v := UIStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIStyle.section_header("Box score"))
	v.add_child(RosterScreen._gap(26))
	_add_team_section(v, player, UIStyle.PLAYER)
	v.add_child(RosterScreen._gap(16))
	_add_team_section(v, opponent, UIStyle.OPPONENT)
	var panel := UIStyle.panel(v, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _add_team_section(v: VBoxContainer, team: Team, color: Color) -> void:
	var box := match_.box_score
	_add_table_head(v, team, color, COLUMNS)
	var totals := [0, 0, 0, 0, 0, 0]
	for line in box.lines_for(team):
		var is_mvp := line.hero == box.mvp
		v.add_child(_hero_row(line, is_mvp))
		v.add_child(RosterScreen._rule())
		totals[0] += line.damage_dealt
		totals[1] += line.damage_taken
		totals[2] += line.healing
		totals[3] = maxi(totals[3], line.best_combo)
		totals[4] += line.knockouts
		totals[5] += line.flawless
	var total_row := UIStyle.hbox(0)
	total_row.custom_minimum_size.y = 38
	var label := UIStyle.label("Team total", 16, UIStyle.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_row.add_child(_padded(label))
	var values := [UIStyle.thousands(totals[0]), UIStyle.thousands(totals[1]),
		UIStyle.thousands(totals[2]) if totals[2] > 0 else "—", _combo(totals[3]),
		_count(totals[4]), _count(totals[5])]
	for i in COLUMNS.size():
		total_row.add_child(_cell(values[i], COLUMNS[i][1], 16, UIStyle.MUTED, 400))
	for child in total_row.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(total_row)


## A table's header row and the line under it: the team, then `columns`
## ([text, width]).
func _add_table_head(v: VBoxContainer, team: Team, color: Color, columns: Array) -> void:
	var head := UIStyle.hbox(0)
	var team_label := UIStyle.label(team.team_name, 17, color, 700)
	team_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(team_label)
	for column in columns:
		var l := UIStyle.label(column[0], 14, UIStyle.MUTED)
		l.custom_minimum_size.x = column[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		head.add_child(l)
	v.add_child(head)
	var line_rect := ColorRect.new()
	line_rect.color = color
	line_rect.custom_minimum_size.y = 2
	v.add_child(line_rect)


func _hero_row(line: BoxScore.Line, is_mvp: bool) -> Control:
	var h := UIStyle.hbox(0)
	# Four heroes a side (the Pro League) just fit the screen.
	h.custom_minimum_size.y = 50
	var name_box := UIStyle.hbox(10)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var portrait := UIStyle.portrait(line.hero, 36)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_box.add_child(portrait)
	# Name and MVP on top, power type (and any injury) underneath, so a long
	# injury note doesn't push into the number columns.
	var text := UIStyle.vbox(2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIStyle.hbox(8)
	top.add_child(UIStyle.label(line.hero.hero_name, 19, UIStyle.TEXT, 600))
	if is_mvp:
		var mvp := UIStyle.pill("★ MVP", UIStyle.GOLD, true, 12)
		mvp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(mvp)
	text.add_child(top)
	var sub := UIStyle.hbox(8)
	sub.add_child(UIStyle.label(line.hero.type_text(), 14, UIStyle.MUTED))
	if League.is_injured(line.hero):
		sub.add_child(UIStyle.label("Injured · " + League.injury_text(line.hero).to_lower(), 14, UIStyle.LOSS, 700))
	text.add_child(sub)
	name_box.add_child(text)
	h.add_child(_padded(name_box))
	var weight := 700 if is_mvp else 400
	var values := [UIStyle.thousands(line.damage_dealt), UIStyle.thousands(line.damage_taken),
		UIStyle.thousands(line.healing) if line.healing > 0 else "—", _combo(line.best_combo),
		_count(line.knockouts), _count(line.flawless)]
	for i in COLUMNS.size():
		h.add_child(_cell(values[i], COLUMNS[i][1], 19, UIStyle.TEXT, weight))
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not is_mvp:
		return h
	var highlight := PanelContainer.new()
	highlight.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.GOLD.darkened(0.82), 0, UIStyle.GOLD, 0))
	highlight.add_child(h)
	return highlight


static func _count(n: int) -> String:
	return str(n) if n > 0 else "—"


func _cell(text: String, width: float, size: int, color: Color, weight: int) -> Label:
	var l := UIStyle.label(text, size, color, weight)
	l.custom_minimum_size.x = width
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


static func _padded(content: Control) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(content)
	return m


static func _combo(hits: int) -> String:
	return "—" if hits <= 0 else "%d hit%s" % [hits, "" if hits == 1 else "s"]


# ----- match pay -----

## What the player's team earned, as a table like the box score's.
func _pay_panel() -> Control:
	var v := UIStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIStyle.section_header("Match pay"))
	v.add_child(RosterScreen._gap(26))
	_add_table_head(v, player, UIStyle.PLAYER, PAY_COLUMNS)
	var lines := League.earnings_for(match_)
	for line in lines:
		v.add_child(_pay_row(line.label, [str(line.count), UIStyle.money(line.each),
			UIStyle.money(line.amount())], UIStyle.TEXT, 400))
		v.add_child(RosterScreen._rule())
	var total := PanelContainer.new()
	total.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.GOLD.darkened(0.82), 0, UIStyle.GOLD, 0))
	total.add_child(_pay_row("Total", ["", "", UIStyle.money(Finances.total_pay(lines))], UIStyle.GOLD, 700))
	v.add_child(total)
	var panel := UIStyle.panel(v, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _pay_row(text: String, values: Array, color: Color, weight: int) -> Control:
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = 50
	h.add_child(_padded(UIStyle.label(text, 19, color, maxi(weight, 600))))
	for i in PAY_COLUMNS.size():
		h.add_child(_cell(values[i], PAY_COLUMNS[i][1], 19, color, weight))
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## Swaps the panel for the next step's.
func _next_step() -> void:
	_step_index += 1
	_body.remove_child(_detail)
	_detail.queue_free()
	_detail = _pay_panel() if _steps[_step_index] == Step.PAY else _mastery_panel()
	_body.add_child(_detail)
	_standings_button.visible = _on_last_step()


func _on_last_step() -> bool:
	return _step_index >= _steps.size() - 1


# ----- mastery -----

## The player's heroes' mastery awards (MasteryRules.Award).
func _player_mastery() -> Array:
	return match_.mastery_awards.filter(func(a: MasteryRules.Award) -> bool: return League.team_of(a.hero) == player)


## What each of the player's heroes' moves earned: two heroes a row, a
## table each like the box score's.
func _mastery_panel() -> Control:
	var v := UIStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIStyle.section_header("Mastery gained"))
	v.add_child(RosterScreen._gap(26))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 24)
	var heroes: Array[Hero] = []
	for award in _player_mastery():
		if not heroes.has(award.hero):
			heroes.append(award.hero)
	for hero in heroes:
		grid.add_child(_mastery_table(hero))
	v.add_child(grid)
	var panel := UIStyle.panel(v, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _mastery_table(hero: Hero) -> Control:
	var v := UIStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UIStyle.hbox(10)
	head.add_child(UIStyle.portrait(hero, 30))
	var name := UIStyle.label(hero.hero_name, 17, UIStyle.PLAYER, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(name)
	var type := UIStyle.label(hero.type_text(), 13, UIStyle.MUTED)
	type.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(type)
	head.add_child(UIStyle.spacer())
	var gained := UIStyle.label("Gained", 13, UIStyle.MUTED)
	gained.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(gained)
	v.add_child(head)
	v.add_child(RosterScreen._gap(6))
	var line_rect := ColorRect.new()
	line_rect.color = UIStyle.PLAYER
	line_rect.custom_minimum_size.y = 2
	v.add_child(line_rect)
	for award in MasteryRules.awards_for(match_, hero):
		v.add_child(_mastery_row(award))
		v.add_child(RosterScreen._rule())
	return v


func _mastery_row(award: MasteryRules.Award) -> Control:
	var hero := award.hero
	# Points past the league's cap are banked toward the next rank, so the
	# bar and count keep going until the move's own top rank.
	var cap := hero.max_rank_for(award.key)
	var maxed := award.rank_after >= cap
	var h := UIStyle.hbox(14)
	h.custom_minimum_size.y = 44
	var name := UIStyle.label(hero.move_name_for(award.key), 17)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_padded(name))
	var rank_box := CenterContainer.new()
	rank_box.custom_minimum_size.x = 44
	rank_box.add_child(UIStyle.rank_badge(award.rank_after, 13, false, award.ranked_up()))
	h.add_child(rank_box)
	var bar := MasteryBar.new()
	if award.ranked_up() or maxed:
		bar.before = Mastery.progress(award.points_before, award.rank_before, cap) if award.ranked_up() else 1.0
		bar.after = 1.0
	else:
		bar.before = Mastery.progress(award.points_before, award.rank_after, cap)
		bar.after = Mastery.progress(award.points_after(), award.rank_after, cap)
	bar.custom_minimum_size = Vector2(140, 8)
	h.add_child(bar)
	var points := "Max" if maxed else "%d / %d" % [award.points_after(), Mastery.points_for_next(award.rank_after)]
	h.add_child(_cell(points, 90, 15, UIStyle.MUTED, 400))
	h.add_child(_cell("+%d" % award.gained, 54, 18, UIStyle.GOLD if award.ranked_up() else UIStyle.EXP, 700))
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## A move's progress to its next rank: what it had before in dark teal,
## what this match added in teal.
class MasteryBar extends Control:
	var before := 0.0
	var after := 0.0
	var before_color := UIStyle.EXP.darkened(0.5)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UIStyle.BG)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(after, 0.0, 1.0), size.y)), UIStyle.EXP)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(before, 0.0, 1.0), size.y)), before_color)


# ----- buttons and rank-ups -----

func _buttons() -> Control:
	var h := UIStyle.hbox(16)
	h.alignment = BoxContainer.ALIGNMENT_END
	# Only on the last step, so it doesn't skip the match pay.
	_standings_button = UIStyle.secondary_button("View standings", 19)
	_standings_button.custom_minimum_size = Vector2(190, 64)
	_standings_button.visible = _steps.size() == 1
	_standings_button.pressed.connect(_leave.bind(standings_pressed))
	h.add_child(_standings_button)
	var go := UIStyle.primary_button("CONTINUE", 26)
	go.custom_minimum_size = Vector2(220, 64)
	go.pressed.connect(_continue)
	h.add_child(go)
	return h


## Box score, then mastery, then match pay, then out. Leaving the mastery
## step (or the box score, if there's none) shows the pop-ups first.
func _continue() -> void:
	if _dialog_open():
		return
	var popup_step := Step.MASTERY if _steps.has(Step.MASTERY) else Step.BOX_SCORE
	if _steps[_step_index] == popup_step and _queue_popups():
		_next_popup()
		return
	if not _on_last_step():
		_next_step()
	else:
		_leave(continue_pressed)


## Queues the pop-ups (once): for each hero in roster order, Mastery Up,
## then Level Up, then one attack pick each for any still pending. True if
## there are any.
func _queue_popups() -> bool:
	if _popups_shown:
		return not _popup_queue.is_empty()
	_popups_shown = true
	for hero in player.roster:
		var ups := MasteryRules.awards_for(match_, hero).filter(func(a: MasteryRules.Award) -> bool: return a.ranked_up())
		if not ups.is_empty():
			_popup_queue.append(func() -> Control: return RankUpDialog.create(hero, ups))
		var award := LevelRules.award_for(match_, hero)
		var levels := award.level_after - award.level_before if award != null else 0
		for i in hero.pending_attack_picks:
			var gained := levels if i == 0 else 0
			_popup_queue.append(func() -> Control:
				var choices := MoveRules.attack_choices(hero.archetype, hero.moves, League.rng, LevelRules.CHOICES)
				if choices.is_empty():
					# Nothing left of their archetype's to learn.
					hero.pending_attack_picks = 0
					return LevelUpDialog.create(hero, gained) if gained > 0 else null
				return LevelUpDialog.create(hero, gained, choices))
		if levels > 0 and hero.pending_attack_picks == 0:
			_popup_queue.append(func() -> Control: return LevelUpDialog.create(hero, levels))
	return not _popup_queue.is_empty()


## The next pop-up; after the last, Continue's next step.
func _next_popup() -> void:
	if _dialog_open():
		return
	if _popup_queue.is_empty():
		if not _after_popups.is_null():
			_after_popups.emit()
		else:
			_continue()
		return
	var dialog: Control = _popup_queue.pop_front().call()
	if dialog == null:
		_next_popup()
		return
	dialog.finished.connect(_next_popup, CONNECT_DEFERRED)
	_dialog_layer.add_child(dialog)


# ----- EXP -----

## Each of the player's heroes' EXP from the match, in roster order.
func _exp_panel() -> Control:
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.section_header("EXP gained"))
	v.add_child(RosterScreen._gap(4))
	for hero in player.roster:
		var award := LevelRules.award_for(match_, hero)
		if award != null:
			v.add_child(_exp_card(award))
	var panel := UIStyle.panel(v, 22)
	panel.custom_minimum_size.x = EXP_WIDTH
	return panel


func _exp_card(award: LevelRules.Award) -> Control:
	var hero := award.hero
	var leveled := award.leveled_up()
	var h := UIStyle.hbox(14)
	h.add_child(UIStyle.portrait(hero, 52))
	var v := UIStyle.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIStyle.hbox(8)
	top.add_child(UIStyle.label(hero.hero_name, 17, UIStyle.TEXT, 700))
	var lv := UIStyle.label("Lv %d" % award.level_after, 14, UIStyle.GOLD if leveled else UIStyle.MUTED, 800 if leveled else 400)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lv)
	top.add_child(UIStyle.spacer())
	var maxed := award.level_after >= League.level_cap() and not leveled
	top.add_child(UIStyle.label("Max level" if maxed else "+%d EXP" % award.xp, 16, UIStyle.MUTED if maxed else UIStyle.EXP, 700))
	v.add_child(top)
	var bar := MasteryBar.new()
	bar.before_color = UIStyle.PLAYER
	if leveled:
		bar.before = 0.0
	else:
		bar.before = LevelRules.progress(award.xp_before, award.level_after)
	bar.after = 1.0 if maxed else LevelRules.progress(hero.xp, award.level_after)
	bar.custom_minimum_size = Vector2(0, 8)
	v.add_child(bar)
	if leveled:
		var pills := UIStyle.hbox(6)
		pills.add_child(UIStyle.pill("LEVEL UP", UIStyle.GOLD, true, 11))
		if LevelRules.attacks_taught(award.level_before, award.level_after) > 0 and hero.pending_attack_picks > 0:
			pills.add_child(UIStyle.pill("NEW ATTACK", UIStyle.GOLD, false, 11))
		v.add_child(pills)
	elif not maxed and award.level_after < LevelRules.MAX_LEVEL:
		v.add_child(UIStyle.label("%d EXP to Lv %d" % [LevelRules.xp_to_reach(award.level_after + 1) - hero.xp, award.level_after + 1], 12, UIStyle.MUTED))
	h.add_child(v)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.GOLD.darkened(0.35) if leveled else UIStyle.BORDER, 1)
	s.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(h)
	return panel


## Whether a Rank Up dialog is open (one that's closing doesn't count).
func _dialog_open() -> bool:
	for child in _dialog_layer.get_children():
		if not child.is_queued_for_deletion():
			return true
	return false


func _leave(signal_: Signal) -> void:
	if _dialog_open():
		return
	if not _popups_shown and _queue_popups():
		_after_popups = signal_
		_next_popup()
		return
	signal_.emit()
