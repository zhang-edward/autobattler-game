class_name LeagueRules
extends RefCounted

## Rules for the league. There's one league: 16 teams, 2v2 tag fights.
## Values marked TUNE are placeholders until balancing.

## Heroes per side in a fight: the lead plus one tag-in.
const FIGHT_SIZE := 2
const TAG_IN_COUNT := FIGHT_SIZE - 1

## The highest level a hero can reach.
const LEVEL_CAP := 20

# TUNE: there's no salary cap (the player pays salaries from match money,
# see Finances). AI teams don't track money; this only keeps the salaries
# of the heroes they're generated with, sign and re-sign reasonable.
const AI_PAYROLL_BUDGET := 650

# TUNE: how many heroes AI teams carry: at least a full fight's worth, at
# most Team.MAX_ROSTER. Each team rolls its own when the league is made, and
# again each offseason to top up to (they never cut down to it).
const AI_ROSTER_SIZE := Vector2i(3, 5)
