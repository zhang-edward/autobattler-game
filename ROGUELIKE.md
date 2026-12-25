# Roguelike prototype

As of December 2026, the game is changing direction. It was an auto-battler inside a league management sim. It is becoming a roguelike beat 'em up where the player controls the hero directly.

This file covers the new direction. `RUN_DESIGN.md` has notes on the run and its map, and `ENEMY_DESIGN.md` on the enemies. Both say which parts are built. `GAME_DESIGN_SPEC.md` describes the old league game.

## The idea

- The player moves, jumps, blocks and attacks, like in a regular beat 'em up.
- There is one attack button. The hero has an ordered sequence of moves, and each press does the next move, as in Stick It to the Stickman. After the last move it loops to the first.
- Before each fight, the player builds their sequence from a library of moves. Any move can go anywhere. The order matters because of combo bonuses.
- A sequence has at most 6 moves, so it can be kept track of in a fight. It can be shorter, but moves should be designed so that short sequences are usually worse than varied ones.
- A run is a map of branching paths. The player picks which fight to take on next.

## Status

| Step | State |
|---|---|
| 1. Player control and the attack sequence | Done |
| 2. Several enemies at once | Done |
| 3. Move bar showing the sequence and the next move | Done |
| 4. Setup screen, combo bonuses and stamina | Done, being playtested |
| 5. Moves with limited uses, and junk moves that hurt the player | Next |
| 6. Moves that add, remove or change other moves in the sequence | Not started |
| 7. Defensive moves in their own sequence | Not started |
| 8. The run: map, fights, move rewards, win and death screens | Done, being playtested. Every node is a fight |

Run the project to play. It opens the map, `scenes/run_map.tscn`. The loop is map, setup, fight, move reward, and back to the map.

## Rules in the game now

### Controls

Keyboard only. Gamepad support isn't wanted for now.

| Action | Key |
|---|---|
| Move | Arrow keys |
| Jump | Z |
| Attack | X |
| Block | C |

### The run

- A run is 8 encounters. The player moves along the map's paths from left to right, and every path ends at the same last encounter. Beating it wins the run.
- The map shows the enemies on every node. On the map and in setup, every enemy is the same horned monster icon, in its type's colour. Hovering one on the map shows its name and what's special about it.
- The player has 200 health for the whole run. Nothing heals it between fights. At 0, the run is over, even if the last enemy dies at the same time.
- After each fight but the last, the player picks 1 of 3 moves they don't own, or skips.
- The library holds 20 moves, one copy of each. When it's full, a new move has to replace one, which also comes off the wheel.
- The sequence is kept from fight to fight.
- A run starts with Jab, Light Kick, Dash Kick, Uppercut, Air Punch and Dive Kick.
- Runs aren't saved when the game closes.

### Setup

- The top right shows the enemies in the next fight: how many, their health, what's special about them and their attacks.
- The player can go back to the map and pick another node until the fight starts.
- The sequence is a wheel of up to 6 moves, clockwise from the top. Once it's full, the other cards are faded and can't be added. Click a card to add it, or drag it to a certain place. Drag a move around the wheel to reorder, or off it to remove.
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

- Missing or getting hit breaks the chain. Blocking a hit or waiting doesn't.
- The chain carries over when the sequence loops. A move can't charge itself.
- A move that hits several times counts once. A projectile counts as landed when it's fired.
- In setup, a combo move has its bonus icon on it. It glows and the icon lights up if the sequence would charge it. Selecting it wraps a band around it and the moves before it that count, gold if it's charged. Moves that don't charge it are dimmed.
- In a fight, the dots on a move in the bar fill as the chain builds. When the next move's bonus is ready, it burns and pulses. The wheel is only for setup.

### Stamina

- Every attack costs stamina, whether it hits or misses. Without enough for the next move, the attack button does nothing.
- It refills over time, starting 0.8s after the last attack ends.
- Blocking is free for now. The plan is for defensive moves to share this bar.

### Attack sequence

- The sequence keeps its place. It doesn't reset over time or when the player is hit.
- A move counts as used once it starts, whether it hits or misses.
- After a hit, the next press cuts off the move's recovery. After a miss, the full recovery plays. A projectile counts as a hit when it's fired.
- The player's moves have no cooldowns.
- A press is remembered for 0.2s, so pressing slightly early works.

### Dash

- Attacking dashes the player to the nearest enemy on the side they're facing, if one is close enough. If the enemy is already in range, or too far away, the move happens on the spot.
- An air move used on the ground dashes up into the air. It goes to a launched enemy if one is in range, otherwise straight up.
- Only the player dashes. Enemies walk into range.

### Air and ground

- A ground move does nothing in the air. The sequence keeps its place.
- An air move works in the air or from the ground.

### Defense

- A block stops all damage for 0.4s, from any side, with a 1s cooldown. Grabs go through it.
- Blocking works while standing, walking or in an attack's recovery. It doesn't work in the air.
- Block has its own button and is never part of the sequence. There is no dodge for now.

### Hits

- Every hit makes the target flinch.
- A move always knocks down or never does. There is no knockdown chance.

### Enemies

- Each enemy has its own health.
- Usually only one attacks at a time. The others wait at a distance and spread out. An attacker who gets hit loses their turn.
- Their attacks take at least 0.5s to wind up, so the player can react.
- Their moves have cooldowns. They never block.

| Enemy | Health | Moves | Special |
|---|---|---|---|
| Brawler | 60 | Jab, Big Punch | |
| Swarm | 15 | Jab | Small, and two attack at a time |
| Armored | 90 | Big Punch, Body Blow | Only flinches at 15 damage or more, knockdowns and staggers |
| Thorns | 60 | Jab, Light Kick | Each hit the player lands costs them 2 health |

Thorns damage doesn't make the player flinch or break their chain, but it can kill them.

### Moves

There are 26, in `abilities/`. 13 of them were cut as duplicates and came back so there's enough to offer as rewards. They have no combo bonuses yet: Air Jab, Armored Jab, Body Blow, Drop Kick, Fireball, Hammer Throw, Jab Kick, Lightning Strike, Overhead Throw, Repulse, Shield Toss, Triple Shot and Web Line.

Supers, assists, reactions and poise are not part of the prototype.

## Where the code is

| What | Where |
|---|---|
| The run: health, library, rewards, starting moves | `scripts/run/run.gd` |
| Making a map, and which enemies are on it | `scripts/run/run_map.gd`, `scripts/run/map_node.gd` |
| Enemy types | `enemies/`, `scripts/resources/enemy_type.gd` |
| Map, reward and end screens | `scenes/run_map.tscn`, `scenes/move_reward.tscn`, `scenes/run_end.tscn`, `prefabs/ui/run/`, `scripts/ui/run/` |
| Setup screen | `scenes/sequence_setup.tscn`, `scripts/scenes/sequence_setup.gd`, `prefabs/ui/sequence_setup/`, `scripts/ui/ability_card.gd` |
| Combo bonuses | `scripts/resources/combo_bonuses/`, and the chain in `player_brain.gd` |
| Fight setup, and when a fight ends | `scenes/fight.tscn`, `scripts/scenes/fight.gd` |
| Player input, the sequence and stamina | `scripts/skirmish/brains/player_brain.gd` |
| Enemy AI and taking turns | `scripts/skirmish/brains/ai_brain.gd`, `scripts/skirmish/brains/states/` |
| Fighter: movement, hits, health | `scripts/skirmish/skirmish_entity.gd` |
| Starting a move, blocking, air steering | `scripts/skirmish/states/skirmish_state.gd` |
| Phases of a move, and cutting off recovery | `scripts/skirmish/states/ability_state.gd` |
| Dash | `scripts/skirmish/states/magnet_state.gd` |
| Block | `scripts/skirmish/states/block_state.gd` |
| Setup wheel | `scripts/ui/sequence_wheel.gd`, `scripts/ui/sequence_slot.gd` |
| Move bar | `prefabs/ui/skirmish/ability_bar.tscn`, `scripts/ui/ability_bar.gd`, `scripts/ui/ability_slot.gd` |

How it fits together:

- A fighter is a `SkirmishEntity` with a `Brain`. Each tick, the current state asks the brain for an `Intent` and acts on it. The player and the AI share the same states and differ only in their brain.
- `skirmish_entity.tscn` is the base fighter and has no brain. `player_skirmish_entity.tscn` and `ai_skirmish_entity.tscn` inherit from it and add one.
- `Fight` doesn't use `Skirmish`, which is the old team fight. In a `Fight`, `SkirmishEntity.skirmish` is null.

## Common changes

- **A move's stamina cost:** `stamina_cost` in its file in `abilities/`.
- **A move's combo bonus:** `combo_bonus` in its file in `abilities/`.
- **A new kind of bonus:** extend `ComboBonus`. On projectile moves only bonus damage works so far.
- **Most moves in a sequence:** `SequenceSetup.MAX_MOVES`.
- **Health, library size, number of rewards and starting moves:** the constants in `Run`.
- **Run length and number of paths:** the constants in `RunMap`.
- **Which enemies show up and when:** `RunMap.ENCOUNTERS`.
- **An enemy's health, moves and special traits:** its file in `enemies/`. A new file there also has to be added to `ENCOUNTERS`.
- **Stamina size and refill:** the constants in `PlayerBrain`.
- **Player's wind-up and dash speed:** `hero_startup_scale` and `hero_dash_time_scale` on the Fight node. Both are 0.5, and lower is faster.
- **Enemy wind-up:** `villain_min_startup` on the Fight node.
- **Enemies attacking at once:** `max_attackers` in the enemy's file.
- **Block length and cooldown:** the constants in `BlockState`.

## The old league game

- The league code is still in the project but the new game doesn't use it. Its title screen is `scenes/title.tscn`.
- It shares the fighter code, so league fights are off balance on this branch: there are fewer moves and fighters no longer block.
- What happens to it isn't decided. Don't delete it without asking.

## Not decided yet

- How the player gets health back during a run.
- The open questions in `RUN_DESIGN.md` and `ENEMY_DESIGN.md`.

Ask before making any other design decision.
