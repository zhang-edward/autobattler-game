class_name MoveStats
extends RefCounted

## What one of the player's moves did in a fight.

var uses := 0
## Uses that hit someone, blocked or not
var landed := 0
var powered_up := 0
var hits := 0
var damage := 0
## Added to enemies who blocked
var fatigue := 0
var healing := 0
## Taken off the player
var fatigue_recovered := 0
## Attacks whose second hit landed
var doubled := 0
## Added to every hit by the end
var damage_boost := 0
var speed_boosts := 0
var breaks_prevented := 0
