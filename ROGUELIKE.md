# Roguelike prototype

As of December 2026, the game is changing direction. It was an auto-battler inside a league management sim. It is becoming a roguelike auto-battler: the player builds the hero's chains of moves, and the hero fights by itself. For a while it was a beat 'em up with direct control, which is gone.

This file covers the new direction. `RUN_DESIGN.md` has notes on the run and its map, and `ENEMY_DESIGN.md` on the enemies. Both say which parts are built. `GAME_DESIGN_SPEC.md` describes the old league game.

## The idea

- The player's only job in a fight is done before it: building the chains. Targeting, moving and attacking are automatic.
- A chain is moves the hero does in order. After the last one, the chain is on cooldown.
- The slowest move in a chain sets its cooldown. So fast moves can go in a slow chain for free, but a slow move makes a fast chain slow.
- The player starts with 2 chains and gets a 3rd during a run.
- Moves that aren't in a chain are in the inventory. Before each fight, the player can put any of their moves in any chain, in any order. The order matters because of combo bonuses, and because some moves help the next one.
- A chain can have any number of moves.
- Think in setup, glance in the fight. Numbers and rules are for setup. In a fight, whether a move is ready to do something extra should be a yes or no the player can see.
- A run is a map of branching paths. The player picks which fight to take on next.

## Status

| Step | State |
|---|---|
| 1. Moves done in order, and a hero who fights by itself | Done, being playtested |
| 2. Several enemies at once | Done |
| 3. Move bar showing the moves and the next one | Done |
| 4. Setup screen and combo bonuses | Done, being playtested |
| 5. Moves with limited uses, and junk moves that hurt the player | Done, being playtested |
| 6. Moves that add, remove or change other moves | Not started |
| 7. Defense: fatigue and guard breaks | Done, being playtested |
| 8. The run: map, fights, move rewards, win and death screens | Done, being playtested. Nodes are regular fights, elites, a campfire and the act boss |
| 9. Chains, cooldowns and the inventory | Done, being playtested |

Run the project to play. It opens the map, `scenes/run_map.tscn`. The loop is map, setup, fight, stats, a move reward, and back to the map.

## Rules in the game now

### How the hero fights

The player can't control the hero in a fight, only how fast it plays. Space pauses, and 1, 2 and 3 set the speed. The speed is kept between fights.

- The hero always goes for the nearest enemy the next move can hit.
- It does the first chain that's ready, from the top one in setup. Once a chain starts, no other chain cuts it off.
- Every chain is ready at the start of a fight. A chain's cooldown starts when its last move is over.
- A stagger, a knockdown or a broken guard interrupts the chain. It goes on its full cooldown, and starts from the beginning the next time.
- While every chain is on cooldown, the hero keeps away from enemies and doesn't attack.
- It walks only as close as that move needs, so ranged moves are used from a distance. It attacks as soon as it's in reach.
- If the next move only hits enemies on the ground and they're all in the air, it waits for one to land. If it only hits enemies in the air and there are none, it misses and the chain goes on.
- It doesn't dodge, back away or jump. It blocks by itself (see Defense).

### The run

- The map has 9 columns. The player moves along the map's paths from left to right, and every path ends at a campfire and then the act boss. Beating the boss wins the run. Each run has one of the 3 bosses at random.
- The map shows the enemies on every node. On the map and in setup, every enemy is the same horned monster icon, in its type's colour. Elites have more horns, and bosses a crown. Hovering one on the map shows its name and what's special about it.
- Regular fights come in waves: 2 on the first 3 columns and 3 after that. The next wave comes in from the sides when 1 enemy is left. Setup shows every wave.
- 2 or 3 nodes from the 3rd column on are elites, a harder fight. There's always a path around one, and never two in a row.
- The player has 200 health for the whole run. Between fights, beating an elite heals 40 and a campfire heals 80. Besides the one before the boss, there are 2 campfires on columns 4 to 6, never two in a row. Going there means missing that column's fight. At 0, the run is over, even if the last enemy dies at the same time.
- After every fight, the player picks 1 of 3 different moves, or skips. They can be moves the player already has, and every copy has its own uses. The new move goes to the inventory.
- The player starts with 2 chains, and gets a 3rd after winning 5 fights.
- The chains are kept from fight to fight.
- A run starts with 4 moves in the first chain: 3 different ones at random from Jab, Breather, Uppercut, Air Jab and Dash Kick, and Big Punch.
- The three rewards are fully random.
- Runs aren't saved when the game closes.

### Setup

- The top right shows the enemies in the next fight: how many, their health, what's special about them and their attacks.
- The player can go back to the map and pick another node until the fight starts.
- Each chain is a row, with its cooldown on the right. The top one goes first in a fight. The inventory is below.
- Drag moves between the chains and the inventory, or around in a chain.
- Every move shows its own cooldown. The one that sets the chain's cooldown is orange.
- Hovering a move in a chain shows its card.
- The player can't start a fight without an attack in a chain.
- Moves used to have placement rules, such as "right after 2 strikes". They were removed.

### Combo bonuses

Some moves do something extra when the moves landed right before them in the same chain were all of one type.

| Move | Charged by | Bonus |
|---|---|---|
| Big Punch | 1 to 5 strikes | 8 more damage for each |
| Air Finisher | 2 aerials | Double damage |
| Dash Kick | 2 aerials | Moves and attacks 1.5 times as fast for 4s |

- A miss starts the count over. Waiting, getting hit, or using Breather, Empower or a junk move doesn't.
- Nothing carries over to the next chain.
- A move that hits several times counts once. A projectile counts as landed when it's fired.
- In setup, a combo move has its bonus icon on it. It glows and the icon lights up if the moves before it would charge it. Hovering it dims the moves that don't charge it.
- In a fight, the dots on a move in the bar fill as the combo builds. When the next move's bonus is ready, it burns and pulses.
- The line above each chain in the bar fills up as the chain recharges.

### Lead Jab

4 damage. If it lands, the next attack in the chain hits twice.

- It skips over Breather, Empower and junk moves to the next attack.
- The next move's tile burns when it will hit twice, the same as for combo bonuses.

### Empower

Doesn't attack. Every use adds 1 damage to every move in its chain, for the rest of the fight.

- It counts for moves before and after it. A move that hits several times gets it on every hit.
- It stays when the chain is interrupted. Two copies in a chain add up.

### Cooldowns

| Cooldown | Moves |
|---|---|
| 1.75s | Jab, Lead Jab, Second Wind |
| 3s | Air Jab, Air Finisher, Last One Standing |
| 5s | Grab, Rising Uppercut, Breather, Empower |
| 5.5s | Rapid Jab |
| 6s | Uppercut |
| 8s | Big Punch, Dash Kick, Haymaker, Lightning Strike |

- A move that exhausts and leaves no longer counts for its chain's cooldown. Junk moves have none.
- A speed boost makes the chains recharge faster too.
- A move should have one clear job.

### Stats after a fight

- Every fight ends with a row for each move: the damage its own hits did, and how many of its uses hit. A blocked hit counts as a hit.
- Moves that help the player also show how much: fatigue recovered, healing, speed boosts, attacks doubled, breaks prevented, and damage added to the chain.
- Fatigue is what the move added to enemies who blocked. It only shows if there was any.
- A wall slam's damage counts for the move that launched the enemy.

### Limited uses and junk moves

Some moves only work a few times per fight. After the last use, the move exhausts: it becomes a junk move in the same place, or leaves its chain. Uses count whether the move hits or misses, and everything resets after the fight.

| Move | Uses | Then |
|---|---|---|
| Rapid Jab | 3 | Becomes Cramp: does nothing |
| Grab | 3 | Leaves its chain |

- Last One Standing does 6 damage, and twice as much for every move exhausted so far in the fight. Second Wind counts, and so does a move that becomes junk.
- A junk move can't be cut short. It cuts off the recovery of a move that hit, like any other move would.
- It waits while the hero is in the air.
- A chain with only junk moves left isn't used anymore.
- When a move leaves, the moves around it close up. If there are no attacks left in any chain, the hero does nothing.
- The number on a move in the move bar is its uses left. Junk moves are red.

### Attacks

- A move counts as used once it starts, whether it hits or misses.
- After a hit, the next move cuts off the recovery. After a miss, the full recovery plays. A projectile counts as a hit when it's fired.

### Dash

- Attacking dashes the hero to the enemy if it's close enough. If the enemy is already in range, the move happens on the spot.
- An air move used on the ground dashes up into the air. It goes to the enemy it's for, or straight up if there's none in the air.
- Only the player dashes. Enemies walk into range.

### Air and ground

- A ground move waits until the hero has landed.
- An air move works in the air or from the ground.

### Defense

The hero, elites and bosses block by themselves and have a fatigue meter. Regular enemies never block.

- A blocked hit does no damage to health. Its damage is added to the fighter's fatigue instead.
- Fatigue starts at 0 every fight and never goes down by itself. Only moves lower it.
- When it's full, their guard breaks: they go down and can't block or act. After that their fatigue is back at 0. The hero is down for 4s, elites and bosses for 6s. Hits that freeze them make it a little longer.
- Hits on someone who is down do normal damage to health, and nothing gets them up early.
- A blocked knockdown adds 1.5 times its damage as fatigue and pushes the blocker back, except a boss in the middle of a boss attack. It only knocks down someone whose guard is broken.
- Only grabs go through a block. No enemy has one yet.
- Nobody can block while they're staggered or knocked down.
- A blocked hit counts as landed for combo bonuses and for cutting off the recovery. It doesn't stagger, and doesn't set off Thorns.
- The hero has 40 fatigue (`Run.MAX_FATIGUE`). Setup shows how much elites and bosses have.
- A break can interrupt a boss attack.

| Move | What it does |
|---|---|
| Breather | Doesn't attack. Takes away 15 fatigue |
| Haymaker | 35 damage. Adds 10 fatigue, which can break the hero's own guard |
| Second Wind | 6 damage. When the hero's guard would break, their fatigue goes to 0 instead and this move exhausts, whichever chain it is in. Each copy stops one break |

- A move changes fatigue whether it hits or misses.
- When a fighter loses fatigue, the amount shows above their head in the fatigue bar's colour.
- The bars are under the health bars at the top. When a guard breaks, the bar turns grey and empties until the fighter is back up.

### Overtime

- A timer at the top counts down from 60s. It covers the whole fight, with every wave.
- At 0, overtime starts. The hero and every enemy take damage every 0.25s until the fight ends. It is 1 damage for the first 2 seconds, then doubles every 2 seconds: 2, 4, 8, 16 and so on.
- Nothing blocks or lowers this damage. If the hero and the last enemy die at the same time, the run is lost.

### Hits

- A normal hit does damage but doesn't interrupt the target. This goes for the hero and the enemies.
- Only a move that staggers interrupts, and its card says "Stagger". For now that's just Dash Kick, for 1.1s.
- Knockdowns and grabs interrupt too.
- A move always knocks down or never does. There is no knockdown chance.

### Enemies

- Each enemy has its own health.
- Every enemy has 1.5 times the health in the tables below, and its hits do 0.67 times the damage of their moves. This was set when the hero attacked without a break, before cooldowns.
- Up to two attack at a time. The others wait at a distance and spread out. An attacker who is staggered, knocked down or has a broken guard loses their turn.
- Their attacks take at least 0.5s to wind up.
- Their moves have cooldowns. Regular enemies never block.

| Enemy | Health | Moves | Special |
|---|---|---|---|
| Brawler | 60 | Jab, Big Punch | |
| Swarm | 30 | Jab | Small, and three attack at a time |
| Armored | 90 | Big Punch, Body Blow | Can't be staggered. Knockdowns still work |
| Thorns | 60 | Jab, Light Kick | Each hit the player lands costs them 2 health |

Thorns damage doesn't interrupt the player, but it can kill them.

### Elites and bosses

| Late regular enemy | Health | Moves | Special |
|---|---|---|---|
| Berserker | 90 | Jab, Dash Kick, Drop Kick | Rushes |
| Warden | 90 | Jab, Big Punch, Body Blow | Armored and Thorns |
| Regenerator | 80 | Light Kick, Repulse | Regenerates 6 |

| Elite | Health | Fatigue | Moves | At first | Later |
|---|---|---|---|---|---|
| Juggernaut | 230 | 60 | Jab, Big Punch, Drop Kick | Rushes, slams the ground when the hero is close (18 damage, at most every 4s; only grabs and breaking its guard stop it), and resists light hits | Half health: a knockdown under 15 damage can't stop an attack it has started |
| Mirror | 200 | 60 | Light Kick, Dash Kick, Uppercut | Adapts | Half health: repeating a type costs 10 health instead of 6 |
| Hive | 170 | 50 | Light Kick, Repulse, Lightning Strike | Calls in Swarm every 14s, up to 3 at once. Takes 25% less damage for each one alive | Half health: also heals 1 a second for each Swarm alive |
| Champion | 280 | 80 | Jab, Big Punch, Dash Kick, Fireball | Resists light hits | 67% health: Thorns instead, at 4 health a hit. 33%: Adapts instead |

| Act boss | Health | Fatigue | At first | Later |
|---|---|---|---|---|
| Titan | 380 | 100 | Armored. Slams and charges | 60% health: slams twice in a row and charges back and forth. 25%: also leaps, and rushes |
| Stormcaller | 320 | 80 | Keeps away. Calls lightning, and blasts the player back when they're close | 60% health: more lightning, faster. 25%: even more |
| Warlord | 280 | 80 | Has 2 Guards (40 health; Jab, Big Punch), and takes 75% less damage while any are alive. Leaps | Half health: 3 Guards, and leaps 3 times in a row |

- **Rushes:** stays close and attacks twice as often.
- **Adapts:** takes 80% less damage from the type of the last move that hit it, can't be staggered, knocked down or grabbed by it, and using that type costs the player 6 health. All the hits of one move count as one.
- **Resists light hits:** hits under 15 damage do 50% less and can't stagger it. Knockdowns still work, and grabs do full damage.
- A resisted hit shows a grey number and "Resisted".
- **Regenerates:** heals that much a second once it hasn't been hit for 2s.
- Setup and the map say all of this, including what changes later. When it changes, the new trait's name pops up and the body turns that trait's colour.
- After 4 or 5 hits in a row while it's staggered or knocked down, an elite or boss breaks out: for 2.5s hits still hurt it, but it can't be staggered, knocked down or grabbed. It also does this when its traits change. An icon over its head shows how long is left.
- An elite's or boss's health is at the top right, with a mark where its traits change, and whether it's guarded (and by how much, for the Hive) or which type it resists.
- When an elite or boss dies, everything it called in dies too.

### Boss attacks

Act bosses have these, and the Juggernaut has a slam with no shockwave that a grab can stop. Each marks the ground in red where it will hit, and the mark fills up until it does. Only breaking its guard stops a boss during an attack. They can all be blocked. All but the lightning are knockdowns.

- **Slam:** hits everyone around the boss, then sends out a shockwave.
- **Charge:** runs across the screen along the player's row. The boss is stunned for 1.6s at the end, which is the time to hit it.
- **Leap:** jumps onto where the player was.
- **Lightning:** strikes several marked spots, every other one on the player.
- **Blast:** a quick slam with no shockwave that throws the player far back. The Stormcaller uses it when the player is close.

When the Warlord's Guards are all dead, it enrages: it rushes and leaps more often. New Guards come 16s later.

### Moves

The player can get 16:

- **Strikes:** Jab, Lead Jab, Rapid Jab, Dash Kick, Haymaker, Last One Standing, Second Wind.
- **Aerials:** Uppercut, Rising Uppercut, Air Jab, Air Finisher.
- **Others:** Big Punch (wall slam), Grab, Lightning Strike (projectile), Breather and Empower (don't attack).

Breather, Empower, Lead Jab, Haymaker, Last One Standing and Second Wind are in `abilities/sequence/`, which keeps them out of the league. The rest are in `abilities/`, along with the moves that were cut from the player's pool (`CUT_MOVES` in `Run`). Enemies and the league can still use those.

Supers, assists, reactions and the old poise bar are not part of the prototype.

## Where the code is

| What | Where |
|---|---|
| The run: health, chains, inventory, rewards, starting moves | `scripts/run/run.gd`, `scripts/run/chain.gd` |
| Making a map, and which enemies are on it | `scripts/run/run_map.gd`, `scripts/run/map_node.gd` |
| Enemy types | `enemies/`, `scripts/resources/enemy_type.gd` |
| Elite and boss traits, breaking out | `scripts/resources/enemy_phase.gd`, `scripts/skirmish/enemy_phases.gd` |
| Boss attacks | `scripts/resources/boss_attacks/`, `scripts/skirmish/states/boss_attack_state.gd`, `scripts/skirmish/fx/telegraph.gd`, `scripts/skirmish/combat/shockwave.gd` |
| Health and fatigue bars | `scripts/ui/hero_bar.gd`, `scripts/ui/boss_bar.gd` and `scripts/ui/fatigue_bar.gd`, in `scenes/fight.tscn` |
| Map, reward, campfire and end screens | `scenes/run_map.tscn`, `scenes/move_reward.tscn`, `scenes/campfire.tscn`, `scenes/run_end.tscn`, `prefabs/ui/run/`, `scripts/ui/run/` |
| Setup screen | `scenes/sequence_setup.tscn`, `scripts/scenes/sequence_setup.gd`, `prefabs/ui/sequence_setup/`, `scripts/ui/ability_card.gd` |
| Combo bonuses | `scripts/resources/combo_bonuses/`, and the count in `player_brain.gd` |
| Junk moves | `abilities/junk/`, `scripts/resources/junk_ability.gd`, `scripts/skirmish/states/junk_state.gd` |
| Fight setup, and when a fight ends | `scenes/fight.tscn`, `scripts/scenes/fight.gd` |
| How the hero picks targets and moves, chains and their cooldowns | `scripts/skirmish/brains/player_brain.gd` |
| Enemy AI and taking turns | `scripts/skirmish/brains/ai_brain.gd`, `scripts/skirmish/brains/states/` |
| Fighter: movement, hits, health | `scripts/skirmish/skirmish_entity.gd` |
| Starting a move, air steering | `scripts/skirmish/states/skirmish_state.gd` |
| Phases of a move, and cutting off recovery | `scripts/skirmish/states/ability_state.gd` |
| Dash | `scripts/skirmish/states/magnet_state.gd` |
| Chains in setup | `scripts/ui/chain_row.gd`, `scripts/ui/sequence_slot.gd` |
| Stats about every fight | `scripts/skirmish/fight_log.gd`, which adds a line to `telemetry/fights.jsonl`. The file isn't in git |
| Stats screen after a fight | `prefabs/ui/skirmish/fight_stats_panel.tscn`, `scripts/ui/fight_stats_panel.gd`, with the numbers from `fight_log.gd` |
| Move bar | `prefabs/ui/skirmish/ability_bar.tscn`, `scripts/ui/ability_bar.gd`, `scripts/ui/chain_bar.gd`, `scripts/ui/ability_slot.gd` |

How it fits together:

- A fighter is a `SkirmishEntity` with a `Brain`. Each tick, the current state asks the brain for an `Intent` and acts on it. The player and the AI share the same states and differ only in their brain.
- `skirmish_entity.tscn` is the base fighter and has no brain. `player_skirmish_entity.tscn` and `ai_skirmish_entity.tscn` inherit from it and add one.
- `Fight` doesn't use `Skirmish`, which is the old team fight. In a `Fight`, `SkirmishEntity.skirmish` is null.

## Common changes

- **Trying a moveset against an elite or boss:** run `scenes/debug/boss_test.tscn`. It has every move to pick from, and shows how the last 3 fights went. Escape leaves a fight. The code is `scripts/debug/boss_test.gd`.
- **Whether a hit staggers, and for how long:** `staggers` and `hitstun` on the hit in the move's file. `is_stagger_immune` in an enemy's file makes it immune.
- **Which moves the player can't get:** `CUT_MOVES` in `Run`. Enemies can still use them.
- **A move's uses and what it becomes:** `uses` and `turns_into` in its file in `abilities/`. Leave `turns_into` empty for a move that leaves its chain.
- **A move's cooldown:** `cooldown` in its file in `abilities/`. Enemies and the league use the same number.
- **How many chains the player has:** `STARTING_CHAINS` and `CHAIN_FIGHTS` in `Run`.
- **When overtime starts:** `FIGHT_SECONDS` in `Fight`.
- **How fast overtime kills:** `OVERTIME_HIT_SECONDS` and `OVERTIME_HITS_PER_STEP` in `Fight`.
- **How far the hero keeps away between chains:** `KEEP_AWAY_DISTANCE` in `PlayerBrain`.
- **A move's combo bonus:** `combo_bonus` in its file in `abilities/`.
- **What a run can start with:** `BASIC_MOVES`, `STARTING_BASICS` and `STARTING_SPECIAL` in `Run`.
- **How much Empower adds:** `chain_damage` in its file.
- **Doubling the next move:** `doubles_next` in a move's file. What it does is in `player_brain.gd` and `ability_state.gd`.
- **A new kind of bonus:** extend `ComboBonus`. On projectile moves only bonus damage works so far.
- **Health and number of rewards:** the constants in `Run`.
- **Run length and number of paths:** the constants in `RunMap`.
- **Which enemies show up and when:** `ENCOUNTERS`, `ELITE_ENCOUNTERS` and `BOSSES` in `RunMap`.
- **An elite's or boss's traits:** `phases` in its file in `enemies/`. Each phase replaces the one before.
- **A boss's attacks:** `attacks` and `attack_seconds` in its phases. For a new kind of attack, extend `BossAttack`.
- **Healing:** `ELITE_HEAL` and `CAMPFIRE_HEAL` in `Run`.
- **Number of campfires, and where:** `CAMPFIRES` and `CAMPFIRE_FLOORS` in `RunMap`.
- **When the next wave comes:** `Fight.NEXT_WAVE_AT`.
- **An enemy's health, moves and special traits:** its file in `enemies/`. A new file there also has to be added to `ENCOUNTERS`.
- **Player's wind-up and dash speed:** `hero_startup_scale` and `hero_dash_time_scale` on the Fight node. Both are 0.5, and lower is faster.
- **Health and damage of all enemies:** `HEALTH_SCALE` and `DAMAGE_SCALE` in `EnemyType`. Health in `enemies/` is before scaling.
- **Enemy wind-up:** `villain_min_startup` on the Fight node.
- **Enemies attacking at once:** `max_attackers` in the enemy's file. The default of 2 is in `enemy_type.gd`.
- **How much fatigue a move adds or takes away:** `fatigue` in its file in `abilities/`.
- **How much fatigue breaks a guard:** `MAX_FATIGUE` in `Run` for the hero, and `max_fatigue` in the enemy's file.
- **How much more fatigue blocked knockdowns add, and how far they push:** `KNOCKDOWN_FATIGUE_SCALE` and `KNOCKDOWN_BLOCK_PUSHBACK` in `SkirmishEntity`.
- **How long a break lasts:** `hero_break_seconds` and `villain_break_seconds` on the Fight node.

## The old league game

- The league code is still in the project but the new game doesn't use it. Its title screen is `scenes/title.tscn`.
- It shares the fighter code, so league fights are off balance on this branch: there are fewer moves and fighters there no longer block.
- What happens to it isn't decided. Don't delete it without asking.

## Not decided yet

- How the player gets health back during a run.
- The open questions in `RUN_DESIGN.md` and `ENEMY_DESIGN.md`.

Ask before making any other design decision.
