extends Node

## The current game: the league the player is in (tier), its teams, the
## schedule and the post-season. Winning the title moves the player up to a
## new league of the next tier (_join_next_league). Autoloaded as `League`. Screens read from it and call it; it
## has no UI of its own.
##
## A season runs: REGULAR_SEASON (a week per opponent) -> POST_SEASON (2 or
## 3 rounds) -> SEASON_OVER. Each step plays every unplayed match with the quick-sim, so
## record the player's result first when they played their match.
## Once the season is over, the offseason runs its steps (offseason_steps:
## contracts, then the draft), then start_next_season().

signal week_completed(week: int)
signal regular_season_completed
signal post_season_round_completed(round_index: int)
signal season_completed(champion: Team)

enum Phase { REGULAR_SEASON, POST_SEASON, SEASON_OVER }
## The offseason's steps, in order. Some are skipped (see offseason_steps).
enum OffseasonStep { CONTRACTS, DRAFT }

var rng := RandomNumberGenerator.new()
## The seed the current game was started with.
var seed_value := 0
## Counted from 1 in each league: a promotion starts it again.
var season := 1
## Which league the player is in. LeagueRules has what changes with it.
var tier: LeagueRules.Tier = LeagueRules.Tier.ROOKIE
var phase: Phase = Phase.REGULAR_SEASON
var teams: Array[Team] = []
var schedule: Schedule
## The next regular-season week to play (1-based).
var current_week := 1
## Created when the regular season ends.
var bracket: Bracket
## The player's money (Finances): earned from matches, spent on salaries at
## the end of the season, free agents' signing fees and waiving heroes. Only
## waiving can take it below zero (and payday, if there's no one left to
## waive).
var money := 0
## Whether this season's salaries have been paid (payday, at the end of the
## season, before the offseason).
var salaries_paid := false
## What the player earned this season: match pay and bonuses.
var season_earnings := 0
## Waiving costs charged at this season's payday. They don't count against
## the salaries (payday_shortfall): they can go on as debt.
var payday_waive_costs := 0
## Past seasons: champions, awards and records (the History tab).
var history := LeagueHistory.new()
## The player's retired heroes they put in the Hall of Fame
## (RetirementRules), oldest first.
var hall_of_fame: Array[Hero] = []
## LeagueMatch -> Array[Finances.PayLine], for the player's matches.
var _earnings := {}

## Heroes with no team: waived, let go when their contract ran out, or
## undrafted. The player signs them on the Free Agents tab; AI teams fill
## their rosters from them.
var free_agents: Array[Hero] = []
## The offseason step the player is on, once the season is over.
var offseason_step: OffseasonStep = OffseasonStep.CONTRACTS
## This season's draft. Its prospects are there from the start of the
## season, for the news to hype and the player to look over and scout; it
## starts in the offseason's draft step (Draft.has_started).
var draft: Draft
## Prospect -> how good the scouts say they are: their true value
## (Draft.value_of), blurred, and sometimes badly wrong. Drives the hype.
var draft_hype := {}
## Stories still to run: one batch per match day left this season.
var _hype_batches: Array = []

## Match days played (regular-season weeks and post-season rounds), counted
## across seasons. Injuries last a number of match days.
var match_day := 0

## What a news item is about. NewsScreen filters and colours by it.
enum NewsKind { DRAFT_BUZZ, TRADE_STOCK, FREE_AGENT }
## The league's news, oldest first. Each item is a Dictionary:
## {season, when ("Preseason", "Week 4", "Semifinals"...), kind (NewsKind),
## text, hero, team (Team or null), good (whether it's good news for the
## hero)}.
var news: Array[Dictionary] = []
## Hero -> the way (Hero.form_trend) the news last said their stock is going.
var _stock_news := {}
## Whether the league is between the offseason and week 1 (for dating news).
var _preseason := false

## The player's picks for their next match: lead first, then supports. Kept
## between matches. Read it through player_lineup(), which fixes it up if
## the roster or fight size changed.
var _player_lineup: Array[Hero] = []
## Each AI team's lineup for the current week (or post-season round),
## picked the first time it's needed so the match preview and the match
## agree. Cleared when the week moves on. Team -> Array[Hero].
var _ai_lineups := {}
## Set when the player starts in a new league (a new game or a promotion);
## the hub shows the season intro, then clears it.
var intro_pending := false
## Set when the regular season ends; the hub announces whether the player
## made the post-season (PostSeasonDialog), then clears it.
var post_season_announcement_pending := false

# TUNE: the New Game's starting roster: the chosen star plus this many
# more heroes, a full Rookie League fight's worth. The rest of the roster
# comes from the draft, free agency and trades.
const STARTING_EXTRA_HEROES := 1
## The player's badge colour unless they pick another on the New Game screen.
const DEFAULT_PLAYER_COLOR := Color("f5a04a")
# TUNE: every hero picked on the New Game screen starts on the same contract.
const STARTING_SALARY := 20
const STARTING_CONTRACT_SEASONS := 3


## Starts a new game. Pass a seed to reproduce a
## league; -1 picks a random one. `tier_` starts it in another league, for
## testing.
func new_game(seed_: int = -1, player_index: int = 0, tier_ := LeagueRules.Tier.ROOKIE) -> void:
	seed_value = seed_ if seed_ >= 0 else randi()
	rng.seed = seed_value
	season = 1
	tier = tier_
	free_agents.clear()
	_reset_feeds()
	teams = LeagueGenerator.generate_league_teams(rng, player_index, season)
	player_team().color = DEFAULT_PLAYER_COLOR
	_player_lineup.clear()
	_seed_free_agents()
	_start_season()


## Starts a new game from the New Game screen: the player's team gets their
## name, badge letters and colour, and a roster of `starting_hero` plus
## `extra_heroes`, the others picked to go with them, all on the same
## contract. Missing extras (up to STARTING_EXTRA_HEROES) are generated.
func new_game_custom(team_name: String, abbreviation: String, color: Color, starting_hero: Hero,
		extra_heroes: Array[Hero] = [], seed_: int = -1) -> void:
	seed_value = seed_ if seed_ >= 0 else randi()
	rng.seed = seed_value
	season = 1
	tier = LeagueRules.Tier.ROOKIE
	free_agents.clear()
	_reset_feeds()
	teams = LeagueGenerator.generate_league_teams(rng, 0, season)
	var team := player_team()
	team.team_name = team_name
	team.abbreviation = abbreviation
	team.color = color
	team.roster.clear()
	starting_hero.contract = _starting_contract()
	team.add_hero(starting_hero)
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	used_names[starting_hero.hero_name] = true
	for i in STARTING_EXTRA_HEROES:
		var extra: Hero = extra_heroes[i] if i < extra_heroes.size() else LeagueGenerator.generate_veteran(rng, used_names)
		extra.contract = _starting_contract()
		team.add_hero(extra)
	# The chosen star leads.
	_player_lineup = team.roster.duplicate()
	_seed_free_agents()
	_start_season()


func _starting_contract() -> Contract:
	return Contract.create(Contract.Kind.STANDARD, STARTING_SALARY, STARTING_CONTRACT_SEASONS, season)


func _reset_feeds() -> void:
	history.clear()
	hall_of_fame.clear()
	money = Finances.STARTING_MONEY
	draft_pick_owner.clear()
	_draft_picks.clear()
	_generational_drafts.clear()
	_pick_value_curves.clear()
	news.clear()
	_stock_news.clear()
	match_day = 0
	draft_hype.clear()
	_hype_batches.clear()


func _start_season() -> void:
	_preseason = true
	_ai_lineups.clear()
	salaries_paid = false
	season_earnings = 0
	payday_waive_costs = 0
	_earnings.clear()
	# Picks from drafts that are over are gone.
	for pick: DraftPick in draft_pick_owner.keys():
		if pick.season < season:
			draft_pick_owner.erase(pick)
	for past: int in _draft_picks.keys():
		if past < season:
			_draft_picks.erase(past)
	schedule = Schedule.generate(teams, rng)
	current_week = 1
	bracket = null
	phase = Phase.REGULAR_SEASON
	post_season_announcement_pending = false
	trade_offer = {}
	for team in teams:
		for hero in team.roster:
			# Seasons count from the day they start on a team.
			hero.career.seasons += 1
			if team.is_player:
				hero.player_seasons += 1
			var last := hero.season_stats
			hero.season_stats = HeroSeasonStats.new()
			hero.season_stats.last_impact = last.impact_per_fight() if last.fights > 0 else -1.0
			# Everyone's healed over the offseason.
			hero.injured_until_day = 0
			# A promotion unlocks ranks and levels banked past the old
			# league's caps.
			hero.refresh_ranks(rank_cap())
			hero.refresh_level(level_cap())
			if not team.is_player:
				hero.learn_pending_attacks(rng)
	intro_pending = true
	_make_draft_class()
	# Seasons come into view as the future picks teams can trade.
	for ahead in range(1, FUTURE_PICK_SEASONS + 1):
		is_generational_draft(season + ahead)
	_preseason = false


# ----- the league's rules -----

## Heroes per side in a fight.
func fight_size() -> int:
	return LeagueRules.fight_size(tier)


## The highest mastery rank moves can use in this league.
func rank_cap() -> int:
	return LeagueRules.rank_cap(tier)


func level_cap() -> int:
	return LeagueRules.level_cap(tier)


## How many teams make the post-season.
func playoff_teams() -> int:
	return LeagueRules.playoff_teams(tier)


func league_name() -> String:
	return LeagueRules.display_name(tier)


## Whether the player has won the title and moves up a league next season.
## (AI champions stay where they are.)
func player_promoted() -> bool:
	return phase == Phase.SEASON_OVER and not LeagueRules.is_top_tier(tier) and bracket.champion() == player_team()


## The league the player plays in next season.
func next_season_tier() -> LeagueRules.Tier:
	return LeagueRules.next_tier(tier) if player_promoted() else tier


# ----- reading the state -----

func player_team() -> Team:
	for team in teams:
		if team.is_player:
			return team
	return null


## Rebuilt from results on every call.
func standings() -> Standings:
	return Standings.compute(teams, schedule.all_matches())


## The matches being played now: this week's, or the current post-season
## round's. Empty once the season is over.
func current_matches() -> Array[LeagueMatch]:
	match phase:
		Phase.REGULAR_SEASON:
			return schedule.matches_in_week(current_week)
		Phase.POST_SEASON:
			return bracket.current_round()
	return []


## The player's match right now, or null (knocked out, or the season is over).
func player_match() -> LeagueMatch:
	var player := player_team()
	for match_ in current_matches():
		if match_.involves(player):
			return match_
	return null


## Pick order for the draft. Empty until the season is over.
func draft_order() -> Array[Team]:
	if phase != Phase.SEASON_OVER:
		return []
	return DraftOrder.compute(standings(), bracket)


# ----- lineups -----

## The heroes a team fields in a match, lead first. The player fields their
## picks (see player_lineup()); AI teams pick theirs each week (see
## _pick_ai_lineup).
func lineup_for(team: Team) -> Array[Hero]:
	if team.is_player:
		return player_lineup()
	var size := mini(fight_size(), team.roster_count())
	var cached: Array = _ai_lineups.get(team, [])
	if cached.size() == size and cached.all(func(h: Hero) -> bool: return team.roster.has(h)):
		var lineup: Array[Hero] = []
		lineup.assign(cached)
		return lineup
	var picked := _pick_ai_lineup(team)
	_ai_lineups[team] = picked
	return picked.duplicate()


# TUNE: in a regular-season match, the chance an AI team starts one of its
# rookies (drafted heroes on rookie deals) over its weakest support, to bring
# them along; and the chance it rotates in some other bench hero instead.
# The lead never changes, and in the post-season teams field their best.
const AI_ROOKIE_START_CHANCE := 0.35
const AI_ROTATION_CHANCE := 0.15


## An AI team's lineup for this week: usually its best heroes, sometimes
## with a rookie or another bench hero in for the weakest support.
func _pick_ai_lineup(team: Team) -> Array[Hero]:
	var lineup := QuickSim.pick_lineup(team)
	if phase != Phase.REGULAR_SEASON or lineup.size() < 2:
		return lineup
	var bench: Array[Hero] = []
	var rookies: Array[Hero] = []
	for hero in team.roster:
		if lineup.has(hero) or is_injured(hero):
			continue
		bench.append(hero)
		if hero.contract != null and hero.contract.kind == Contract.Kind.ROOKIE:
			rookies.append(hero)
	var swap_in: Hero = null
	if not rookies.is_empty() and rng.randf() < AI_ROOKIE_START_CHANCE:
		swap_in = rookies[rng.randi() % rookies.size()]
	elif not bench.is_empty() and rng.randf() < AI_ROTATION_CHANCE:
		swap_in = bench[rng.randi() % bench.size()]
	if swap_in != null:
		# pick_lineup's supports are best first, so the last slot is the weakest.
		lineup[lineup.size() - 1] = swap_in
	return lineup


## The player's lead and supports. Drops anyone no longer on the roster or
## injured, trims to the fight size, and fills empty slots with the best
## healthy heroes left (injured ones only if there's nobody else).
func player_lineup() -> Array[Hero]:
	var team := player_team()
	var size := fight_size()
	var lineup: Array[Hero] = []
	for hero in _player_lineup:
		if team.roster.has(hero) and not is_injured(hero) and not lineup.has(hero) and lineup.size() < size:
			lineup.append(hero)
	for hero in QuickSim.pick_lineup(team) + team.roster:
		if lineup.size() >= size:
			break
		if not lineup.has(hero):
			lineup.append(hero)
	_player_lineup = lineup
	return lineup.duplicate()


## Puts `hero` in lineup slot `slot` (0 is the lead). If they were already in
## another slot, the two swap.
func set_player_lineup_slot(slot: int, hero: Hero) -> void:
	var lineup := player_lineup()
	if slot < 0 or slot >= lineup.size() or not player_team().roster.has(hero) or is_injured(hero):
		return
	var old_slot := lineup.find(hero)
	if old_slot >= 0:
		lineup[old_slot] = lineup[slot]
	lineup[slot] = hero
	_player_lineup = lineup


# ----- contracts -----

## Extends a player hero's contract by `length` seasons at the fixed price
## (ContractRules). The new deal starts when the current one ends. Returns
## false if it isn't allowed.
func extend_contract(hero: Hero, length: int) -> bool:
	var team := player_team()
	if not team.roster.has(hero) or not ContractRules.can_extend(hero) \
			or not ContractRules.EXTENSION_LENGTHS.has(length) or length > ContractRules.max_extension(hero, season):
		return false
	var start := ContractRules.extension_start(hero, season)
	var extension := Contract.create(Contract.Kind.STANDARD, ContractRules.extension_salary(hero, length), length, start)
	if start <= season:
		hero.contract = extension
	else:
		hero.next_contract = extension
	return true


## What waiving a player hero costs now (ContractRules.waive_cost). Once this
## season's salaries are paid, only later seasons are left to pay.
func waive_cost(hero: Hero) -> int:
	return ContractRules.waive_cost(hero, season + 1 if salaries_paid else season)


## Waives a player hero: the player pays out the rest of their contract, going
## into debt if they have to, and they become a free agent. Returns false if not allowed
## (ContractRules.waive_blocked_reason).
func waive(hero: Hero) -> bool:
	var team := player_team()
	if ContractRules.waive_blocked_reason(team, hero) != "":
		return false
	var cost := waive_cost(hero)
	money -= cost
	if phase == Phase.SEASON_OVER and not salaries_paid:
		payday_waive_costs += cost
	team.remove_hero(hero)
	_player_lineup.erase(hero)
	make_free_agent(hero, team)
	return true


## Moves a hero with no team into the free-agent pool. `from` is the team
## that just let them go, if any.
func make_free_agent(hero: Hero, from: Team = null) -> void:
	if from != null:
		_post_news(NewsKind.FREE_AGENT, "%s is a free agent: the %s let them go." % [_hero_text(hero), from.team_name], hero, from, false)
	hero.contract = null
	hero.next_contract = null
	if not free_agents.has(hero):
		free_agents.append(hero)


# ----- moving the season on -----

## Records the result of the player's current match, from the player's side,
## with the box score from the fights (adds to heroes' season stats).
## Returns false if there's no match to record or the score isn't valid.
func record_player_result(player_rounds: int, opponent_rounds: int, box_score: BoxScore = null) -> bool:
	var match_ := player_match()
	if match_ == null or match_.is_played:
		return false
	var recorded := false
	if match_.team_a == player_team():
		recorded = match_.record_result(player_rounds, opponent_rounds, box_score)
	else:
		recorded = match_.record_result(opponent_rounds, player_rounds, box_score)
	if recorded:
		_apply_box_score(match_)
	return recorded


## Quick-sims the player's current match instead of playing it (a testing
## shortcut). Returns false if there's no match to sim.
func quick_sim_player_match() -> bool:
	var match_ := player_match()
	if match_ == null or match_.is_played:
		return false
	_sim_unplayed([match_] as Array[LeagueMatch])
	return true


## Finishes the current regular-season week: quick-sims every unplayed match,
## then moves to the next week. After the last week the post-season starts.
func sim_week() -> void:
	if phase != Phase.REGULAR_SEASON:
		return
	var week := current_week
	trade_offer.clear()
	_sim_unplayed(schedule.matches_in_week(week))
	_post_hype_batch()
	_post_stock_news()
	_maybe_ai_trade()
	_maybe_ai_signing()
	if week < schedule.week_count():
		_maybe_offer_trade()
	current_week += 1
	match_day += 1
	_declined_offers.clear()
	_ai_lineups.clear()
	week_completed.emit(week)
	if current_week > schedule.week_count():
		bracket = Bracket.create(standings().top_teams(playoff_teams()), schedule.week_count() + 1)
		phase = Phase.POST_SEASON
		post_season_announcement_pending = true
		regular_season_completed.emit()


## Finishes the current post-season round the same way. After the final the
## season is over.
func sim_post_season_round() -> void:
	if phase != Phase.POST_SEASON:
		return
	var round_index := bracket.current_round_index()
	_sim_unplayed(bracket.current_round())
	_post_hype_batch()
	_post_stock_news()
	match_day += 1
	_ai_lineups.clear()
	post_season_round_completed.emit(round_index)
	if not bracket.advance():
		phase = Phase.SEASON_OVER
		offseason_step = OffseasonStep.CONTRACTS
		history.add_finished_season()
		season_completed.emit(bracket.champion())


## Sims whatever comes next: a week or a post-season round.
func sim_next() -> void:
	match phase:
		Phase.REGULAR_SEASON:
			sim_week()
		Phase.POST_SEASON:
			sim_post_season_round()


func sim_regular_season() -> void:
	while phase == Phase.REGULAR_SEASON:
		sim_week()


func sim_post_season() -> void:
	while phase == Phase.POST_SEASON:
		sim_post_season_round()


## How far debug_sim_season sends the player in the post-season.
enum DebugFinish { ANY, MISSED, QUARTERFINALS, SEMIFINALS, FINAL, TITLE }


## Debug: sims the rest of the season with the player's results forced.
## `wins` is their regular-season win total (-1 leaves it to the sim), and
## `finish` the round they go out in. If the record wouldn't get them that
## far, they take the last seed anyway; for MISSED, they give theirs up.
func debug_sim_season(wins := -1, finish := DebugFinish.ANY) -> void:
	if phase == Phase.REGULAR_SEASON:
		while phase == Phase.REGULAR_SEASON:
			if wins >= 0:
				var needed := wins - standings().row_for(player_team()).wins
				var left := schedule.week_count() - current_week + 1
				# Spreads the wins over the weeks left.
				_sim_forced(player_match(), rng.randi_range(1, left) <= needed)
			sim_week()
		if finish != DebugFinish.ANY:
			_debug_seed_player(finish != DebugFinish.MISSED)
	while phase == Phase.POST_SEASON:
		if finish >= DebugFinish.QUARTERFINALS:
			var rounds_left := bracket.round_count() - bracket.current_round_index()
			_sim_forced(player_match(), DebugFinish.TITLE - finish < rounds_left)
		sim_post_season_round()


## Puts the player in the post-season as the last seed, or takes them out
## for the next team in the standings, if the standings said otherwise.
func _debug_seed_player(in_it: bool) -> void:
	var player := player_team()
	if bracket.has_team(player) == in_it:
		return
	var seeds := bracket.seeds.duplicate()
	if in_it:
		seeds[-1] = player
	else:
		seeds.erase(player)
		seeds.append(standings().rows[seeds.size() + 1].team)
	bracket = Bracket.create(seeds, bracket.first_week)


func _sim_forced(match_: LeagueMatch, player_wins: bool) -> void:
	if match_ == null or match_.is_played:
		return
	var player := player_team()
	QuickSim.simulate(match_, rng, lineup_for(match_.team_a), lineup_for(match_.team_b),
		player if player_wins else match_.opponent_of(player))
	_apply_box_score(match_)


func _sim_unplayed(matches: Array[LeagueMatch]) -> void:
	for match_ in matches:
		if not match_.is_played:
			QuickSim.simulate(match_, rng, lineup_for(match_.team_a), lineup_for(match_.team_b))
			_apply_box_score(match_)


# Adds a finished match's box score to every hero's season stats, and gives
# out mastery (MasteryRules).
func _apply_box_score(match_: LeagueMatch) -> void:
	var box := match_.box_score
	if box == null:
		return
	var winner := match_.winner()
	var total_impact := 0
	for line in box.lines:
		total_impact += line.impact()
	var average_impact := float(total_impact) / maxi(box.lines.size(), 1)
	for line in box.lines:
		line.hero.season_stats.record(line, line.team == winner, line.hero == box.mvp)
		line.hero.record_form(_form_score(line, line.team == winner, line.hero == box.mvp, average_impact))
	MasteryRules.award_match(match_, rank_cap(), rng)
	LevelRules.award_match(match_, level_cap(), rng)
	_roll_injuries(box)
	_pay_player_for(match_)


# TUNE: one fight's form score: how far the hero's damage plus healing was
# above or below the match average (capped at ±1), plus these for MVP and
# for the result.
const FORM_MVP_BONUS := 0.5
const FORM_RESULT_BONUS := 0.25


## How well a hero played in one match (Hero.record_form).
static func _form_score(line: BoxScore.Line, won: bool, was_mvp: bool, average_impact: float) -> float:
	var score := 0.0
	if average_impact > 0.0:
		score = clampf(line.impact() / average_impact - 1.0, -1.0, 1.0)
	if was_mvp:
		score += FORM_MVP_BONUS
	score += FORM_RESULT_BONUS if won else -FORM_RESULT_BONUS
	return score


# ----- offseason -----

## This offseason's steps, in order: contracts, then the draft. A player
## who was promoted skips the draft: it's their old league's.
func offseason_steps() -> Array[OffseasonStep]:
	if player_promoted():
		return [OffseasonStep.CONTRACTS]
	return [OffseasonStep.CONTRACTS, OffseasonStep.DRAFT]


## Finishes the current offseason step and moves to the next. Returns false
## when that was the last step (time for start_next_season).
func finish_offseason_step() -> bool:
	if phase != Phase.SEASON_OVER:
		return false
	_declined_offers.clear()
	if not salaries_paid:
		pay_salaries()
	match offseason_step:
		OffseasonStep.CONTRACTS:
			_settle_contracts()
		OffseasonStep.DRAFT:
			_finish_draft()
	var steps := offseason_steps()
	var next := steps.find(offseason_step) + 1
	if next >= steps.size():
		return false
	offseason_step = steps[next]
	if offseason_step == OffseasonStep.DRAFT:
		_start_draft()
	return true


func _start_draft() -> void:
	var originals := draft_order()
	var owners: Array[Team] = []
	for team in originals:
		owners.append(pick_owner(draft_pick(season, team)))
	draft.start(owners, originals)


## Any picks still to make go to the AI (or pass, for the player), and the
## prospects nobody took become free agents.
func _finish_draft() -> void:
	if not draft.has_started():
		return
	while not draft.is_complete():
		if draft.team_on_clock().is_player:
			draft.make_pick(null)
		else:
			draft.ai_pick()
	for hero in draft.undrafted():
		make_free_agent(hero)


## The end of the contracts step: AI teams re-sign the heroes they want,
## then every expiring hero who wasn't extended leaves for free agency, and
## AI teams cut the heroes they've given up on (_ai_release).
func _settle_contracts() -> void:
	for team in teams:
		if not team.is_player:
			ContractRules.ai_resign(team, season, rng)
	for team in teams:
		for hero in ContractRules.expiring_heroes(team, season):
			team.remove_hero(hero)
			if team.is_player:
				_player_lineup.erase(hero)
			make_free_agent(hero, team)
	for team in teams:
		if not team.is_player:
			_ai_release(team)


# TUNE: each offseason, the chance an AI team waives its weakest hero. A
# team with a full roster always clears a spot so it can draft. Rookies are
# kept to develop, and a team keeps a full fight's worth of heroes
# (_fill_ai_rosters tops it back up before the season).
const AI_RELEASE_CHANCE := 0.4


## An AI team's offseason cut: its weakest hero by outlook (not a rookie) goes to free
## agency, always if the roster is full, otherwise sometimes.
func _ai_release(team: Team) -> void:
	if team.roster_count() <= fight_size():
		return
	var weakest: Hero = null
	for hero in team.roster:
		if hero.contract != null and hero.contract.kind == Contract.Kind.ROOKIE:
			continue
		if weakest == null or hero.outlook() < weakest.outlook():
			weakest = hero
	if weakest == null:
		return
	if not team.has_roster_space() or rng.randf() < AI_RELEASE_CHANCE:
		team.remove_hero(weakest)
		_ai_lineups.erase(team)
		make_free_agent(weakest, team)


# ----- end of season -----

## At the end of a season, before the next starts: everyone's season goes
## into their career, heroes still due to retire retire (AI heroes, free
## agents, and any player hero the player didn't decide on), and everyone
## left gets a year older.
func _close_season() -> void:
	var champion := bracket.champion() if bracket != null else null
	for team in teams:
		for hero in team.roster.duplicate():
			_close_career_season(hero, team == champion)
			if hero.retires_this_season():
				team.remove_hero(hero)
				_player_lineup.erase(hero)
				_retire(hero)
	for hero in free_agents.duplicate():
		_close_career_season(hero, false)
		if hero.retires_this_season():
			free_agents.erase(hero)
			_retire(hero)
	for team in teams:
		for hero in team.roster:
			hero.age += 1
	for hero in free_agents:
		hero.age += 1


## Adds `hero`'s season to their career, if they fought in it (a hero who
## joined in the offseason hasn't).
func _close_career_season(hero: Hero, champion: bool) -> void:
	if hero.season_stats.fights == 0:
		return
	hero.career.add_season(hero.season_stats)
	if champion:
		hero.career.championships += 1


func _retire(hero: Hero) -> void:
	hero.contract = null
	hero.next_contract = null
	hero.retired_text = "Season %d" % season


## The player's heroes who retire when this season ends, once it has.
## Each gets the retirement choice (RetirementDialog) before payday.
func retiring_heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	if phase != Phase.SEASON_OVER:
		return result
	for hero in player_team().roster:
		if hero.retires_this_season():
			result.append(hero)
	return result


## Why the player can't pay to put off `hero`'s retirement, or "".
func delay_blocked_reason(hero: Hero) -> String:
	if not RetirementRules.can_delay(hero):
		return "Can't delay again"
	if RetirementRules.delay_fee(hero) > money:
		return "Not enough money"
	return ""


## Pays to keep a retiring player hero for another season. Returns false
## if not allowed.
func delay_retirement(hero: Hero) -> bool:
	if not retiring_heroes().has(hero) or delay_blocked_reason(hero) != "":
		return false
	money -= RetirementRules.delay_fee(hero)
	hero.retirement_delays += 1
	return true


## Retires a player hero whose time has come: they leave the roster with
## their contract ended (no fee, no salary). `into_hall` pays to put them
## in the Hall of Fame. Returns false if not allowed.
func retire_player_hero(hero: Hero, into_hall := false) -> bool:
	if not retiring_heroes().has(hero):
		return false
	var fee := RetirementRules.hall_of_fame_fee(hero) if into_hall and not hall_of_fame.has(hero) else 0
	if fee > money:
		return false
	money -= fee
	var team := player_team()
	_close_career_season(hero, bracket != null and bracket.champion() == team)
	team.remove_hero(hero)
	_player_lineup.erase(hero)
	_retire(hero)
	if into_hall and not hall_of_fame.has(hero):
		hall_of_fame.append(hero)
	return true


## Why the player can't bring `hero` out of the Hall of Fame, or "".
func unretire_blocked_reason(hero: Hero) -> String:
	if not hall_of_fame.has(hero):
		return "Not in the Hall of Fame"
	if hero.unretired:
		return "Already unretired"
	if player_team().roster.has(hero):
		return "Already on the roster"
	if not player_team().has_roster_space():
		return "Your roster is full"
	if RetirementRules.unretire_fee(hero) > money:
		return "Not enough money"
	return ""


## Pays to bring a Hall of Famer back for one more season, with the ranks
## they retired with, on a one-season deal at their market salary. They
## stay in the Hall of Fame and go back to it when that season ends.
func unretire(hero: Hero) -> bool:
	if unretire_blocked_reason(hero) != "":
		return false
	money -= RetirementRules.unretire_fee(hero)
	hero.unretired = true
	hero.retired_text = ""
	# Back for one season: they're at their retirement age during it (a year
	# short in the offseason, as everyone ages when the season starts), so
	# they retire when it ends.
	var start := signing_start()
	hero.age = hero.retire_age() - (start - season)
	hero.contract = Contract.create(Contract.Kind.STANDARD, LeagueGenerator.salary_for(hero), 1, start)
	hero.next_contract = null
	hero.season_stats = HeroSeasonStats.new()
	hero.injured_until_day = 0
	player_team().add_hero(hero)
	return true

## Starts the next season once this one is over: contracts roll over,
## rosters are topped up, and the schedule starts again. A promoted player
## starts it in a new league.
func start_next_season() -> void:
	if phase != Phase.SEASON_OVER:
		return
	var promoted := player_promoted()
	_close_season()
	draft = null
	draft_hype.clear()
	_hype_batches.clear()
	season += 1
	_preseason = true
	for team in teams:
		for hero in team.roster:
			hero.roll_over_contract(season)
	if promoted:
		_join_next_league()
	_fill_player_roster_to_fight_size()
	if not promoted:
		_fill_ai_rosters()
		_ai_upgrade_from_free_agents()
		_refresh_free_agents()
	_start_season()
	intro_pending = promoted


## Moves the player up a league: their team, with its heroes, contracts and
## money, joins a newly made league of the next tier, in its first season.
## The old league's teams, free agents and news stay behind.
func _join_next_league() -> void:
	var player := player_team()
	var used_names := {}
	for hero in player.roster:
		used_names[hero.hero_name] = true
	# Future picks the player traded carry over (see below).
	var sent: Array[int] = []
	var received: Array[int] = []
	for season_ in range(season, season + FUTURE_PICK_SEASONS):
		for original in teams:
			var owner_ := pick_owner(draft_pick(season_, original))
			if original == player and owner_ != player:
				sent.append(season_)
			elif original != player and owner_ == player:
				received.append(season_)

	# The new league counts its seasons from 1, so anything dated by season
	# moves with it.
	var seasons_gone := season - 1
	season = 1
	for hero in player.roster:
		for contract: Contract in [hero.contract, hero.next_contract]:
			if contract != null:
				contract.signed_season -= seasons_gone

	tier = LeagueRules.next_tier(tier)
	teams = LeagueGenerator.generate_league_teams(rng, 0, season, used_names)
	teams[0] = player
	free_agents.clear()
	news.clear()
	_stock_news.clear()
	_generational_drafts.clear()
	_seed_free_agents()
	draft_pick_owner.clear()
	_draft_picks.clear()
	_pick_value_curves.clear()
	_trade_scale_key = ""
	_declined_offers.clear()

	# A pick the player traded away belongs to one of the new teams, and one
	# they traded for becomes one of the new teams' picks.
	var others := teams.slice(1)
	Draft._shuffle(others, rng)
	for season_ in sent:
		draft_pick_owner[draft_pick(season_ - seasons_gone, player)] = others[0]
	for i in mini(received.size(), others.size()):
		draft_pick_owner[draft_pick(received[i] - seasons_gone, others[i])] = player


# Heroes who leave in the offseason can leave AI teams short. Each AI team
# rolls how many heroes it wants this season (LeagueRules.ai_roster_size)
# and tops up to that: the best free agent it can afford who's about as
# good as its heroes, or else a newly generated hero.
func _fill_ai_rosters() -> void:
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	var sizes := LeagueRules.ai_roster_size(tier)
	var seasoning_range := LeagueRules.team_seasoning_range(tier)
	var cap := LeagueRules.ai_payroll_budget(tier)
	for team in teams:
		if team.is_player:
			continue
		var target := rng.randi_range(sizes.x, sizes.y)
		var center := rng.randi_range(seasoning_range.x, seasoning_range.y)
		var min_rating := 0.0
		if not team.roster.is_empty():
			min_rating = team.overall_rating() - AI_FREE_AGENT_RATING_GAP
			var total := 0.0
			for hero in team.roster:
				total += hero.seasoning()
			center = roundi(total / team.roster_count())
		while team.roster_count() < target and team.has_roster_space():
			var hero := _ai_free_agent_pick(team, min_rating, cap)
			var from_pool := hero != null
			if from_pool:
				free_agents.erase(hero)
			else:
				hero = LeagueGenerator.generate_seasoned_hero(rng, LeagueGenerator.team_hero_seasoning(rng, center), used_names)
			var salary := mini(LeagueGenerator.salary_for(hero), maxi(cap - team.payroll(), 0))
			hero.contract = Contract.create(Contract.Kind.STANDARD, salary, _ai_contract_length(hero), season)
			team.add_hero(hero)
			if from_pool:
				_post_signing(team, hero)


# TUNE: before a season, an AI team swaps its weakest hero for a free agent
# whose outlook (Hero.outlook) is at least this much better, if the
# salary fits its budget. At most one swap per team.
const AI_UPGRADE_MARGIN := 1.0


## Good free agents don't sit unsigned for long: AI teams swap their
## weakest hero (not one drafted this offseason) for the best free agent if
## they're clearly better.
func _ai_upgrade_from_free_agents() -> void:
	var ai: Array[Team] = []
	for team in teams:
		if not team.is_player:
			ai.append(team)
	Draft._shuffle(ai, rng)
	for team in ai:
		_ai_swap_for_free_agent(team)


## Swaps one AI team's weakest hero for the best free agent, if they're
## clearly better and affordable. Returns whether it did.
func _ai_swap_for_free_agent(team: Team) -> bool:
	# Just-drafted heroes get a season to show what they can do.
	var weakest: Hero = null
	for hero in team.roster:
		if hero.contract != null and hero.contract.kind == Contract.Kind.ROOKIE and hero.contract.signed_season >= season:
			continue
		if weakest == null or hero.outlook() < weakest.outlook():
			weakest = hero
	var best: Hero = null
	for hero in free_agents:
		if best == null or hero.outlook() > best.outlook():
			best = hero
	if weakest == null or best == null or best.outlook() < weakest.outlook() + AI_UPGRADE_MARGIN:
		return false
	var weakest_salary := weakest.contract.salary if weakest.contract != null else 0
	if team.payroll() - weakest_salary + LeagueGenerator.salary_for(best) > LeagueRules.ai_payroll_budget(tier):
		return false
	team.remove_hero(weakest)
	make_free_agent(weakest, team)
	_ai_sign_free_agent(team, best)
	return true


## 1 to 3 seasons, never past the hero's retirement.
func _ai_contract_length(hero: Hero) -> int:
	return mini(rng.randi_range(1, 3), maxi(hero.max_contract_seasons(season, season), 1))


func _ai_sign_free_agent(team: Team, hero: Hero) -> void:
	free_agents.erase(hero)
	hero.contract = Contract.create(Contract.Kind.STANDARD, LeagueGenerator.salary_for(hero), _ai_contract_length(hero), season)
	team.add_hero(hero)
	_ai_lineups.erase(team)
	_trade_scale_key = ""
	_post_signing(team, hero)


# TUNE: the chance each regular-season week that an AI team signs a free
# agent. Pro League only.
const AI_SIGNING_CHANCE := 0.35


## In the Pro League, now and then an AI team signs a free agent during the
## season: for depth, if it has an open roster spot and there's someone as
## good as its weakest hero, or else in place of its weakest hero.
func _maybe_ai_signing() -> void:
	if tier != LeagueRules.Tier.PRO or rng.randf() >= AI_SIGNING_CHANCE:
		return
	var ai: Array[Team] = []
	for team in teams:
		if not team.is_player:
			ai.append(team)
	Draft._shuffle(ai, rng)
	# The first team with a move to make.
	for team in ai:
		if team.has_roster_space():
			var weakest := INF
			for other in team.roster:
				weakest = minf(weakest, other.overall_rating())
			var hero := _ai_free_agent_pick(team, weakest, LeagueRules.ai_payroll_budget(tier))
			if hero != null:
				_ai_sign_free_agent(team, hero)
				return
		if _ai_swap_for_free_agent(team):
			return


# Letting contracts run out, or a promotion's bigger fights, can leave the
# player short of heroes: sign new ones so they can field a full team.
func _fill_player_roster_to_fight_size() -> void:
	var team := player_team()
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	var seasoning := LeagueRules.fill_in_seasoning_range(tier)
	while team.roster_count() < fight_size() and team.has_roster_space():
		var hero := LeagueGenerator.generate_seasoned_hero(rng, rng.randi_range(seasoning.x, seasoning.y), used_names)
		hero.contract = Contract.create(Contract.Kind.STANDARD, LeagueGenerator.salary_for(hero), 2, season)
		team.add_hero(hero)


## Rounds won and lost by `team` across the post-season.
func post_season_rounds(team: Team) -> Vector2i:
	var result := Vector2i.ZERO
	if bracket == null:
		return result
	for match_ in bracket.all_matches():
		if match_.is_played and match_.involves(team):
			result += Vector2i(match_.rounds_won_by(team), match_.rounds_lost_by(team))
	return result


## The post-season match `team` lost, or null.
func elimination_match(team: Team) -> LeagueMatch:
	if bracket == null:
		return null
	for match_ in bracket.all_matches():
		if match_.is_played and match_.loser() == team:
			return match_
	return null


## Season awards, worked out from season stats. Each is
## {hero, team, value} (manager awards: {team, value}). Missing if nobody
## qualifies.
##   mvp            most match MVPs (damage breaks ties)
##   most_improved  biggest rise in impact per fight on last season
##                  (HeroSeasonStats.improvement, MIN_FIGHTS_FOR_AWARDS+)
##   defender       least damage taken per fight as the lead (MIN_FIGHTS_FOR_AWARDS+)
##   assister       most assist utility (EntityConfig.assist_utility)
##   attacker       most damage dealt
##   manager        best regular-season record
func season_awards() -> Dictionary:
	var awards := {}
	var heroes: Array[Dictionary] = []
	for team in teams:
		for hero in team.roster:
			heroes.append({"hero": hero, "team": team, "stats": hero.season_stats})
	var pick := func(score: Callable, qualifies: Callable) -> Dictionary:
		var best := {}
		var best_score := -INF
		for entry in heroes:
			if not qualifies.call(entry["stats"]):
				continue
			var s: float = score.call(entry["hero"], entry["stats"])
			if s > best_score:
				best_score = s
				best = entry
		return best
	var any := func(_s: HeroSeasonStats) -> bool: return true
	var mvp: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.mvps * 1_000_000.0 + s.damage_dealt, any)
	if not mvp.is_empty() and mvp["stats"].fights > 0:
		awards["mvp"] = {"hero": mvp["hero"], "team": mvp["team"]}
	var improved: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.improvement(),
		func(s: HeroSeasonStats) -> bool: return s.fights >= MIN_FIGHTS_FOR_AWARDS and s.last_impact >= 0.0)
	if not improved.is_empty() and improved["stats"].improvement() > 0.0:
		awards["most_improved"] = {"hero": improved["hero"], "team": improved["team"]}
	var defender: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return -s.avg_damage_taken_as_lead(),
		func(s: HeroSeasonStats) -> bool: return s.lead_fights >= MIN_FIGHTS_FOR_AWARDS)
	if not defender.is_empty():
		awards["defender"] = {"hero": defender["hero"], "team": defender["team"]}
	var support: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.assist_utility, any)
	if not support.is_empty() and support["stats"].assist_utility > 0.0:
		awards["assister"] = {"hero": support["hero"], "team": support["team"]}
	var damage: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.damage_dealt, any)
	if not damage.is_empty() and damage["stats"].damage_dealt > 0:
		awards["attacker"] = {"hero": damage["hero"], "team": damage["team"]}
	var table := standings()
	if not table.rows.is_empty():
		awards["manager"] = {"team": table.rows[0].team}
	return awards


## Fewest fights a hero needs to have led to win Defender of the Year.
const MIN_FIGHTS_FOR_AWARDS := 5


## The player's first pick in the coming draft (1-based), or 0 if they have
## none (traded it away) or the season isn't over.
func player_draft_pick() -> int:
	var picks := player_draft_picks()
	return picks[0] if not picks.is_empty() else 0


## Every pick the player owns in the coming draft (1-based), in order.
## Empty until the season is over, and after a promotion (no draft).
func player_draft_picks() -> Array[int]:
	var result: Array[int] = []
	if player_promoted():
		return result
	var order := draft_order()
	for i in order.size():
		if pick_owner(draft_pick(season, order[i])) == player_team():
			result.append(i + 1)
	return result


# ----- season stats -----

## The team a hero plays for, or null.
## Whether the player sees `hero`'s EXP and mastery progress: only for
## their own heroes.
func shows_progress(hero: Hero) -> bool:
	return team_of(hero) == player_team()


func team_of(hero: Hero) -> Team:
	for team in teams:
		if team.roster.has(hero):
			return team
	return null


## Leaders across the league this season: category -> {hero, team, value}.
## Categories: "damage" (total damage dealt), "mvps", "combo" (best combo).
## A category is missing until someone has a non-zero value.
func league_leaders() -> Dictionary:
	var getters := {
		"damage": func(s: HeroSeasonStats) -> int: return s.damage_dealt,
		"mvps": func(s: HeroSeasonStats) -> int: return s.mvps,
		"combo": func(s: HeroSeasonStats) -> int: return s.best_combo,
	}
	var leaders := {}
	for category in getters:
		var best_value := 0
		for team in teams:
			for hero in team.roster:
				var value: int = getters[category].call(hero.season_stats)
				if value > best_value:
					best_value = value
					leaders[category] = {"hero": hero, "team": team, "value": value}
	return leaders


## The most recently finished set of matches (last week, or the last
## post-season round), and a label for it. Empty before week 1 is played.
func last_results() -> Dictionary:
	if bracket != null:
		var finished := bracket.rounds.size() - (0 if bracket.is_current_round_complete() else 1)
		if finished > 0:
			var round_matches: Array[LeagueMatch] = []
			round_matches.assign(bracket.rounds[finished - 1])
			return {"label": bracket.round_name(finished - 1), "matches": round_matches}
		return {"label": "Week %d" % schedule.week_count(), "matches": schedule.matches_in_week(schedule.week_count())}
	if current_week > 1:
		return {"label": "Week %d" % (current_week - 1), "matches": schedule.matches_in_week(current_week - 1)}
	return {"label": "", "matches": [] as Array[LeagueMatch]}


# ----- injuries -----

# TUNE: after each match, the chance a hero who fought gets hurt: a little
# for showing up, plus more for each full health bar of damage they took
# (CombatStats.max_health), capped. An injured hero misses 1-3 weeks
# (post-season rounds count as weeks) and is healed by the next season.
const INJURY_BASE_CHANCE := 0.008
const INJURY_CHANCE_PER_HEALTH := 0.025
const INJURY_MAX_CHANCE := 0.07
const INJURY_WEEKS := Vector2i(1, 3)


func is_injured(hero: Hero) -> bool:
	return hero.injured_until_day > match_day


## Matches an injured hero still has to miss (0 if healthy). On the day
## they got hurt, that day's match is already behind them.
func injury_weeks_left(hero: Hero) -> int:
	var left := hero.injured_until_day - match_day
	if hero.injured_on_day == match_day:
		left -= 1
	return maxi(left, 0) if is_injured(hero) else 0


## "Out 2 weeks", or "" if healthy.
func injury_text(hero: Hero) -> String:
	var weeks := injury_weeks_left(hero)
	if weeks <= 0:
		return ""
	return "Out 1 week" if weeks == 1 else "Out %d weeks" % weeks


func _roll_injuries(box: BoxScore) -> void:
	if not LeagueRules.has_injuries(tier):
		return
	for line in box.lines:
		var hero := line.hero
		if is_injured(hero):
			continue
		var health := float(hero.max_health())
		var chance := minf(INJURY_BASE_CHANCE + INJURY_CHANCE_PER_HEALTH * line.damage_taken / health, INJURY_MAX_CHANCE)
		if rng.randf() >= chance:
			continue
		var weeks := rng.randi_range(INJURY_WEEKS.x, INJURY_WEEKS.y)
		# Misses the next `weeks` match days.
		hero.injured_until_day = match_day + 1 + weeks
		hero.injured_on_day = match_day
		_ai_lineups.erase(line.team)


# ----- draft class and hype -----

# TUNE: how far the scouts' read on a prospect is off: usually within
# HYPE_NOISE of their true value, but HYPE_MISS_CHANCE of prospects are
# misjudged badly (a dud talked up, or a gem overlooked).
const HYPE_NOISE := 0.1
const HYPE_MISS_CHANCE := 0.12
const HYPE_MISS_RANGE := Vector2(0.65, 1.4)


## Makes the coming draft's prospects when the season starts, and lines up
## the stories that run until the draft (the scouts' top prospects, risers,
## a sleeper and a faller).
func _make_draft_class() -> void:
	draft_hype.clear()
	_hype_batches.clear()
	var used_names := {}
	for team in teams:
		for hero in team.roster:
			used_names[hero.hero_name] = true
	for hero in free_agents:
		used_names[hero.hero_name] = true
	var generational := is_generational_draft(season)
	draft = Draft.create(teams.size(), season, rng, used_names, generational)
	for hero in draft.prospects:
		var read := rng.randf_range(1.0 - HYPE_NOISE, 1.0 + HYPE_NOISE)
		if rng.randf() < HYPE_MISS_CHANCE:
			read *= rng.randf_range(HYPE_MISS_RANGE.x, HYPE_MISS_RANGE.y)
		draft_hype[hero] = Draft.value_of(hero) * read
	var hyped := draft.prospects.duplicate()
	hyped.sort_custom(func(a: Hero, b: Hero) -> bool: return draft_hype[a] > draft_hype[b])

	# Before week 1: the top three. Nothing names a prospect's stars:
	# only scouting shows them.
	if generational:
		_post_news(NewsKind.DRAFT_BUZZ, "Scouts say this season's draft class is a generational one, the deepest in years.")
	_post_news(NewsKind.DRAFT_BUZZ, "Scouts call %s the prize of the class." % _hero_text(hyped[0]), hyped[0])
	for hero: Hero in hyped.slice(1, 3):
		_post_news(NewsKind.DRAFT_BUZZ, "%s is expected to go early in the draft." % _hero_text(hero), hero)
	# Spread over the season: risers from the next few, a sleeper the scouts
	# rate low but rate well underneath (usually right), and a faller from
	# the middle of the board.
	var risers := hyped.slice(3, 7)
	var rest := hyped.slice(7)
	var sleeper: Hero = rest[rng.randi() % rest.size()]
	if rng.randf() < 0.6:
		for hero in rest:
			if Draft.value_of(hero) > Draft.value_of(sleeper):
				sleeper = hero
	var faller: Hero = hyped[rng.randi_range(3, mini(8, hyped.size() - 1))]
	risers.erase(faller)
	# [hero, story, good news?]
	var stories: Array = []
	for hero in risers:
		stories.append([hero, "%s has been rising up draft boards.", true])
	stories.insert(stories.size() / 2, [sleeper, "One scout calls %s the sleeper of the draft.", true])
	stories.append([faller, "Scouts are cooling on %s: questions about their ceiling.", false])
	for i in schedule.week_count() + Bracket.rounds_for(playoff_teams()):
		_hype_batches.append([])
	for i in stories.size():
		_hype_batches[(i + 1) * _hype_batches.size() / stories.size() - 1].append(stories[i])


## Runs the draft stories for the match day just played.
func _post_hype_batch() -> void:
	if _hype_batches.is_empty():
		return
	for story in _hype_batches.pop_front():
		_post_news(NewsKind.DRAFT_BUZZ, story[1] % _hero_text(story[0]), story[0], null, story[2])


# ----- news -----

# TUNE: the most heroes a match day's news says are rising, and falling.
const STOCK_NEWS_PER_DAY := 2


## Whether the news covers `kind` in this league: not trade stock or free
## agents before the player can use them.
func news_covers(kind: NewsKind) -> bool:
	match kind:
		NewsKind.TRADE_STOCK:
			return trading_unlocked()
		NewsKind.FREE_AGENT:
			return free_agents_unlocked()
	return true


## Dated now: the week, post-season round, "Preseason" or "Offseason".
func _post_news(kind: NewsKind, text: String, hero: Hero = null, team: Team = null, good := true) -> void:
	if not news_covers(kind):
		return
	var when := "Offseason"
	if _preseason:
		when = "Preseason"
	elif phase == Phase.REGULAR_SEASON:
		when = "Week %d" % current_week
	elif phase == Phase.POST_SEASON:
		when = bracket.round_name(bracket.current_round_index())
	news.append({"season": season, "when": when, "kind": kind, "text": text, "hero": hero, "team": team, "good": good})


func _post_signing(team: Team, hero: Hero) -> void:
	_post_news(NewsKind.FREE_AGENT, "The %s signed %s: %s at %s a season." % [team.team_name, _hero_text(hero),
		"1 season" if hero.contract.length == 1 else "%d seasons" % hero.contract.length, UIStyle.money(hero.contract.salary)], hero, team)


## Heroes whose trade value has started rising or falling on recent form
## (Hero.form_trend), the clearest cases first. Each is news once, until
## their form settles or turns.
func _post_stock_news() -> void:
	for trend: int in [1, -1]:
		var moving: Array[Hero] = []
		for team in teams:
			for hero in team.roster:
				if hero.form_trend() == trend and _stock_news.get(hero, 0) != trend:
					moving.append(hero)
				elif hero.form_trend() == 0:
					_stock_news.erase(hero)
		moving.sort_custom(func(a: Hero, b: Hero) -> bool: return absf(a.form()) > absf(b.form()))
		for hero in moving.slice(0, STOCK_NEWS_PER_DAY):
			_stock_news[hero] = trend
			_post_news(NewsKind.TRADE_STOCK, "%s is %s: trade value %s to %s." % [_hero_text(hero),
				"playing well" if trend > 0 else "struggling", "up" if trend > 0 else "down",
				ValueGems.text(hero_gems(hero))], hero, team_of(hero), trend > 0)


## "Nova Fist (Zoner)"
static func _hero_text(hero: Hero) -> String:
	return "%s (%s)" % [hero.hero_name, hero.type_text()]


# ----- free agency -----

# TUNE: a new league starts with this many unsigned heroes (seasoning in
# LeagueRules.free_agent_seasoning_range), so the Free Agents list isn't empty.
# Each new season tops the pool back up to this many if AI teams emptied it.
const FREE_AGENT_SEED_COUNT := 10
# TUNE: the pool keeps its best this many heroes between seasons; the rest
# leave the league.
const FREE_AGENT_POOL_MAX := 30
# TUNE: an AI team filling its roster signs the best free agent it can
# afford rated at most this far below its heroes' average rating, rather
# than a new hero.
const AI_FREE_AGENT_RATING_GAP := 1.5
# TUNE: the injured (who only play when the team has nobody else) fight
# with this share of their health and damage (EntityConfig.injured).
const INJURY_MULTIPLIER := 0.7


## The season a free agent signed now starts playing: this one, or the
## next during the offseason.
func signing_start() -> int:
	return season + 1 if phase == Phase.SEASON_OVER else season


## "Season 4". A promoted player's next season is their new league's first:
## "Pro League Season 1".
func season_text(season_: int) -> String:
	if player_promoted() and season_ > season:
		return "%s Season %d" % [LeagueRules.display_name(next_season_tier()), season_ - season]
	return "Season %d" % season_


## The one-time fee to sign a free agent now (Finances.signing_fee).
func free_agent_fee(hero: Hero) -> int:
	return Finances.signing_fee(hero)


## What a free agent asks per season for `length` seasons.
func free_agent_salary(hero: Hero, length: int) -> int:
	return ContractRules.extension_salary(hero, length)


## Free agents, best first.
func free_agents_by_rating() -> Array[Hero]:
	var list := free_agents.duplicate()
	list.sort_custom(func(a: Hero, b: Hero) -> bool: return a.overall_rating() > b.overall_rating())
	return list


## Whether the player can sign free agents in this league
## (LeagueRules.FREE_AGENTS_UNLOCK_IN). AI teams always can.
func free_agents_unlocked() -> bool:
	return LeagueRules.free_agents_unlocked(tier)


## Why the player can't sign `hero` for `length` seasons, or "".
func sign_blocked_reason(hero: Hero, length: int) -> String:
	var team := player_team()
	if not free_agents_unlocked():
		return "Free agents unlock in the %s" % LeagueRules.display_name(LeagueRules.FREE_AGENTS_UNLOCK_IN)
	if not free_agents.has(hero):
		return "Not a free agent"
	if not team.has_roster_space():
		return "Your roster is full"
	if length > hero.max_contract_seasons(signing_start(), season):
		return "Retiring" if hero.max_contract_seasons(signing_start(), season) == 0 else "Retires before then"
	var fee := free_agent_fee(hero)
	if fee > money:
		return "Not enough money: the signing fee is %s, you have %s" % [UIStyle.money(fee), UIStyle.money(money)]
	return ""


## Signs a free agent to the player's team for `length` seasons, starting
## now (next season, in the offseason). Returns false if not allowed.
func sign_free_agent(hero: Hero, length: int) -> bool:
	if not ContractRules.EXTENSION_LENGTHS.has(length) or sign_blocked_reason(hero, length) != "":
		return false
	var team := player_team()
	var salary := free_agent_salary(hero, length)
	money -= free_agent_fee(hero)
	free_agents.erase(hero)
	hero.contract = Contract.create(Contract.Kind.STANDARD, salary, length, signing_start())
	hero.next_contract = null
	team.add_hero(hero)
	_post_signing(team, hero)
	return true


## The free agent an AI team signs to fill a spot: the best it can afford
## rated at least `min_rating`. Null if none fits.
func _ai_free_agent_pick(team: Team, min_rating: float, cap: int) -> Hero:
	var best: Hero = null
	var room := cap - team.payroll()
	for hero in free_agents:
		if hero.overall_rating() < min_rating:
			continue
		if LeagueGenerator.salary_for(hero) > room:
			continue
		if best == null or hero.overall_rating() > best.overall_rating():
			best = hero
	return best


func _seed_free_agents(count := FREE_AGENT_SEED_COUNT) -> void:
	var used_names := {}
	for team in teams:
		for hero in team.roster:
			used_names[hero.hero_name] = true
	for hero in free_agents:
		used_names[hero.hero_name] = true
	var seasoning := LeagueRules.free_agent_seasoning_range(tier)
	for i in count:
		var hero := LeagueGenerator.generate_seasoned_hero(rng, rng.randi_range(seasoning.x, seasoning.y), used_names)
		make_free_agent(hero)


## Between seasons: the weakest free agents leave the league if the pool is too big,
## and new journeymen join if it's too small.
func _refresh_free_agents() -> void:
	if free_agents.size() > FREE_AGENT_POOL_MAX:
		free_agents.sort_custom(func(a: Hero, b: Hero) -> bool: return a.outlook() > b.outlook())
		free_agents = free_agents.slice(0, FREE_AGENT_POOL_MAX)
	elif free_agents.size() < FREE_AGENT_SEED_COUNT:
		_seed_free_agents(FREE_AGENT_SEED_COUNT - free_agents.size())


## The draft buzz about a prospect so far: {stories: Array[String] (oldest
## first), good: bool (any good word)}. Empty stories if nobody's said a
## thing.
func draft_buzz(hero: Hero) -> Dictionary:
	var stories: Array[String] = []
	var good := false
	for item in news:
		if item["kind"] != NewsKind.DRAFT_BUZZ or item["hero"] != hero:
			continue
		stories.append("%s: %s" % [item["when"], item["text"]])
		good = good or item["good"]
	return {"stories": stories, "good": good}


# ----- trades -----

## Who owns each traded pick: DraftPick -> owner. Picks missing from it
## belong to their original team. Picks from finished drafts are dropped
## when a season starts.
var draft_pick_owner := {}
## season -> {Team -> DraftPick}: one pick object per season and team.
var _draft_picks := {}
## season -> whether that draft is a generational one (rolled the first
## time anyone asks, which is FUTURE_PICK_SEASONS ahead of time).
var _generational_drafts := {}
# TUNE: picks can be traded for this many future drafts (besides the
# coming one).
const FUTURE_PICK_SEASONS := 2
# TUNE: the chance a draft is a generational one: a deeper class, with
# more generational prospects (Draft.GENERATIONAL_CLASS_CHANCE).
const GENERATIONAL_DRAFT_CHANCE := 0.15

# TUNE: how AI teams value heroes in a trade: their outlook
# (Hero.outlook), plus TRADE_FORM_WEIGHT times their recent form
# (Hero.form), less one point per TRADE_SALARY_PER_POINT they're overpaid
# against their market salary, less these for an injury and for a contract
# that ends before next season.
const TRADE_FORM_WEIGHT := 1.5
const TRADE_SALARY_PER_POINT := 30
const TRADE_INJURY_PENALTY := 1.0
const TRADE_EXPIRING_PENALTY := 2.0
# TUNE: value gems (mockup 13) are judged against the rest of the league:
# the weakest hero or pick in the league is worth TRADE_MIN_GEMS, the
# league's best hero TRADE_MAX_GEMS. Between, gems curve up by
# TRADE_GEM_CURVE, so stars are worth more than the sum of lesser heroes:
# three scrubs don't buy a star.
const TRADE_MIN_GEMS := 0.5
const TRADE_GEM_CURVE := 1.4
const TRADE_MAX_GEMS := 5.0
# TUNE: a draft pick is worth its expected prospect, less this for the
# risk of an unproven rookie.
const TRADE_PICK_DISCOUNT := 1.0
# TUNE: a future pick: nobody knows where it'll land, so its slot drifts
# toward the middle of the round by this much per season ahead (all the
# way after two), and it loses this much value per season ahead.
const TRADE_FUTURE_PICK_BLEND := 0.5
const TRADE_FUTURE_PICK_DISCOUNT := 0.4
# TUNE: the chance an AI team accepts, by how many gems it comes out ahead
# (what it gets less what it gives): none at TRADE_ACCEPT_GEMS.x or less,
# certain at TRADE_ACCEPT_GEMS.y or more, smooth between.
const TRADE_ACCEPT_GEMS := Vector2(-0.75, 0.75)
# TUNE: the chance each week that two AI teams make a trade.
const AI_TRADE_CHANCE := 0.12
# TUNE: the chance each regular-season week that an AI team offers the
# player a trade. The AI asks for one of the player's heroes and offers a
# package worth a little less to it: it comes out AI_OFFER_EDGE gems ahead
# (about what it would accept the other way round).
const AI_OFFER_CHANCE := 0.15
const AI_OFFER_EDGE := Vector2(0.1, 0.6)
# TUNE: AI offers don't include heroes worth less than this.
const AI_OFFER_MIN_HERO_GEMS := 0.75
# TUNE: AI teams only ask for heroes worth at least this.
const AI_OFFER_MIN_TARGET_GEMS := 1.0
## A trade an AI team has offered the player, waiting for an answer (the
## hub asks): {team, give_heroes, give_picks (what the AI gives),
## get_heroes, get_picks (what it wants from the player)}. Empty if none.
## Lasts until the week moves on.
var trade_offer := {}
## Picks valued by expected prospect, for normal and generational drafts:
## generational (bool) -> Array[float], index (pick number - 1) -> value.
var _pick_value_curves := {}
## The gem scale (Vector2: zero-gem value, five-gem value), cached until the
## week moves on or rosters change (_trade_scale_key).
var _trade_scale := Vector2.ZERO
var _trade_scale_key := ""


## Whether this league has trades at all (LeagueRules.TRADING_UNLOCKS_IN).
func trading_unlocked() -> bool:
	return LeagueRules.trading_unlocked(tier)


## Trades are closed during the post-season, and in leagues without them.
func trades_open() -> bool:
	return trading_unlocked() and phase != Phase.POST_SEASON


## The pick object for `original`'s pick in `season_`'s draft.
func draft_pick(season_: int, original: Team) -> DraftPick:
	if not _draft_picks.has(season_):
		_draft_picks[season_] = {}
	var by_team: Dictionary = _draft_picks[season_]
	if not by_team.has(original):
		by_team[original] = DraftPick.create(season_, original)
	return by_team[original]


## Whether `season_`'s draft is a generational one. Rolled the first time
## it's asked.
func is_generational_draft(season_: int) -> bool:
	if not _generational_drafts.has(season_):
		_generational_drafts[season_] = rng.randf() < GENERATIONAL_DRAFT_CHANCE
	return _generational_drafts[season_]


## The drafts whose picks can be traded now: the coming one until it
## starts, and the next FUTURE_PICK_SEASONS. None during the post-season, or
## once the player's been promoted out of this league.
func tradable_pick_seasons() -> Array[int]:
	var result: Array[int] = []
	if not trades_open() or player_promoted():
		return result
	if phase == Phase.REGULAR_SEASON or (not draft.has_started() and offseason_step == OffseasonStep.CONTRACTS):
		result.append(season)
	for ahead in range(1, FUTURE_PICK_SEASONS + 1):
		result.append(season + ahead)
	return result


func pick_tradable(pick: DraftPick) -> bool:
	return tradable_pick_seasons().has(pick.season)


## Who owns `pick`.
func pick_owner(pick: DraftPick) -> Team:
	return draft_pick_owner.get(pick, pick.original)


## The tradable picks `team` owns: soonest draft first, own pick first.
func picks_owned_by(team: Team) -> Array[DraftPick]:
	var result: Array[DraftPick] = []
	for season_ in tradable_pick_seasons():
		var own := draft_pick(season_, team)
		if pick_owner(own) == team:
			result.append(own)
		for original in teams:
			if original != team and pick_owner(draft_pick(season_, original)) == team:
				result.append(draft_pick(season_, original))
	return result


## Seasons until `pick`'s draft: 0 for the coming one.
func seasons_ahead(pick: DraftPick) -> int:
	return pick.season - season


## Where `pick` lands: the real slot once the season's over, otherwise a
## projection from this season's standings (worst record picks first).
func projected_pick_number(pick: DraftPick) -> int:
	if phase == Phase.SEASON_OVER and pick.season == season:
		return draft_order().find(pick.original) + 1
	return teams.size() - standings().rank_of(pick.original) + 1


## Whether `pick`'s slot is still a guess.
func pick_is_projection(pick: DraftPick) -> bool:
	return pick.season != season or not pick_order_set()


## "Pick 4", "Season 2 pick" or "Season 3 pick (via Owls)".
func pick_text(pick: DraftPick, owner: Team) -> String:
	var title := ("Pick %d" % projected_pick_number(pick)) if not pick_is_projection(pick) else "Season %d pick" % pick.season
	if pick.original != owner:
		title += " (via %s)" % UIStyle.short_team_name(pick.original)
	return title


## "Order not set · projected #12–15", "Season 3 draft", or "2 seasons
## away", with "· Generational class" for a generational draft.
func pick_subtitle(pick: DraftPick) -> String:
	var text := ""
	var ahead := seasons_ahead(pick)
	if ahead > 0:
		text = "Next season's draft" if ahead == 1 else "%d seasons away" % ahead
	elif pick_order_set():
		text = "Season %d draft" % pick.season
	else:
		var r := projected_pick_range(pick)
		text = "Order not set · projected #%d–%d" % [r.x, r.y]
	if is_generational_draft(pick.season):
		text += " · Generational class"
	return text


## How much a team values a hero in a trade (before replacement).
func trade_value(hero: Hero) -> float:
	var value := hero.outlook() + TRADE_FORM_WEIGHT * hero.form()
	var contract := hero.contract_for_season(signing_start())
	if contract == null:
		value -= TRADE_EXPIRING_PENALTY
	else:
		var market := LeagueGenerator.salary_for(hero)
		value -= float(contract.salary - market) / TRADE_SALARY_PER_POINT
	if is_injured(hero):
		value -= TRADE_INJURY_PENALTY
	return value


## The gem scale: x is the trade value worth TRADE_MIN_GEMS (the league's
## weakest hero or pick), y the value worth TRADE_MAX_GEMS (its best hero).
func _gem_scale() -> Vector2:
	var key := "%d:%d:%d" % [season, phase, match_day]
	if key == _trade_scale_key:
		return _trade_scale
	var values: Array[float] = []
	for team in teams:
		for hero in team.roster:
			values.append(trade_value(hero))
	if values.is_empty():
		return Vector2(0.0, 1.0)
	var top: float = values.max()
	for season_ in tradable_pick_seasons():
		for original in teams:
			values.append(_pick_trade_value(draft_pick(season_, original)))
	var bottom: float = values.min()
	_trade_scale = Vector2(bottom, maxf(top, bottom + 1.0))
	_trade_scale_key = key
	return _trade_scale


## Value gems (TRADE_MIN_GEMS-5, unrounded) for a trade value.
func _gems_for(value: float) -> float:
	var scale := _gem_scale()
	var x := clampf((value - scale.x) / (scale.y - scale.x), 0.0, 1.0)
	return lerpf(TRADE_MIN_GEMS, TRADE_MAX_GEMS, pow(x, TRADE_GEM_CURVE))


## A hero's trade value in gems (TRADE_MIN_GEMS-5, unrounded).
func hero_gems(hero: Hero) -> float:
	return _gems_for(trade_value(hero))


## The value of the `number`th pick: the expected `number`th-best prospect
## (of a generational class if `generational`).
func _pick_value(number: int, generational := false) -> float:
	if not _pick_value_curves.has(generational):
		# Sample classes from their own RNG, so the league's isn't disturbed.
		var sample_rng := RandomNumberGenerator.new()
		sample_rng.seed = seed_value + (7920 if generational else 7919)
		var samples := 6
		var values: Array[float] = []
		for i in samples:
			var heroes: Array[Hero] = []
			for j in Draft.class_size(teams.size()):
				heroes.append(Draft.generate_prospect(sample_rng, {}, generational))
			heroes.sort_custom(func(a: Hero, b: Hero) -> bool: return Draft.value_of(a) > Draft.value_of(b))
			for j in heroes.size():
				var v := heroes[j].outlook() / samples
				if i == 0:
					values.append(v)
				else:
					values[j] += v
		_pick_value_curves[generational] = values
	var curve: Array[float] = _pick_value_curves[generational]
	return curve[clampi(number - 1, 0, curve.size() - 1)]


## What a team gives `pick` in a trade (like trade_value for a hero): the
## prospect expected at its slot, less the rookie risk; a future pick's
## slot drifts toward the middle and it's discounted per season ahead.
func _pick_trade_value(pick: DraftPick) -> float:
	var generational := is_generational_draft(pick.season)
	var value := _pick_value(projected_pick_number(pick), generational)
	var ahead := seasons_ahead(pick)
	if ahead > 0:
		var middle := _pick_value((teams.size() + 1) / 2, generational)
		value = lerpf(value, middle, minf(1.0, ahead * TRADE_FUTURE_PICK_BLEND)) - ahead * TRADE_FUTURE_PICK_DISCOUNT
	return value - TRADE_PICK_DISCOUNT


## A draft pick's trade value in gems.
func pick_gems(pick: DraftPick) -> float:
	return _gems_for(_pick_trade_value(pick))


## Whether the draft order is set yet (picks show projections until then).
func pick_order_set() -> bool:
	return phase == Phase.SEASON_OVER


## Where a pick is projected to land, as a range (pick_order_set: exact).
func projected_pick_range(pick: DraftPick) -> Vector2i:
	var number := projected_pick_number(pick)
	if not pick_is_projection(pick):
		return Vector2i(number, number)
	return Vector2i(maxi(number - 1, 1), mini(number + 2, teams.size()))


## Total gems of one side of a trade.
func trade_side_gems(heroes: Array[Hero], picks: Array[DraftPick]) -> float:
	var total := 0.0
	for hero in heroes:
		total += hero_gems(hero)
	for pick in picks:
		total += pick_gems(pick)
	return total


## Why a trade between the player and `partner` can't happen, or "".
## `give`/`get` are the player's side and the partner's side: heroes, and
## picks by the team they came from.
func trade_blocked_reason(partner: Team, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> String:
	var player := player_team()
	if not trading_unlocked():
		return "Trading unlocks in the %s" % LeagueRules.display_name(LeagueRules.TRADING_UNLOCKS_IN)
	if not trades_open():
		return "Trades reopen after the post-season"
	if partner == null or partner == player:
		return "Pick a team to trade with"
	if give_heroes.is_empty() and give_picks.is_empty() and get_heroes.is_empty() and get_picks.is_empty():
		return "Pick heroes or draft picks to trade"
	for pick in give_picks + get_picks:
		if not pick_tradable(pick):
			return "That draft pick can't be traded now"
	for hero in give_heroes:
		if not player.roster.has(hero):
			return "%s isn't on your team" % hero.hero_name
	for hero in get_heroes:
		if not partner.roster.has(hero):
			return "%s isn't on the %s" % [hero.hero_name, partner.team_name]
	for pick in give_picks:
		if pick_owner(pick) != player:
			return "You don't own that pick"
	for pick in get_picks:
		if pick_owner(pick) != partner:
			return "They don't own that pick"
	var reason := _side_blocked_reason(player, give_heroes, get_heroes, true)
	if reason != "":
		return reason
	return _side_blocked_reason(partner, get_heroes, give_heroes, false)


## Roster size after a team sends `out` and takes `in_`. (No cap: the
## player pays whatever salaries they hold at payday.)
func _side_blocked_reason(team: Team, out: Array[Hero], in_: Array[Hero], is_player: bool) -> String:
	var who := "You" if is_player else "The %s" % team.team_name
	var size := team.roster_count() - out.size() + in_.size()
	if size > Team.MAX_ROSTER:
		return "%s would have too many heroes (%d / %d)" % [who, size, Team.MAX_ROSTER]
	var minimum := fight_size()
	if size < minimum:
		return "%s need at least %d heroes" % [who, minimum] if is_player else "%s needs at least %d heroes" % [who, minimum]
	return ""


## How many gems the partner comes out ahead (what it gets less what it
## gives up).
func trade_gain_for(_partner: Team, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> float:
	return trade_side_gems(give_heroes, give_picks) - trade_side_gems(get_heroes, get_picks)


## The chance the partner accepts (0-1), from how far ahead it comes out.
func trade_accept_chance(partner: Team, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> float:
	if _declined_offers.has(_offer_key(partner, give_heroes, give_picks, get_heroes, get_picks)):
		return 0.0
	var gain := trade_gain_for(partner, give_heroes, give_picks, get_heroes, get_picks)
	return smoothstep(TRADE_ACCEPT_GEMS.x, TRADE_ACCEPT_GEMS.y, gain)


## An offer turned down stays turned down until the week moves on.
var _declined_offers := {}


static func _offer_key(partner: Team, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> String:
	var ids: Array[String] = [partner.team_name]
	for list in [give_heroes, get_heroes]:
		var part: Array[String] = []
		for hero: Hero in list:
			part.append(str(hero.id))
		part.sort()
		ids.append(",".join(part))
	for list in [give_picks, get_picks]:
		var part: Array[String] = []
		for pick: DraftPick in list:
			part.append("%d:%s" % [pick.season, pick.original.team_name])
		part.sort()
		ids.append(",".join(part))
	return "|".join(ids)


## Offers a trade to `partner`. Returns {accepted: bool, quote: String (the
## manager's answer when they decline), message: String (why it couldn't
## be offered, if it couldn't)}.
func propose_trade(partner: Team, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> Dictionary:
	var reason := trade_blocked_reason(partner, give_heroes, give_picks, get_heroes, get_picks)
	if reason != "":
		return {"accepted": false, "quote": "", "message": reason}
	var chance := trade_accept_chance(partner, give_heroes, give_picks, get_heroes, get_picks)
	if rng.randf() >= chance:
		_declined_offers[_offer_key(partner, give_heroes, give_picks, get_heroes, get_picks)] = true
		return {"accepted": false, "quote": _decline_quote(chance, give_heroes, give_picks, get_heroes, get_picks), "message": ""}
	_make_trade(player_team(), partner, give_heroes, give_picks, get_heroes, get_picks)
	return {"accepted": true, "quote": "", "message": ""}


## What the other manager says when they turn an offer down.
func _decline_quote(chance: float, give_heroes: Array[Hero], give_picks: Array[DraftPick],
		get_heroes: Array[Hero], get_picks: Array[DraftPick]) -> String:
	if give_heroes.is_empty() and give_picks.is_empty():
		return "You want us to just give that away? No thanks."
	var star: Hero = null
	for hero in get_heroes:
		if star == null or hero_gems(hero) > hero_gems(star):
			star = hero
	var offered := ""
	if give_heroes.size() == 1 and give_picks.is_empty():
		offered = give_heroes[0].hero_name
	elif give_heroes.is_empty() and give_picks.size() == 1:
		offered = "That pick"
	if star != null and hero_gems(star) >= 4.0 and offered != "":
		return "%s alone isn't enough for a superstar like %s." % [offered, star.hero_name]
	if chance >= 0.35:
		return "It's close. Add a little more and we can talk."
	if star != null and offered != "":
		return "%s alone isn't enough for %s." % [offered, star.hero_name]
	return "That's not enough for us. We'd need a lot more back."


## Swaps the heroes and picks.
func _make_trade(a: Team, b: Team, a_heroes: Array[Hero], a_picks: Array[DraftPick],
		b_heroes: Array[Hero], b_picks: Array[DraftPick]) -> void:
	for hero in a_heroes:
		a.remove_hero(hero)
		_player_lineup.erase(hero)
	for hero in b_heroes:
		b.remove_hero(hero)
		_player_lineup.erase(hero)
	for hero in a_heroes:
		b.add_hero(hero)
	for hero in b_heroes:
		a.add_hero(hero)
	for pick in a_picks:
		draft_pick_owner[pick] = b
	for pick in b_picks:
		draft_pick_owner[pick] = a
	_ai_lineups.erase(a)
	_ai_lineups.erase(b)
	_trade_scale_key = ""


## Now and then two AI teams make a trade of about even value: a hero or
## a draft pick each (any mix).
func _maybe_ai_trade() -> void:
	if not trades_open() or rng.randf() >= AI_TRADE_CHANCE:
		return
	var ai: Array[Team] = []
	for team in teams:
		if not team.is_player:
			ai.append(team)
	for attempt in 10:
		var a: Team = ai[rng.randi() % ai.size()]
		var b: Team = ai[rng.randi() % ai.size()]
		if a == b:
			continue
		var a_side := _random_trade_piece(a)
		var b_side := _random_trade_piece(b)
		if a_side.is_empty() or b_side.is_empty():
			continue
		var a_heroes: Array[Hero] = a_side[0]
		var a_picks: Array[DraftPick] = a_side[1]
		var b_heroes: Array[Hero] = b_side[0]
		var b_picks: Array[DraftPick] = b_side[1]
		if absf(trade_side_gems(a_heroes, a_picks) - trade_side_gems(b_heroes, b_picks)) > 0.4:
			continue
		if _side_blocked_reason(a, a_heroes, b_heroes, false) != "" or _side_blocked_reason(b, b_heroes, a_heroes, false) != "":
			continue
		_make_trade(a, b, a_heroes, a_picks, b_heroes, b_picks)
		return


## One random thing `team` could trade: [heroes, picks] holding a single
## hero or a single tradable pick it owns. Empty if it has neither.
func _random_trade_piece(team: Team) -> Array:
	var picks := picks_owned_by(team)
	var count := team.roster.size() + picks.size()
	if count == 0:
		return []
	var i := rng.randi() % count
	var heroes: Array[Hero] = []
	var chosen_picks: Array[DraftPick] = []
	if i < team.roster.size():
		heroes.append(team.roster[i])
	else:
		chosen_picks.append(picks[i - team.roster.size()])
	return [heroes, chosen_picks]


## Now and then an AI team offers the player a trade (trade_offer): one of
## the player's heroes for a hero, a hero and its pick, or just its pick.
func _maybe_offer_trade() -> void:
	if not trades_open() or rng.randf() >= AI_OFFER_CHANCE:
		return
	var player := player_team()
	var wanted: Array[Hero] = []
	for hero in player.roster:
		if hero_gems(hero) >= AI_OFFER_MIN_TARGET_GEMS:
			wanted.append(hero)
	if wanted.is_empty():
		return
	var ai: Array[Team] = []
	for team in teams:
		if not team.is_player:
			ai.append(team)
	for attempt in 20:
		var team: Team = ai[rng.randi() % ai.size()]
		var target: Hero = wanted[rng.randi() % wanted.size()]
		var ask: Array[Hero] = [target]
		# Its own picks it still holds, one at a time.
		var own_picks: Array[DraftPick] = []
		for pick in picks_owned_by(team):
			if pick.original == team:
				own_picks.append(pick)
		var options: Array = []
		for hero in team.roster:
			options.append([[hero], []])
			for pick in own_picks:
				options.append([[hero], [pick]])
		for pick in own_picks:
			options.append([[], [pick]])
		Draft._shuffle(options, rng)
		for option: Array in options:
			var heroes: Array[Hero] = []
			heroes.assign(option[0])
			var picks: Array[DraftPick] = []
			picks.assign(option[1])
			# No throw-ins the player wouldn't want anyway.
			if heroes.any(func(h: Hero) -> bool: return hero_gems(h) < AI_OFFER_MIN_HERO_GEMS):
				continue
			var offered := trade_side_gems(heroes, picks)
			var gain := hero_gems(target) - offered
			if offered <= 0.0 or gain < AI_OFFER_EDGE.x or gain > AI_OFFER_EDGE.y:
				continue
			if trade_blocked_reason(team, ask, [] as Array[DraftPick], heroes, picks) != "":
				continue
			trade_offer = {"team": team, "give_heroes": heroes, "give_picks": picks,
				"get_heroes": ask, "get_picks": [] as Array[DraftPick]}
			return


## The player takes the AI's offer. Returns false if it can't go through
## any more (then the offer is dropped).
func accept_trade_offer() -> bool:
	if trade_offer.is_empty():
		return false
	var offer := trade_offer
	trade_offer = {}
	var team: Team = offer["team"]
	if trade_blocked_reason(team, offer["get_heroes"], offer["get_picks"], offer["give_heroes"], offer["give_picks"]) != "":
		return false
	_make_trade(player_team(), team, offer["get_heroes"], offer["get_picks"], offer["give_heroes"], offer["give_picks"])
	return true


func decline_trade_offer() -> void:
	trade_offer = {}


# ----- money -----

## Pays the player for a match they played: match pay and its bonuses, plus
## one for a post-season win.
func _pay_player_for(match_: LeagueMatch) -> void:
	var player := player_team()
	if not match_.involves(player) or _earnings.has(match_):
		return
	var pay := Finances.match_pay(match_, player)
	if phase == Phase.POST_SEASON and match_.winner() == player:
		pay.append(Finances.PayLine.create("Post-season win", 1,
			Finances.post_season_bonus(bracket.current_round_index(), bracket.round_count())))
	_earnings[match_] = pay
	var total := Finances.total_pay(pay)
	money += total
	season_earnings += total


## What the player earned for a match (empty if not theirs).
func earnings_for(match_: LeagueMatch) -> Array[Finances.PayLine]:
	var none: Array[Finances.PayLine] = []
	return _earnings.get(match_, none)


## The salaries the player owes at this season's payday: every hero on the
## roster with a contract for this season.
func salaries_due() -> int:
	return ContractRules.payroll_in_season(player_team(), season)


## The salaries the player will owe at the next payday as things stand.
func next_salaries() -> int:
	if phase == Phase.SEASON_OVER:
		return ContractRules.payroll_in_season(player_team(), season + 1)
	return salaries_due()


## How much the salaries of the heroes still on the roster are over what the
## player had going into payday.
func payday_shortfall() -> int:
	return maxi(salaries_due() - (money + payday_waive_costs), 0)


## Whether payday has to wait for the player to waive heroes: they're short,
## and have more than a full fight's worth.
func payday_needs_waive() -> bool:
	return not salaries_paid and payday_shortfall() > 0 and player_team().roster_count() > fight_size()


## Payday: pays this season's salaries. If the player is still short with no
## one left to waive, the rest is debt.
func pay_salaries() -> void:
	if salaries_paid:
		return
	money -= salaries_due()
	salaries_paid = true
