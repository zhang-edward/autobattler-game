# Roguelike prototype

As of December 2026, the game is changing direction. It was an auto-battler inside a league management sim. It is becoming a roguelike beat 'em up where the player controls the hero directly.

This file covers the new direction. `ENEMY_DESIGN.md` has notes on enemies that aren't built yet. `GAME_DESIGN_SPEC.md` describes the old league game.

## The idea

- The player moves, jumps, blocks and attacks, like in a regular beat 'em up.
- There is one attack button. The hero has an ordered sequence of moves, and each press does the next move, as in Stick It to the Stickman. After the last move it loops to the first.
- Before each fight, the player builds their sequence from an inventory of moves. Some moves have rules about where they can go, so building it is a puzzle, a bit like a deck builder.
- A sequence has at most 6 moves, so it can be kept track of in a fight. It can be shorter, but moves should be designed so that short sequences are usually worse than varied ones.
- The goal for now is a very simple prototype: a linear series of fights.

## Status

| Step | State |
|---|---|
| 1. Player control and the attack sequence | Done |
| 2. Several enemies at once | Done |
| 3. Move bar showing the sequence and the next move | Done |
| 4. Setup screen, placement rules and stamina | Done, being playtested |
| 5. Moves with limited uses, and junk moves that hurt the player | Next |
| 6. Moves that add, remove or change other moves in the sequence | Not started |
| 7. Defensive moves in their own sequence | Not started |
| 8. The run: series of fights, move rewards, win and death screens | Not started |

Run the project to play. It opens `scenes/sequence_setup.tscn`. The Fight button starts `scenes/fight.tscn`: the player against three enemies. When all the enemies or the player are dead, it goes back to setup with the same sequence.

## Rules in the game now

### Controls

Keyboard only. Gamepad support isn't wanted for now.

| Action | Key |
|---|---|
| Move | Arrow keys |
| Jump | Z |
| Attack | X |
| Block | C |

### Setup

- The player owns single copies of moves. The test inventory has one of each of the 13.
- The sequence is a wheel of up to 6 moves, clockwise from the top. Once it's full, the other cards are faded and can't be added. Click a card to add it, or drag it to a certain place. Drag a move around the wheel to reorder, or off it to remove.
- Clicking a move on the wheel selects it: its card shows in the middle, with a Remove button. With nothing selected, the middle shows a move that breaks its rule, if any.
- A move whose rule isn't met turns red, and the fight can't start.
- The sequence loops, so the last move counts as right before the first. A move can't meet its own rule.
- Rules are only checked in setup, not during a fight.

| Move | Rule |
|---|---|
| Big Punch | Right after 2 strikes |
| Side Kick | No other wall slams |
| Rapid Jab | Between 2 strikes |
| Dash Kick | Not right after a strike |
| Energy Blast | Right after a wall slam |
| Uppercut | Right before an aerial |
| Rising Uppercut | Right after a knockdown |
| Air Finisher | 2 aerials anywhere earlier |
| Grab | Right after 2 different types |

Jab, Light Kick, Air Punch and Dive Kick have no rule.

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
- Only one attacks at a time. The others wait at a distance and spread out. An attacker who gets hit loses their turn.
- Their attacks take at least 0.5s to wind up, so the player can react.
- They use Jab and Big Punch, with cooldowns. They never block.

### Moves

There are 13, in `abilities/`:

- **Ground:** Jab, Light Kick, Rapid Jab, Dash Kick, Side Kick, Big Punch, Uppercut, Rising Uppercut, Grab, Energy Blast.
- **Air:** Air Punch (`air_jab_2.tres`), Air Finisher, Dive Kick.
- **Always knock down:** Side Kick, Big Punch, Uppercut, Rising Uppercut, Grab.

Another 13 were deleted because they duplicated these. They're in git history.

Supers, assists, reactions and poise are not part of the prototype.

## Where the code is

| What | Where |
|---|---|
| Setup screen | `scenes/sequence_setup.tscn`, `scripts/scenes/sequence_setup.gd`, `prefabs/ui/sequence_setup/`, `scripts/ui/ability_card.gd` |
| Placement rules | `scripts/resources/ability_rules/` |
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

- **A move's rules or stamina cost:** `rules` and `stamina_cost` in its file in `abilities/`.
- **A new kind of rule:** extend `AbilityRule`.
- **A move's combo bonus:** `combo_bonus` in its file in `abilities/`.
- **A new kind of bonus:** extend `ComboBonus`. On projectile moves only bonus damage works so far.
- **Most moves in a sequence:** `SequenceSetup.MAX_MOVES`.
- **Test inventory:** `inventory` on the SequenceSetup node.
- **Stamina size and refill:** the constants in `PlayerBrain`.
- **Enemy moves:** `villain_abilities` on the Fight node. `hero_abilities` is only used when the fight scene is run on its own.
- **Number of enemies:** duplicate or delete a Villain node under Battlefield. No other setup is needed.
- **Player's wind-up and dash speed:** `hero_startup_scale` and `hero_dash_time_scale` on the Fight node. Both are 0.5, and lower is faster.
- **Enemy wind-up:** `villain_min_startup` on the Fight node.
- **Enemies attacking at once:** `AIBrain.MAX_ATTACKERS`.
- **Block length and cooldown:** the constants in `BlockState`.

## The old league game

- The league code is still in the project but the new game doesn't use it. Its title screen is `scenes/title.tscn`.
- It shares the fighter code, so league fights are off balance on this branch: there are fewer moves and fighters no longer block.
- What happens to it isn't decided. Don't delete it without asking.

## Not decided yet

These are proposed defaults for the run. Confirm them before building.

- 8 fights in a run, the last one a boss.
- After each fight, pick 1 of 3 moves to add to the inventory.
- Health carries over, with a small heal between fights.
- Death starts the run over. No permanent upgrades.

Ask before making any other design decision.
