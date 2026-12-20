class_name SeasonHub
extends Control

## The between-matches home: the nav bar and whichever screen its tab
## shows (Next Match, Roster, Standings, News, History...). Everything is built in code from
## League's state each time the scene loads.

const MATCH_SCENE := "res://scenes/match.tscn"
const TITLE_SCENE := "res://scenes/title.tscn"
const SEASON_END_SCENE := "res://scenes/season_end.tscn"
const MARGIN := 36


## The tab to open on the next load (e.g. Standings after a match).
static var start_tab: NavBar.Tab = NavBar.Tab.NEXT_MATCH

var _nav: NavBar
var _content: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	if League.teams.is_empty():
		League.new_game()

	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)

	var column := UIStyle.vbox(20)
	margin.add_child(column)
	_nav = NavBar.new()
	_nav.tab_selected.connect(show_tab)
	_nav.menu_pressed.connect(_open_menu)
	column.add_child(_nav)
	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_content)

	show_tab(start_tab)
	if League.intro_pending:
		var intro := SeasonIntroDialog.new()
		intro.finished.connect(func() -> void:
			League.intro_pending = false
			# A new league with seasons behind the player: they were promoted.
			if not League.history.seasons.is_empty():
				for tab in TabUnlockDialog.unlocked_by(League.tier):
					var unlock := TabUnlockDialog.create(tab)
					unlock.open_pressed.connect(show_tab)
					add_child(unlock))
		add_child(intro)
	elif League.post_season_announcement_pending:
		var announcement := PostSeasonDialog.new()
		announcement.finished.connect(func() -> void:
			League.post_season_announcement_pending = false
			# Made it: open the first match's preview. Missed it: the bracket.
			show_tab(NavBar.Tab.NEXT_MATCH))
		add_child(announcement)


func show_tab(tab: NavBar.Tab) -> void:
	# Left open in an earlier game that had it unlocked.
	if NavBar.is_locked(tab):
		tab = NavBar.Tab.NEXT_MATCH
	# No match to preview (knocked out, missed the post-season, or the
	# season is over): the bracket says what's going on.
	if tab == NavBar.Tab.NEXT_MATCH and League.player_match() == null and League.bracket != null:
		tab = NavBar.Tab.STANDINGS
	start_tab = tab
	_nav.select(tab)
	var screen: Control
	match tab:
		NavBar.Tab.STANDINGS:
			screen = _bracket_screen() if League.bracket != null else _standings_screen()
		NavBar.Tab.NEXT_MATCH:
			screen = _next_match_screen()
		NavBar.Tab.ROSTER:
			screen = RosterScreen.new()
		NavBar.Tab.NEWS:
			var news := NewsScreen.new()
			news.prospect_pressed.connect(func(hero: Hero) -> void:
				DraftScreen.selected = hero
				show_tab(NavBar.Tab.DRAFT))
			news.roster_hero_pressed.connect(func(hero: Hero, team: Team) -> void: show_team(team, hero))
			screen = news
		NavBar.Tab.DRAFT:
			screen = DraftScreen.new()
		NavBar.Tab.TRADE:
			var trade := TradeScreen.new()
			trade.traded.connect(func(partner: Team, view_roster: bool) -> void:
				# Reload for the nav bar's payroll; reopen on the same team.
				TradeScreen.start_partner = partner
				start_tab = NavBar.Tab.ROSTER if view_roster else NavBar.Tab.TRADE
				get_tree().reload_current_scene.call_deferred())
			screen = trade
		NavBar.Tab.FREE_AGENTS:
			var free_agents := FreeAgentsScreen.new()
			# The nav bar's payroll and roster count changed.
			free_agents.signed.connect(func(_hero: Hero) -> void:
				start_tab = NavBar.Tab.FREE_AGENTS
				get_tree().reload_current_scene.call_deferred())
			screen = free_agents
		NavBar.Tab.HISTORY:
			screen = HistoryScreen.new()
		_:
			screen = _placeholder("Coming soon", "This screen is built in a later chunk.")
	_set_screen(screen)


func _standings_screen() -> Control:
	var standings := StandingsScreen.new()
	standings.match_preview_pressed.connect(show_tab.bind(NavBar.Tab.NEXT_MATCH))
	standings.team_pressed.connect(show_team)
	return standings


func _bracket_screen() -> Control:
	var bracket := BracketScreen.new()
	bracket.preview_pressed.connect(show_tab.bind(NavBar.Tab.NEXT_MATCH))
	bracket.standings_pressed.connect(func() -> void: _set_screen(_standings_screen()))
	bracket.team_pressed.connect(show_team)
	bracket.sim_pressed.connect(func() -> void:
		League.sim_post_season()
		start_tab = NavBar.Tab.STANDINGS
		get_tree().reload_current_scene())
	bracket.continue_pressed.connect(func() -> void: get_tree().change_scene_to_file(SEASON_END_SCENE))
	return bracket


## A team's page, with `hero` selected if given. The player's own team opens
## the Roster tab instead.
func show_team(team: Team, hero: Hero = null) -> void:
	if team.is_player:
		if hero != null:
			RosterScreen.selected = hero
		show_tab(NavBar.Tab.ROSTER)
		return
	_nav.select(NavBar.Tab.STANDINGS)
	var screen := TeamScreen.create(team, hero)
	screen.trade_pressed.connect(func(partner: Team) -> void:
		TradeScreen.start_partner = partner
		show_tab(NavBar.Tab.TRADE))
	_set_screen(screen)


func _set_screen(screen: Control) -> void:
	for child in _content.get_children():
		child.queue_free()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.add_child(screen)


## "Week 8", or the post-season round name.
static func match_label(match_: LeagueMatch) -> String:
	if League.phase == League.Phase.POST_SEASON:
		return League.bracket.round_name(League.bracket.current_round_index())
	return "Week %d" % match_.week


# ----- Next Match tab -----

## The match preview. (With no match to play, show_tab sends the player to
## the bracket instead.)
func _next_match_screen() -> Control:
	var preview := MatchPreviewScreen.create()
	preview.play_pressed.connect(func() -> void: get_tree().change_scene_to_file(MATCH_SCENE))
	preview.quick_sim_pressed.connect(_quick_sim_player_match)
	preview.sim_season_pressed.connect(_sim_season)
	preview.team_pressed.connect(show_team)
	return preview


## Debug builds only: sims the player's match instead of playing it and
## shows the results screen, like a played match. For testing the league
## screens without sitting through fights.
func _quick_sim_player_match() -> void:
	var match_ := League.player_match()
	if match_ == null or not League.quick_sim_player_match():
		return
	var results := ResultsScreen.create(match_)
	results.continue_pressed.connect(_leave_results.bind(NavBar.Tab.NEXT_MATCH))
	results.standings_pressed.connect(_leave_results.bind(NavBar.Tab.STANDINGS))
	add_child(results)


## Debug builds only: sims the rest of the season, the player's matches and
## the post-season included, and goes to the end of the season. For testing
## the offseason and promotion. SimSeasonDialog can force the results.
func _sim_season() -> void:
	var dialog := SimSeasonDialog.new()
	dialog.confirmed.connect(func(wins: int, finish: League.DebugFinish) -> void:
		League.debug_sim_season(wins, finish)
		League.post_season_announcement_pending = false
		get_tree().change_scene_to_file(SEASON_END_SCENE))
	add_child(dialog)


## Same as leaving a played match's results: finish the week (or post-season
## round), then reload the hub on `tab`.
func _leave_results(tab: NavBar.Tab) -> void:
	League.sim_next()
	start_tab = tab
	get_tree().reload_current_scene()


func _placeholder(title: String, text: String) -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.label(title, 28, UIStyle.TEXT, 800))
	v.add_child(UIStyle.label(text, 16, UIStyle.MUTED))
	return _centered(UIStyle.panel(v, 32))


static func _centered(content: Control) -> Control:
	var c := CenterContainer.new()
	c.add_child(content)
	return c


# ----- game menu -----

func _open_menu() -> void:
	var menu := GameMenu.create(_nav.menu_button_rect())
	menu.quit_to_title.connect(func() -> void: get_tree().change_scene_to_file(TITLE_SCENE))
	add_child(menu)
