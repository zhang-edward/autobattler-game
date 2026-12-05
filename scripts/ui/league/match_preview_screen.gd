class_name MatchPreviewScreen
extends VBoxContainer

## The Next Match tab (mockups 01, 01b), laid out in
## scenes/match_preview_screen.tscn, with its parts in
## prefabs/ui/league/match_preview/: both teams, each lead's moves, a stat
## comparison, and the tag-ins. The player picks their lead and tag-ins here
## with the ⇅ buttons. Post-season matches get a "win or go home" header.

signal play_pressed
## Debug builds only: sim the match instead of playing it.
signal quick_sim_pressed
## Debug builds only: sim the whole rest of the season.
signal sim_season_pressed
signal team_pressed(team: Team)

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://scenes/match_preview_screen.tscn"
const LOCKED_ROW_SCENE := preload("res://prefabs/ui/league/match_preview/locked_tag_in_row.tscn")
## Tag-in slots shown, locked ones included (4v4 is the most there is).
const MAX_TAG_INS := 3

var _player: Team
var _opponent: Team
var _match: LeagueMatch
## The lineup slot the swap menu is choosing for, and the heroes it lists.
var _swap_slot := 0
var _swap_choices: Array[Hero] = []

@onready var _swap_menu: PopupMenu = %SwapMenu


static func create() -> MatchPreviewScreen:
	return (load(SCENE) as PackedScene).instantiate() as MatchPreviewScreen


func _ready() -> void:
	_player = League.player_team()
	_match = League.player_match()
	_opponent = _match.opponent_of(_player)
	_swap_menu.id_pressed.connect(_on_swap_chosen)
	%PlayerLead.swap_pressed.connect(_open_swap_menu.bind(0))
	%OpponentTitle.gui_input.connect(_on_opponent_title_input)
	%Play.pressed.connect(play_pressed.emit)
	%QuickSim.pressed.connect(quick_sim_pressed.emit)
	%SimSeason.pressed.connect(sim_season_pressed.emit)
	%Debug.visible = OS.is_debug_build()
	_show_header()
	_refresh()


## Everything that changes when the lineup changes: leads, stats, tag-ins.
func _refresh() -> void:
	var player_lineup := League.lineup_for(_player)
	var opponent_lineup := League.lineup_for(_opponent)
	(%PlayerLead as LeadCard).setup(player_lineup[0], true)
	(%OpponentLead as LeadCard).setup(opponent_lineup[0], false)
	_show_stats(player_lineup[0], opponent_lineup[0])
	_show_tag_ins(%PlayerTagIns, player_lineup, true)
	_show_tag_ins(%OpponentTagIns, opponent_lineup, false)


# ----- header -----

func _show_header() -> void:
	(%Badge as TeamBadge).setup(_player, UIStyle.PLAYER)
	(%PlayerName as Label).text = _player.team_name
	(%PlayerSub as Label).text = _team_subtitle(_player)
	(%OpponentBadge as TeamBadge).setup(_opponent, UIStyle.OPPONENT)
	(%OpponentName as Label).text = _opponent.team_name
	(%OpponentSub as Label).text = _team_subtitle(_opponent)
	(%OpponentTitle as Control).tooltip_text = "View %s" % _opponent.team_name
	var stakes := %Stakes as Pill
	var info := %MatchInfo as Label
	if League.phase == League.Phase.POST_SEASON:
		var final := _match == League.bracket.current_round()[0] and League.bracket.current_round().size() == 1
		stakes.text = "FOR THE TITLE" if final else "WIN OR GO HOME"
		stakes.visible = true
		info.text = "%s · Best of %d rounds" % [SeasonHub.match_label(_match), _match.max_rounds()]
	else:
		stakes.visible = false
		info.text = "Best of %d rounds" % _match.max_rounds()
	var last := _last_meeting()
	(%LastMet as Label).text = last
	(%LastMet as Control).visible = last != ""


## The opponent's name opens their team page.
func _on_opponent_title_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		team_pressed.emit(_opponent)


## "2–4 · 11th of 16 · Lost 2", or "5th seed · 8–6" in the post-season.
static func _team_subtitle(team: Team) -> String:
	var standings := League.standings()
	var row := standings.row_for(team)
	var record := "%d–%d" % [row.wins, row.losses]
	if League.phase == League.Phase.POST_SEASON:
		return "%s seed · %s" % [UIStyle.ordinal(League.bracket.seed_of(team)), record]
	var parts := [record, "%s of %d" % [UIStyle.ordinal(standings.rank_of(team)), League.teams.size()]]
	var streak := row.streak()
	if streak != "":
		parts.append(("Won " if streak.begins_with("W") else "Lost ") + streak.substr(1))
	return " · ".join(parts)


## "Last met: lost 0–2", from the player's side. Empty if they haven't met.
func _last_meeting() -> String:
	var matches := League.schedule.all_matches()
	if League.bracket != null:
		matches.append_array(League.bracket.all_matches())
	var last: LeagueMatch = null
	for m in matches:
		if m.is_played and m.involves(_player) and m.involves(_opponent) and (last == null or m.week > last.week):
			last = m
	if last == null:
		return ""
	var won := last.winner() == _player
	return "Last met: %s %d–%d" % ["won" if won else "lost", last.rounds_won_by(_player), last.rounds_lost_by(_player)]


# ----- stats and tag-ins -----

func _show_stats(player_lead: Hero, opponent_lead: Hero) -> void:
	for child in %Stats.get_children():
		child.queue_free()
	for stat in Hero.Stat.values():
		%Stats.add_child(StatCompareRow.create(stat, League.fight_stat(player_lead, stat), League.fight_stat(opponent_lead, stat)))


func _show_tag_ins(rows: VBoxContainer, lineup: Array[Hero], is_player: bool) -> void:
	for child in rows.get_children():
		child.queue_free()
	var open := LeagueTier.tag_in_count(League.tier)
	for i in MAX_TAG_INS:
		var slot := i + 1
		if i < open and slot < lineup.size():
			var row := TagInRow.create(lineup[slot], slot, is_player)
			row.swap_pressed.connect(func(slot_: int, button: Button) -> void: _open_swap_menu(button, slot_))
			rows.add_child(row)
		elif i >= open:
			rows.add_child(_locked_row(i + 2))


## "🔒 3v3 unlocks in Pro League"
static func _locked_row(fight_size: int) -> Control:
	var tier_name := ""
	for tier in LeagueTier.FIGHT_SIZE:
		if LeagueTier.FIGHT_SIZE[tier] == fight_size:
			tier_name = LeagueTier.display_name(tier)
	var row := LOCKED_ROW_SCENE.instantiate() as Control
	(row.get_node("%Text") as Label).text = "🔒  %dv%d unlocks in %s" % [fight_size, fight_size, tier_name]
	return row


# ----- picking the lineup -----

## Lists every other hero on the roster. Picking one already in the lineup
## swaps the two.
func _open_swap_menu(button: Button, slot: int) -> void:
	var lineup := League.player_lineup()
	_swap_slot = slot
	_swap_choices.clear()
	_swap_menu.clear()
	for hero in _player.roster:
		if hero == lineup[slot]:
			continue
		var where := lineup.find(hero)
		var note := ""
		var hurt := League.is_injured(hero)
		if hurt:
			note = "  (injured: %s)" % League.injury_text(hero).to_lower()
		elif where == 0:
			note = "  (lead, swaps)"
		elif where > 0:
			note = "  (tag-in, swaps)"
		_swap_menu.add_item("%s · Lv %d %s%s" % [hero.hero_name, hero.level, Hero.power_type_name(hero.power_type), note], _swap_choices.size())
		_swap_menu.set_item_disabled(_swap_menu.item_count - 1, hurt)
		_swap_choices.append(hero)
	_swap_menu.reset_size()
	var at := button.get_screen_position() + Vector2(0, button.size.y + 4)
	_swap_menu.popup(Rect2i(Vector2i(at), Vector2i(0, 0)))


func _on_swap_chosen(id: int) -> void:
	League.set_player_lineup_slot(_swap_slot, _swap_choices[id])
	_refresh()
