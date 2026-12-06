class_name Finances
extends RefCounted

## The player's money (League.money). There's no salary cap: the team earns
## money from every match it plays, more for winning, with a bonus for each
## post-season win, and pays every hero's salary in one go at the end of
## the season (payday, before the offseason). Signing a free agent costs a
## one-time fee on top of their salary, steep for high potential.
## AI teams don't track money.

# TUNE: what the player starts a new game with.
const STARTING_MONEY := 60
# TUNE: pay per match by result (rounds won - rounds lost).
const WIN_SWEEP_PAY := 26
const WIN_PAY := 22
const LOSS_PAY := 12
const LOSS_SWEPT_PAY := 8
# TUNE: bonus for winning a post-season match, by round (quarterfinal,
# semifinal, final). On top of the match pay.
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


## What a team earns for a match it won or lost `rounds_won`–`rounds_lost`.
static func match_pay(rounds_won: int, rounds_lost: int) -> int:
	var pay := 0
	if rounds_won > rounds_lost:
		pay = WIN_SWEEP_PAY if rounds_lost == 0 else WIN_PAY
	else:
		pay = LOSS_SWEPT_PAY if rounds_won == 0 else LOSS_PAY
	return _rounded(pay)


## The bonus for winning post-season round `round_index` (0 = quarterfinal).
static func post_season_bonus(round_index: int) -> int:
	return _rounded(POST_SEASON_WIN_BONUS[clampi(round_index, 0, POST_SEASON_WIN_BONUS.size() - 1)])


## The one-time fee to sign a free agent.
static func signing_fee(hero: Hero) -> int:
	var fade := inverse_lerp(FEE_POTENTIAL_FADE_LEVEL.x, FEE_POTENTIAL_FADE_LEVEL.y, hero.level)
	var stars := maxf(hero.overall_potential() - 1.0, 0.0) * (1.0 - clampf(fade, 0.0, 1.0))
	var multiple := FEE_BASE + FEE_PER_STAR * pow(stars, FEE_CURVE)
	return _rounded(LeagueGenerator.salary_for(hero) * multiple)


## "+$22" / "−$8"
static func signed_money(amount: int) -> String:
	return ("+" if amount >= 0 else "−") + UIStyle.money(absi(amount))
