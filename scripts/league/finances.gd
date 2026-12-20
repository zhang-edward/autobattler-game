class_name Finances
extends RefCounted

## The player's money (League.money). There's no salary cap: the team earns
## a base rate for every match it plays, plus bonuses for winning it, rounds
## won, knockouts, flawless rounds and post-season wins, and pays every hero's salary in one
## go at the end of the season (payday, before the offseason). Signing a free
## agent costs a one-time fee on top of their salary, steep for high potential.
## Stronger leagues pay more (LeagueRules.PAY_MULTIPLIER).
## AI teams don't track money.

# TUNE: what the player starts a new game with.
const STARTING_MONEY := 0
# TUNE: what every match pays, win or lose, and the bonuses on top.
const BASE_PAY := 20
const WIN_BONUS := 5
const ROUND_BONUS := 3
const KNOCKOUT_BONUS := 2
const FLAWLESS_BONUS := 3
# TUNE: bonus for winning a post-season match, by round (quarterfinal,
# semifinal, final; a 4-team post-season starts at the semifinal). On top
# of the match pay.
const POST_SEASON_WIN_BONUS: Array[int] = [30, 50, 100]
# TUNE: a free agent's signing fee is their market salary times
# FEE_BASE + FEE_PER_STAR × (potential stars − 1)^FEE_CURVE: under half a
# salary for 1-2 stars, ~1.2× for 3 stars, ~2.5× for 4, ~4.5× for 5.
# Potential only counts while the hero still has levelling to do: it fades
# out from level FEE_POTENTIAL_FADE_LEVEL.x to .y (a level-15 5-star is
# priced like a 1-star).
const FEE_BASE := 0.3
const FEE_PER_STAR := 0.2
const FEE_CURVE := 2.2
const FEE_POTENTIAL_FADE_LEVEL := Vector2i(5, 15)
const ROUNDING := 1


static func _rounded(amount: float) -> int:
	return roundi(amount / ROUNDING) * ROUNDING


## What every match pays in the current league, before bonuses.
static func base_pay() -> int:
	return _league_rate(BASE_PAY)


## One kind of pay for a match: how many times the team earned it, and what
## each one pays.
class PayLine:
	extends RefCounted

	var label := ""
	var count := 0
	var each := 0

	static func create(label_: String, count_: int, each_: int) -> PayLine:
		var line := PayLine.new()
		line.label = label_
		line.count = count_
		line.each = each_
		return line

	func amount() -> int:
		return count * each


## What `team` earns for a finished match: the base pay, then each bonus it
## got.
static func match_pay(match_: LeagueMatch, team: Team) -> Array[PayLine]:
	var knockouts := 0
	var flawless := 0
	if match_.box_score != null:
		for line in match_.box_score.lines_for(team):
			knockouts += line.knockouts
			flawless += line.flawless
	var lines: Array[PayLine] = [
		PayLine.create("Match pay", 1, base_pay()),
		PayLine.create("Match win", int(match_.winner() == team), _league_rate(WIN_BONUS)),
		PayLine.create("Rounds won", match_.rounds_won_by(team), _league_rate(ROUND_BONUS)),
		PayLine.create("Knockouts", knockouts, _league_rate(KNOCKOUT_BONUS)),
		PayLine.create("Flawless", flawless, _league_rate(FLAWLESS_BONUS)),
	]
	return lines.filter(func(line: PayLine) -> bool: return line.count > 0)


static func total_pay(lines: Array[PayLine]) -> int:
	var total := 0
	for line in lines:
		total += line.amount()
	return total


static func _league_rate(amount: int) -> int:
	return _rounded(amount * LeagueRules.pay_multiplier(League.tier))


## The bonus for winning round `round_index` (from 0) of a post-season with
## `round_count` rounds.
static func post_season_bonus(round_index: int, round_count: int) -> int:
	var i := clampi(POST_SEASON_WIN_BONUS.size() - round_count + round_index, 0, POST_SEASON_WIN_BONUS.size() - 1)
	return _league_rate(POST_SEASON_WIN_BONUS[i])


## The one-time fee to sign a free agent.
static func signing_fee(hero: Hero) -> int:
	var fade := inverse_lerp(FEE_POTENTIAL_FADE_LEVEL.x, FEE_POTENTIAL_FADE_LEVEL.y, hero.level)
	var stars := maxf(hero.overall_potential() - 1.0, 0.0) * (1.0 - clampf(fade, 0.0, 1.0))
	var multiple := FEE_BASE + FEE_PER_STAR * pow(stars, FEE_CURVE)
	return _rounded(LeagueGenerator.salary_for(hero) * multiple)


## "+$22" / "−$8"
static func signed_money(amount: int) -> String:
	return ("+" if amount >= 0 else "−") + UIStyle.money(absi(amount))
