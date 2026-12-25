# Roguelike prototype

As of December 2026, the game is changing direction. It was an auto-battler inside a league management sim. It is becoming a roguelike auto-battler: the player builds the hero's sequence of moves, and the hero fights by itself. For a while it was a beat 'em up with direct control, which is gone.

This file covers the new direction. `RUN_DESIGN.md` has notes on the run and its map, and `ENEMY_DESIGN.md` on the enemies. Both say which parts are built. `GAME_DESIGN_SPEC.md` describes the old league game.

## The idea

- The player's only job in a fight is done before it: building the sequence. Targeting, moving and attacking are automatic.
- The hero does the moves of the sequence in order. After the last move it loops to the first.
- Before each fight, the player builds their sequence from a library of moves. Any move can go anywhere. The order matters because of combo bonuses.
- A sequence has at most 6 moves, so it can be followed in a fight. It can be shorter, but moves should be designed so that short sequences are usually worse than varied ones.
- A run is a map of branching paths. The player picks which fight to take on next.

## Status

| Step | State |
|---|---|
| 1. The attack sequence, and a hero who fights by itself | Done, being playtested |
| 2. Several enemies at once | Done |
| 3. Move bar showing the sequence and the next move | Done |
| 4. Setup screen, combo bonuses and stamina | Done, being playtested |
| 5. Moves with limited uses, and junk moves that hurt the player | Next |
| 6. Moves that add, remove or change other moves in the sequence | Not started |
| 7. Defense: moves that give shields, instead of a block button | Done, being playtested |
| 8. The run: map, fights, move rewards, win and death screens | Done, being playtested. Nodes are regular fights, elites, a campfire and the act boss |

Run the project to play. It opens the map, `scenes/run_map.tscn`. The loop is map, setup, fight, move reward, and back to the map.

## Rules in the game now

### How the hero fights

There are no controls in a fight.

- The hero always goes for the nearest enemy the next move can hit.
- It walks only as close as that move needs, so ranged moves are used from a distance. It attacks as soon as it's in reach and has the stamina.
- If the next move only hits enemies on the ground and they're all in the air, it waits for one to land. If it only hits enemies in the air and there are none, it misses and the sequence goes on.
- It doesn't dodge, back away or jump. Shields, knockdowns and staggers are its only defense.

### The run

- The map has 9 columns. The player moves along the map's paths from left to right, and every path ends at a campfire and then the act boss. Beating the boss wins the run. Each run has one of the 3 bosses at random.
- The map shows the enemies on every node. On the map and in setup, every enemy is the same horned monster icon, in its type's colour. Elites have more horns, and bosses a crown. Hovering one on the map shows its name and what's special about it.
- Regular fights come in waves: 2 on the first 3 columns and 3 after that. The next wave comes in from the sides when 1 enemy is left. Setup shows every wave.
- 2 or 3 nodes from the 3rd column on are elites, a harder fight. There's always a path around one, and never two in a row.
- The player has 200 health for the whole run. Between fights, beating an elite heals 40 and resting at a campfire heals 80. Besides the one before the boss, there are 2 campfires on columns 4 to 6, never two in a row. Resting there means missing that column's fight and its move. At 0, the run is over, even if the last enemy dies at the same time.
- After each fight but the boss, the player picks 1 of 3 moves they don't own, or skips.
- The library holds 20 moves, one copy of each. When it's full, a new move has to replace one, which also comes off the wheel.
- The sequence is kept from fight to fight.
- A run starts with 3 moves: Armored Jab, Light Kick and Uppercut.
- Runs aren't saved when the game closes.

### Setup

- The top right shows the enemies in the next fight: how many, their health, what's special about them and their attacks.
- The player can go back to the map and pick another node until the fight starts.
- The sequence is a wheel of up to 6 moves, clockwise from the top. Once it's full, the other cards are faded and can't be added. Click a card to add it, or drag it to a certain place. Drag a move around the wheel to reorder, or off it to remove. Clear takes them all off.
- Clicking a move on the wheel selects it: its card shows in the middle, with a Remove button.
- Moves used to have placement rules, such as "right after 2 strikes". They were removed.

### Combo bonuses

Some moves do something extra when the moves landed right before them were all of one type.

| Move | Charged by | Bonus |
|---|---|---|
| Big Punch | 3 strikes | Blast: 15 damage and a knockdown to everyone else near the target |
| Rapid Jab | 2 strikes | Heals for 50% of its damage |
| Light Kick | 2 strikes | Staggers for 1.5s, even if they're hit again |
| Air Finisher | 2 aerials | Double damage |
| Dive Kick | 2 aerials | 40 stamina back |
| Dash Kick | 2 aerials | Moves and attacks 1.5 times as fast for 4s |

- Missing or getting hit breaks the chain. Waiting, or a hit stopped by a shield, doesn't.
- The chain carries over when the sequence loops. A move can't charge itself.
- A move that hits several times counts once. A projectile counts as landed when it's fired.
- In setup, a combo move has its bonus icon on it. It glows and the icon lights up if the sequence would charge it. Selecting it wraps a band around it and the moves before it that count, gold if it's charged. Moves that don't charge it are dimmed.
- In a fight, the dots on a move in the bar fill as the chain builds. When the next move's bonus is ready, it burns and pulses. The wheel is only for setup.

### Stamina

- Every attack costs stamina, whether it hits or misses. Without enough for the next move, the hero stands and waits.
- It refills by 15 a second all the time, attacking or not.

### Attack sequence

- The sequence keeps its place. It doesn't reset over time or when the player is hit.
- A move counts as used once it starts, whether it hits or misses.
- After a hit, the next move cuts off the recovery. After a miss, the full recovery plays. A projectile counts as a hit when it's fired.
- The player's moves have no cooldowns.

### Dash

- Attacking dashes the hero to the enemy if it's close enough. If the enemy is already in range, the move happens on the spot.
- An air move used on the ground dashes up into the air. It goes to the enemy it's for, or straight up if there's none in the air.
- Only the player dashes. Enemies walk into range.

### Air and ground

- A ground move waits until the hero has landed.
- An air move works in the air or from the ground.

### Defense

- There is no blocking or dodging. Defense comes from offense: some moves give a shield when they hit. For now those are Armored Jab, which every run starts with, and Shield Toss.
- A shield completely stops the next hit, whatever it is and wherever the player is, and is used up. The player does a short block. If they were in the middle of a move, it waits for the block and then goes on. The chain isn't broken.
- The player can hold 3. They don't run out over time, but they don't carry over to the next fight.
- A move gives its shield once per use, and nothing if it misses. Shield Toss gives it when the projectile hits, not when it's thrown.
- Shields show as icons above the player's health bar. In setup, the move's card says "+1 Shield".
- A shield doesn't stop the damage from hitting Thorns, since that isn't a hit.

### Hits

- Every hit makes the target flinch.
- A move always knocks down or never does. There is no knockdown chance.

### Enemies

- Each enemy has its own health.
- Usually only one attacks at a time. The others wait at a distance and spread out. An attacker who gets hit loses their turn.
- Their attacks take at least 0.5s to wind up.
- Their moves have cooldowns. They never block.

| Enemy | Health | Moves | Special |
|---|---|---|---|
| Brawler | 60 | Jab, Big Punch | |
| Swarm | 30 | Jab | Small, and three attack at a time |
| Armored | 90 | Big Punch, Body Blow | Only flinches at 15 damage or more, knockdowns and staggers |
| Thorns | 60 | Jab, Light Kick | Each hit the player lands costs them 2 health |

Thorns damage doesn't make the player flinch or break their chain, but it can kill them.

### Elites and bosses

| Late regular enemy | Health | Moves | Special |
|---|---|---|---|
| Berserker | 90 | Jab, Dash Kick, Drop Kick | Rushes |
| Warden | 90 | Jab, Big Punch, Body Blow | Armored and Thorns |
| Regenerator | 80 | Light Kick, Repulse | Regenerates 6 |

| Elite | Health | Moves | At first | Later |
|---|---|---|---|---|
| Juggernaut | 230 | Jab, Big Punch, Drop Kick | Rushes, slams the ground when the hero is close (18 damage, at most every 4s; only grabs and hits of 15 damage or more stop it), and resists light hits | Half health: a knockdown under 15 damage can't stop an attack it has started |
| Mirror | 200 | Light Kick, Dash Kick, Uppercut | Adapts | Half health: repeating a type costs 10 health instead of 6 |
| Hive | 170 | Light Kick, Repulse, Lightning Strike | Calls in Swarm every 14s, up to 3 at once. Takes 25% less damage for each one alive | Half health: also heals 1 a second for each Swarm alive |
| Champion | 280 | Jab, Big Punch, Dash Kick, Fireball | Resists light hits | 67% health: Thorns instead, at 4 health a hit. 33%: Adapts instead |

| Act boss | Health | At first | Later |
|---|---|---|---|
| Titan | 380 | Armored. Slams and charges | 60% health: slams twice in a row and charges back and forth. 25%: also leaps, and rushes |
| Stormcaller | 320 | Keeps away. Calls lightning, and blasts the player back when they're close | 60% health: more lightning, faster. 25%: even more |
| Warlord | 280 | Has 2 Guards (40 health; Jab, Big Punch), and takes 75% less damage while any are alive. Leaps | Half health: 3 Guards, and leaps 3 times in a row |

- **Rushes:** stays close and attacks twice as often.
- **Adapts:** takes 80% less damage from the type of the last move that hit it, doesn't flinch, fall or get grabbed by it, and using that type costs the player 6 health. All the hits of one move count as one.
- **Resists light hits:** hits under 15 damage do 50% less and don't make it flinch. Knockdowns and staggers still work, and grabs do full damage.
- A resisted hit shows a grey number and "Resisted".
- **Regenerates:** heals that much a second once it hasn't been hit for 2s.
- Setup and the map say all of this, including what changes later. When it changes, the new trait's name pops up and the body turns that trait's colour.
- After 4 or 5 hits in a row, an elite or boss breaks out: for 2.5s hits still hurt it, but nothing makes it flinch, fall or get grabbed. It also does this when its traits change. An icon over its head shows how long is left.
- An elite's or boss's health is at the top of the screen, with a mark where its traits change, and whether it's guarded (and by how much, for the Hive) or which type it resists.
- When an elite or boss dies, everything it called in dies too.

### Boss attacks

Act bosses have these, and the Juggernaut has a slam with no shockwave that heavy hits can stop. Each marks the ground in red where it will hit, and the mark fills up until it does. Hits hurt the boss during an attack, but nothing stops it. Shields block them like any other hit.

- **Slam:** hits everyone around the boss, then sends out a shockwave.
- **Charge:** runs across the screen along the player's row. The boss is stunned for 1.6s at the end, which is the time to hit it.
- **Leap:** jumps onto where the player was.
- **Lightning:** strikes several marked spots, every other one on the player.
- **Blast:** a quick slam with no shockwave that throws the player far back. The Stormcaller uses it when the player is close.

When the Warlord's Guards are all dead, it enrages: it rushes and leaps more often. New Guards come 16s later.

### Moves

There are 26, in `abilities/`. 13 of them were cut as duplicates and came back so there's enough to offer as rewards. They have no combo bonuses yet: Air Jab, Armored Jab, Body Blow, Drop Kick, Fireball, Hammer Throw, Jab Kick, Lightning Strike, Overhead Throw, Repulse, Shield Toss, Triple Shot and Web Line.

Supers, assists, reactions and poise are not part of the prototype.

## Where the code is

| What | Where |
|---|---|
| The run: health, library, rewards, starting moves | `scripts/run/run.gd` |
| Making a map, and which enemies are on it | `scripts/run/run_map.gd`, `scripts/run/map_node.gd` |
| Enemy types | `enemies/`, `scripts/resources/enemy_type.gd` |
| Elite and boss traits, breaking out | `scripts/resources/enemy_phase.gd`, `scripts/skirmish/enemy_phases.gd` |
| Boss attacks | `scripts/resources/boss_attacks/`, `scripts/skirmish/states/boss_attack_state.gd`, `scripts/skirmish/fx/telegraph.gd`, `scripts/skirmish/combat/shockwave.gd` |
| Boss health bar | `scripts/ui/boss_bar.gd`, in `scenes/fight.tscn` |
| Map, reward and end screens | `scenes/run_map.tscn`, `scenes/move_reward.tscn`, `scenes/run_end.tscn`, `prefabs/ui/run/`, `scripts/ui/run/` |
| Setup screen | `scenes/sequence_setup.tscn`, `scripts/scenes/sequence_setup.gd`, `prefabs/ui/sequence_setup/`, `scripts/ui/ability_card.gd` |
| Combo bonuses | `scripts/resources/combo_bonuses/`, and the chain in `player_brain.gd` |
| Fight setup, and when a fight ends | `scenes/fight.tscn`, `scripts/scenes/fight.gd` |
| How the hero picks targets and moves, the sequence and stamina | `scripts/skirmish/brains/player_brain.gd` |
| Enemy AI and taking turns | `scripts/skirmish/brains/ai_brain.gd`, `scripts/skirmish/brains/states/` |
| Fighter: movement, hits, health | `scripts/skirmish/skirmish_entity.gd` |
| Starting a move, air steering | `scripts/skirmish/states/skirmish_state.gd` |
| Phases of a move, and cutting off recovery | `scripts/skirmish/states/ability_state.gd` |
| Dash | `scripts/skirmish/states/magnet_state.gd` |
| Setup wheel | `scripts/ui/sequence_wheel.gd`, `scripts/ui/sequence_slot.gd` |
| Move bar | `prefabs/ui/skirmish/ability_bar.tscn`, `scripts/ui/ability_bar.gd`, `scripts/ui/ability_slot.gd` |

How it fits together:

- A fighter is a `SkirmishEntity` with a `Brain`. Each tick, the current state asks the brain for an `Intent` and acts on it. The player and the AI share the same states and differ only in their brain.
- `skirmish_entity.tscn` is the base fighter and has no brain. `player_skirmish_entity.tscn` and `ai_skirmish_entity.tscn` inherit from it and add one.
- `Fight` doesn't use `Skirmish`, which is the old team fight. In a `Fight`, `SkirmishEntity.skirmish` is null.

## Common changes

- **Trying a moveset against an elite or boss:** run `scenes/debug/boss_test.tscn`. It has every move, and shows how the last 3 fights went. Escape leaves a fight. The code is `scripts/debug/boss_test.gd`.
- **A move's stamina cost:** `stamina_cost` in its file in `abilities/`.
- **A move's combo bonus:** `combo_bonus` in its file in `abilities/`.
- **A new kind of bonus:** extend `ComboBonus`. On projectile moves only bonus damage works so far.
- **Most moves in a sequence:** `SequenceSetup.MAX_MOVES`.
- **Health, library size, number of rewards and starting moves:** the constants in `Run`.
- **Run length and number of paths:** the constants in `RunMap`.
- **Which enemies show up and when:** `ENCOUNTERS`, `ELITE_ENCOUNTERS` and `BOSSES` in `RunMap`.
- **An elite's or boss's traits:** `phases` in its file in `enemies/`. Each phase replaces the one before.
- **A boss's attacks:** `attacks` and `attack_seconds` in its phases. For a new kind of attack, extend `BossAttack`.
- **Healing:** `ELITE_HEAL` and `CAMPFIRE_HEAL` in `Run`.
- **Number of campfires, and where:** `CAMPFIRES` and `CAMPFIRE_FLOORS` in `RunMap`.
- **When the next wave comes:** `Fight.NEXT_WAVE_AT`.
- **An enemy's health, moves and special traits:** its file in `enemies/`. A new file there also has to be added to `ENCOUNTERS`.
- **Stamina size and refill:** the constants in `PlayerBrain`.
- **Player's wind-up and dash speed:** `hero_startup_scale` and `hero_dash_time_scale` on the Fight node. Both are 0.5, and lower is faster.
- **Enemy wind-up:** `villain_min_startup` on the Fight node.
- **Enemies attacking at once:** `max_attackers` in the enemy's file.
- **Which moves give shields, and how many:** `shields` in the move's file in `abilities/`.
- **Most shields at once, and how long a block lasts:** `MAX_SHIELDS` and `BLOCK_SECONDS` in `SkirmishEntity`.

## The old league game

- The league code is still in the project but the new game doesn't use it. Its title screen is `scenes/title.tscn`.
- It shares the fighter code, so league fights are off balance on this branch: there are fewer moves and fighters no longer block.
- What happens to it isn't decided. Don't delete it without asking.

## Not decided yet

- How the player gets health back during a run.
- The open questions in `RUN_DESIGN.md` and `ENEMY_DESIGN.md`.

Ask before making any other design decision.
