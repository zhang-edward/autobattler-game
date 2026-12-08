class_name DraftPick
extends RefCounted

## One team's pick in one season's draft. League.draft_pick hands out a
## single object per season and team, so picks compare by identity and can
## key dictionaries (League.draft_pick_owner).

## The season whose end the draft follows.
var season := 1
## The team the pick belongs to by right (its record sets the slot).
var original: Team


static func create(season_: int, original_: Team) -> DraftPick:
	var pick := DraftPick.new()
	pick.season = season_
	pick.original = original_
	return pick
