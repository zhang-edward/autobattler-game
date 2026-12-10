# Things to test

## Counters and Overload
- Light Kick and Rising Uppercut now have Overload 1. A counter only fires if one full segment fits in the team's pressure bar.
- How often do counters fire now? Do they feel rare, about right, or still too common?
- When a counter fires, the bar fills by a segment. Does that make the next Pressure Break come too soon?
- Countered hit: no damage, extra hitstop (COUNTER_HITSTOP is 0.05), then the counter move's hit can't be blocked.

## Rising Uppercut (possible nerf)
- Overload 1 applies every time it's used, also as an Opener or Combo move, not just as a counter.
- Is it skipped too often because the bar has no room?
- Does using it as an opener fill the bar so much that the team gets broken sooner?

## Chip damage
- Blocked hits deal 20% of damage, minus 1 per Defense point, never below 0.
- Chip can KO a fighter. Check they go to death cleanly from block.
- Only the white HP damage number shows. The grey blocked-hit number is gone.
- Chip also fills super meter for both sides. Check supers don't come too fast.

## Pressure
- The pressure bar now takes the hit's full damage. Defense no longer reduces it.
- Segments are 50. A Big Punch (100) fills two. Check Pressure Breaks don't come too fast.

## Blocked hits count as combo hits
- The HUD combo counter shows on blocked strings of 2 or more.
- The combo ends when the blocker leaves block (except into hurt, ragdoll or exhausted).
- Heavy Kick's 5-hit requirement can now be met by a blocked string. Is that too easy?
- Pummel's per-combo-hit bonus counts blocked hits.

## Projectiles (new system)
- Energy Blast should play exactly as before (same speed, damage, launch).
- Nova Beam super should look and hit the same as before.
- Hammer Throw (Return + Pierce 1): flies out, comes back to the thrower, and can hit the same fighter on the way out and on the way back. Disappears when it reaches the thrower.
- Shield Toss (Wall Bounce 2): turns around at the side walls twice, then disappears at the third wall. Still disappears on its first hit.
- Fireball (Arc + Explode): lobs and lands on the floor. The landing burst hits fighters nearby, but not one the fireball already hit directly. Both apply Burn.
- Triple Shot: three shots, 0.12s apart.
- Lightning Strike: appears where the target stands, faded for 0.4s, then hits. Can the target walk out of it?
- Web Line (Pull): pulls the target toward the thrower instead of pushing them away. Check it also works on launched and blocking targets.
- Pierce: a piercing projectile keeps flying after a hit, and ends on the hit after its pierce count runs out.
- Projectiles that hit a side wall without Wall Bounce disappear there.
- Countered projectiles disappear. Explode still goes off when they do.
- The new moves are in the move pool, so they show up in league picks and random builds.

## Hitstop
- Animations now freeze during hitstop. Check counters look clean.
- Check the grab's throw timing, ragdolls, wall slams and death animations still look right.

## Skirmish runner
- Each side has up to 3 fighters. The first is the lead, the rest start on the bench.
- Add, Duplicate, Remove and Randomize work on the picked slot. Remove is greyed out with one fighter. Add and Duplicate are greyed out at 3.
- Typing a fighter name updates the slot button without moving the text caret.
- Save a fighter loadout, then load it into another slot. Stats, moves, tag moves and passive all come back.
- Save a team, then load it on the other side.
- "Copy heroes to villains" and "Copy villains to heroes" copy the whole team.
- Close and reopen the runner. The last setup comes back.
- The Fight button says "Every fighter needs a move" while any fighter has no moves.
- Bench fighters tag in during the fight, on both sides.
- Saved loadouts go to res://debug/loadouts/, so they only save when the game runs from the Godot editor.

## Passives
- The passive picker is in each fighter's build panel. Hovering an entry shows its description.
- Healing Factor: a benched fighter heals 10 a second. No popup or number shows for it.
- Battery: more damage the fuller the team's pressure bar.
- Last Stand: more damage the lower the team's health.
- Ricochet: projectiles bounce off one side wall. Shield Toss gets one extra bounce.
- Momentum: damage builds with each hit landed. It resets when the fighter gets hit or tags out. The stacks don't show anywhere yet.
- Radar Sense: Counter Kick can answer Dive Kick and other aerial attackers from block.
- Passives never show as text over a fighter's head.

## Move editor (scenes/debug/move_editor.tscn)
- Pick each move in the list. The fighter poses, and the timeline and frame data fill in.
- Scrub the timeline, step with < and > (or the arrow keys), and play with Play (or Space). Check backward scrubbing.
- Red boxes only show on live hitbox frames. Check they match where the hit lands in a real fight.
- Multi-hit moves (Air Jab, Jab Kick) show one hitbox window per step.
- Projectile moves show the release frame, the path, and where each shot is at the current frame. Triple Shot shows three shots.
- Aerial moves start at height -200. Gravity pulls the fighter down during the move.
- Play live runs the real move against a dummy. The speed picker slows it down. Any scrub or step ends it.
- Edit a number, then Save. Check the .tres changed only that line, and the uid lines are still there.
- Revert brings back the saved values.
- Rapid Jab only shows startup and recovery. Use Play live for its jabs.
