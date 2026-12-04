extends Node

## The current game: the player's league, its teams, the schedule and the
## post-season. Autoloaded as `League`. Screens read from it and call it; it
## has no UI of its own.
##
## A season runs: REGULAR_SEASON (15 weeks) -> POST_SEASON (3 rounds) ->
## SEASON_OVER. Each step plays every unplayed match with the quick-sim, so
## record the player's result first when they played their match.
## Once the season is over, the offseason runs its steps (offseason_steps:
## contracts, then the draft, then free agency), then start_next_season().

signal week_completed(week: int)
signal regular_season_completed
signal post_season_round_completed(round_index: int)
signal season_completed(champion: Team)

enum Phase { REGULAR_SEASON, POST_SEASON, SEASON_OVER }
## The offseason's steps, in order. Some are skipped (see offseason_steps).
enum OffseasonStep { CONTRACTS, DRAFT, FREE_AGENCY }

var rng := RandomNumberGenerator.new()
## The seed the current game was started with.
var seed_value := 0
var tier: LeagueTier.Tier = LeagueTier.Tier.ROOKIE
var season := 1
var phase: Phase = Phase.REGULAR_SEASON
var teams: Array[Team] = []
var schedule: Schedule
## The next regular-season week to play (1-based).
var current_week := 1
## Created when the regular season ends.
var bracket: Bracket
## Heroes with no team: waived, or let go when their contract ran out.
## Free agency (Pro League and up) signs them.
var free_agents: Array[Hero] = []
## The offseason step the player is on, once the season is over.
var offseason_step: OffseasonStep = OffseasonStep.CONTRACTS
## This offseason's draft, made when the draft step starts. Null otherwise.
var draft: Draft

## The player's picks for their next match: lead first, then tag-ins. Kept
## between matches. Read it through player_lineup(), which fixes it up if
## the roster or fight size changed.
var _player_lineup: Array[Hero] = []
## Set when the player starts in a new league (a new game or a promotion);
## the hub shows the season intro, then clears it.
var intro_pending := false
## Whether the player moved up a tier going into this season.
var promoted_last_season := false
## Set when the regular season ends; the hub announces whether the player
## made the post-season (PostSeasonDialog), then clears it.
var post_season_announcement_pending := false

# TUNE: the New Game's starting roster: the chosen star plus this many
# level-1 heroes. The rest of the roster comes from the draft (M5).
const STARTING_EXTRA_HEROES := 1
## The player's badge colour unless they pick another on the New Game screen.
const DEFAULT_PLAYER_COLOR := Color("f5a04a")
const STARTING_HERO_CONTRACT_SEASONS := 3
const EXTRA_HERO_CONTRACT_SEASONS := 2


## Starts a new game in the Rookie League. Pass a seed to reproduce a
## league; -1 picks a random one.
func new_game(seed_: int = -1, player_index: int = 0) -> void:
	seed_value = seed_ if seed_ >= 0 else randi()
	rng.seed = seed_value
	tier = LeagueTier.Tier.ROOKIE
	season = 1
	free_agents.clear()
	teams = LeagueGenerator.generate_league_teams(rng, tier, player_index, season)
	player_team().color = DEFAULT_PLAYER_COLOR
	_player_lineup.clear()
	_start_season()


## Starts a new game from the New Game screen: the player's team gets their
## name, badge letters and colour, and a roster of `starting_hero` (on a
## rookie deal) plus `extra_heroes`, the level-1 heroes picked to go with
## them. Missing extras (up to STARTING_EXTRA_HEROES) are generated.
func new_game_custom(team_name: String, abbreviation: String, color: Color, starting_hero: Hero,
		extra_heroes: Array[Hero] = [], seed_: int = -1) -> void:
	seed_value = seed_ if seed_ >= 0 else randi()
	rng.seed = seed_value
	tier = LeagueTier.Tier.ROOKIE
	season = 1
	free_agents.clear()
	promoted_last_season = false
	teams = LeagueGenerator.generate_league_teams(rng, tier, 0, season)
	var team := player_team()
	team.team_name = team_name
	team.abbreviation = abbreviation
	team.color = color
	team.roster.clear()
	starting_hero.contract = Contract.create(Contract.Kind.ROOKIE, LeagueGenerator.salary_for(starting_hero, tier), STARTING_HERO_CONTRACT_SEASONS, season)
	team.add_hero(starting_hero)
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	used_names[starting_hero.hero_name] = true
	for i in STARTING_EXTRA_HEROES:
		var extra: Hero = extra_heroes[i] if i < extra_heroes.size() else LeagueGenerator.generate_hero(rng, used_names)
		extra.contract = Contract.create(Contract.Kind.ROOKIE, LeagueGenerator.salary_for(extra, tier), EXTRA_HERO_CONTRACT_SEASONS, season)
		team.add_hero(extra)
	# The chosen star leads.
	_player_lineup = team.roster.duplicate()
	_start_season()


func _start_season() -> void:
	schedule = Schedule.generate(teams, rng)
	current_week = 1
	bracket = null
	phase = Phase.REGULAR_SEASON
	post_season_announcement_pending = false
	for team in teams:
		for hero in team.roster:
			hero.season_stats = HeroSeasonStats.new()
			hero.season_stats.start_level = hero.level
	intro_pending = true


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


## The tier the champion moves up to, or null if the season isn't over or
## the league is already the top tier.
func promoted_team() -> Team:
	if phase != Phase.SEASON_OVER or LeagueTier.is_top_tier(tier):
		return null
	return bracket.champion()


## Pick order for the draft. Empty until the season is over.
func draft_order() -> Array[Team]:
	if phase != Phase.SEASON_OVER:
		return []
	return DraftOrder.compute(standings(), bracket, promoted_team())


# ----- lineups -----

## The heroes a team fields in a match, lead first. AI teams field their
## best heroes; the player fields their picks (see player_lineup()).
func lineup_for(team: Team) -> Array[Hero]:
	if team.is_player:
		return player_lineup()
	return QuickSim.pick_lineup(team, tier)


## The player's lead and tag-ins. Drops anyone no longer on the roster, trims
## to the fight size, and fills empty slots with the best heroes left.
func player_lineup() -> Array[Hero]:
	var team := player_team()
	var size := LeagueTier.fight_size(tier)
	var lineup: Array[Hero] = []
	for hero in _player_lineup:
		if team.roster.has(hero) and not lineup.has(hero) and lineup.size() < size:
			lineup.append(hero)
	for hero in QuickSim.pick_lineup(team, tier) + team.roster:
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
	if slot < 0 or slot >= lineup.size() or not player_team().roster.has(hero):
		return
	var old_slot := lineup.find(hero)
	if old_slot >= 0:
		lineup[old_slot] = lineup[slot]
	lineup[slot] = hero
	_player_lineup = lineup


# ----- contracts -----

## Extends a player hero's contract by `length` seasons at the fixed price
## (ContractRules). The new deal starts when the current one ends. Returns
## false if it isn't allowed or wouldn't fit under the cap that season.
func extend_contract(hero: Hero, length: int) -> bool:
	var team := player_team()
	if not team.roster.has(hero) or not ContractRules.can_extend(hero) \
			or not ContractRules.EXTENSION_LENGTHS.has(length):
		return false
	var start := ContractRules.extension_start(hero, season)
	var extension := Contract.create(Contract.Kind.STANDARD, ContractRules.extension_salary(hero, tier, length), length, start)
	if ContractRules.payroll_in_season(team, start, {hero: extension}) > LeagueTier.payroll_cap(tier):
		return false
	if start <= season:
		hero.contract = extension
	else:
		hero.next_contract = extension
	return true


## Waives a player hero: they leave the team and become a free agent, and
## their salary comes off the payroll. Returns false if not allowed
## (ContractRules.waive_blocked_reason).
func waive(hero: Hero) -> bool:
	var team := player_team()
	if ContractRules.waive_blocked_reason(team, hero, tier) != "":
		return false
	team.remove_hero(hero)
	_player_lineup.erase(hero)
	make_free_agent(hero)
	return true


## Moves a hero with no team into the free-agent pool.
func make_free_agent(hero: Hero) -> void:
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
## then moves to the next week. After week 15 the post-season starts.
func sim_week() -> void:
	if phase != Phase.REGULAR_SEASON:
		return
	var week := current_week
	_sim_unplayed(schedule.matches_in_week(week))
	current_week += 1
	week_completed.emit(week)
	if current_week > schedule.week_count():
		bracket = Bracket.create(standings().top_teams(Bracket.SEED_COUNT), schedule.week_count() + 1)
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
	post_season_round_completed.emit(round_index)
	if not bracket.advance():
		phase = Phase.SEASON_OVER
		offseason_step = OffseasonStep.CONTRACTS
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


func _sim_unplayed(matches: Array[LeagueMatch]) -> void:
	for match_ in matches:
		if not match_.is_played:
			QuickSim.simulate(match_, tier, rng, lineup_for(match_.team_a), lineup_for(match_.team_b))
			_apply_box_score(match_)


# Adds a finished match's box score to every hero's season stats, and gives
# out EXP (ExpRules).
func _apply_box_score(match_: LeagueMatch) -> void:
	var box := match_.box_score
	if box == null:
		return
	var winner := match_.winner()
	for line in box.lines:
		line.hero.season_stats.record(line, line.team == winner, line.hero == box.mvp)
	ExpRules.award_match(match_, rng)


# ----- offseason -----

## The tier the player plays in next season.
func next_season_tier() -> LeagueTier.Tier:
	return LeagueTier.next_tier(tier) if promoted_team() == player_team() else tier


## This offseason's steps, in order: contracts always; the draft unless the
## player was promoted (a promoted team skips it); free agency if next
## season's league has it.
func offseason_steps() -> Array[OffseasonStep]:
	var steps: Array[OffseasonStep] = [OffseasonStep.CONTRACTS]
	if promoted_team() != player_team():
		steps.append(OffseasonStep.DRAFT)
	if LeagueTier.free_agency_unlocked(next_season_tier()):
		steps.append(OffseasonStep.FREE_AGENCY)
	return steps


## Finishes the current offseason step and moves to the next. Returns false
## when that was the last step (time for start_next_season).
func finish_offseason_step() -> bool:
	if phase != Phase.SEASON_OVER:
		return false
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
	var used_names := {}
	for team in teams:
		for hero in team.roster:
			used_names[hero.hero_name] = true
	for hero in free_agents:
		used_names[hero.hero_name] = true
	draft = Draft.create(draft_order(), tier, season, rng, used_names)


## Any picks still to make go to the AI (or pass, for the player), and the
## prospects nobody took become free agents.
func _finish_draft() -> void:
	if draft == null:
		return
	while not draft.is_complete():
		if draft.team_on_clock().is_player:
			draft.make_pick(null)
		else:
			draft.ai_pick()
	for hero in draft.undrafted():
		make_free_agent(hero)


## The end of the contracts step: AI teams re-sign the heroes they want,
## then every expiring hero who wasn't extended leaves for free agency.
func _settle_contracts() -> void:
	for team in teams:
		if not team.is_player:
			ContractRules.ai_resign(team, tier, season, rng)
	for team in teams:
		for hero in ContractRules.expiring_heroes(team, season):
			team.remove_hero(hero)
			if team.is_player:
				_player_lineup.erase(hero)
			make_free_agent(hero)


# ----- end of season -----

## Starts the next season once this one is over. A champion moves up a tier
## into a newly generated league; everyone else plays the same league again.
## Returns whether the player was promoted.
func start_next_season() -> bool:
	if phase != Phase.SEASON_OVER:
		return false
	var player := player_team()
	var promoted := promoted_team() == player
	promoted_last_season = promoted
	draft = null
	season += 1
	for team in teams:
		for hero in team.roster:
			hero.roll_over_contract(season)
	if promoted:
		tier = LeagueTier.next_tier(tier)
		var new_teams := LeagueGenerator.generate_league_teams(rng, tier, 0, season)
		new_teams[0] = player
		teams = new_teams
		# The old league's free agents stay behind.
		free_agents.clear()
	_fill_player_roster_to_fight_size()
	_fill_ai_rosters()
	_start_season()
	# The season intro only welcomes the player to a new league.
	intro_pending = promoted
	return promoted


# TUNE: AI teams start a season with at least this many heroes.
const AI_MIN_ROSTER := 4


# Heroes who leave in the offseason can leave AI teams short. Until free
# agency (M5 chunk 4) fills them from the free agents, level-matched heroes
# join.
func _fill_ai_rosters() -> void:
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	var levels := LeagueTier.generated_level_range(tier)
	var cap := LeagueTier.payroll_cap(tier)
	for team in teams:
		if team.is_player:
			continue
		while team.roster_count() < AI_MIN_ROSTER and team.has_roster_space():
			var hero := LeagueGenerator.generate_hero_at_level(rng, rng.randi_range(levels.x, levels.y), used_names)
			var salary := mini(LeagueGenerator.salary_for(hero, tier), maxi(cap - team.payroll(), 0))
			hero.contract = Contract.create(Contract.Kind.STANDARD, salary, rng.randi_range(1, 3), season)
			team.add_hero(hero)


# A bigger fight size after a promotion can leave the player short of
# heroes (and so can letting contracts run out): sign level-matched ones so
# they can field a full team.
func _fill_player_roster_to_fight_size() -> void:
	var team := player_team()
	var used_names := {}
	for other in teams:
		for hero in other.roster:
			used_names[hero.hero_name] = true
	var levels := LeagueTier.generated_level_range(tier)
	while team.roster_count() < LeagueTier.fight_size(tier) and team.has_roster_space():
		var hero := LeagueGenerator.generate_hero_at_level(rng, levels.x, used_names)
		hero.contract = Contract.create(Contract.Kind.STANDARD, LeagueGenerator.salary_for(hero, tier), 2, season)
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
##   most_improved  most levels gained this season
##   best_defender  least damage taken per fight (MIN_FIGHTS_FOR_AWARDS+)
##   best_support   most healing
##   damage_leader  most damage dealt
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
	var improved: Dictionary = pick.call(func(h: Hero, s: HeroSeasonStats) -> float: return h.level - s.start_level, any)
	if not improved.is_empty() and improved["hero"].level > improved["stats"].start_level:
		awards["most_improved"] = {"hero": improved["hero"], "team": improved["team"]}
	var defender: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return -s.avg_damage_taken(),
		func(s: HeroSeasonStats) -> bool: return s.fights >= MIN_FIGHTS_FOR_AWARDS)
	if not defender.is_empty():
		awards["best_defender"] = {"hero": defender["hero"], "team": defender["team"]}
	var support: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.healing, any)
	if not support.is_empty() and support["stats"].healing > 0:
		awards["best_support"] = {"hero": support["hero"], "team": support["team"]}
	var damage: Dictionary = pick.call(func(_h: Hero, s: HeroSeasonStats) -> float: return s.damage_dealt, any)
	if not damage.is_empty() and damage["stats"].damage_dealt > 0:
		awards["damage_leader"] = {"hero": damage["hero"], "team": damage["team"]}
	var table := standings()
	if not table.rows.is_empty():
		awards["manager"] = {"team": table.rows[0].team}
	return awards


## Fewest fights a hero needs to win the per-fight awards (Best Defender).
const MIN_FIGHTS_FOR_AWARDS := 5


## The player's pick in the coming draft (1-based), or 0 if they skip it
## (promoted) or the season isn't over.
func player_draft_pick() -> int:
	return draft_order().find(player_team()) + 1


# ----- season stats -----

## The team a hero plays for, or null.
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
			return {"label": Bracket.round_name(finished - 1), "matches": round_matches}
		return {"label": "Week %d" % schedule.week_count(), "matches": schedule.matches_in_week(schedule.week_count())}
	if current_week > 1:
		return {"label": "Week %d" % (current_week - 1), "matches": schedule.matches_in_week(current_week - 1)}
	return {"label": "", "matches": [] as Array[LeagueMatch]}
