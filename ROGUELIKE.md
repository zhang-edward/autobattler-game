# Roguelike prototype

As of December 2026, the game is changing direction. It was an auto-battler inside a league management sim. It is becoming a roguelike auto-battler: the player builds the hero's chains of moves, and the hero fights by itself. For a while it was a beat 'em up with direct control, which is gone.

This file covers the new direction. `RUN_DESIGN.md` has notes on the run and its map, and `ENEMY_DESIGN.md` on the enemies. Both say which parts are built. `GAME_DESIGN_SPEC.md` describes the old league game, whose code is gone.

## The idea

- The player's only job in a fight is done before it: building the chains. Targeting, moving and attacking are automatic.
- A chain is moves the hero does in order. After the last one, the chain is on cooldown.
- Every move adds its own cooldown to the chain's. So a longer chain takes longer to come back.
- The player starts with 1 chain, and gets another for every elite they beat. A random event can give one too.
- Moves that aren't in a chain are in the inventory. Before each fight, the player can put any of their moves in any chain, in any order. The order matters because of combo bonuses, and because some moves help the next one.
- A chain can have any number of moves.
- Think in setup, glance in the fight. Numbers and rules are for setup. In a fight, whether a move is ready to do something extra should be a yes or no the player can see.
- A run is a map of branching paths. The player picks which fight to take on next.

## Status

| Step | State |
|---|---|
| 1. Moves done in order, and a hero who fights by itself | Done, being playtested |
| 2. One enemy at a time, side-scrolling | Done, being playtested |
| 3. Move bar showing the moves and the next one | Done |
| 4. Setup screen and combo bonuses | Done, being playtested |
| 5. Moves with limited uses | Done, being playtested |
| 6. Moves that add, remove or change other moves | Started: Rally and Warm Up |
| 7. Defense: fatigue and guard breaks | Done, being playtested |
| 8. The run: map, fights, move rewards, win and death screens | Done, being playtested. Nodes are regular fights, elites, random events, a campfire and the act boss |
| 9. Chains, cooldowns and the inventory | Done, being playtested |

Run the project to play. It opens the map, `scenes/map.tscn`. The loop is map, setup, fight, stats, a move reward, and back to the map.

## Rules in the game now

### How the hero fights

The player can't control the hero in a fight, only how fast it plays. Space pauses, and 1, 2 and 3 set the speed. The speed is kept between fights.

- Every fight is one on one, seen from the side. Both fighters stand on the same line, so they only move left and right, and up when they jump or get launched.
- It does the first chain that's ready, from the top one in setup. Once a chain starts, no other chain cuts it off.
- Every chain is ready at the start of a fight. A chain's cooldown starts when its last move is over.
- A stagger, a grab or exhaustion interrupts the chain. It goes on its full cooldown, and starts from the beginning the next time.
- While every chain is on cooldown, the hero keeps away from the enemy and doesn't attack.
- It walks only as close as that move needs, so ranged moves are used from a distance. It attacks as soon as it's in reach.
- If the next move is grounded and the enemy is in the air, it waits for them to land. If a move is only aerial and the enemy isn't in the air, it misses and the chain goes on (see Move types).
- It doesn't dodge, back away or jump. It blocks by itself (see Defense).

### The run

- The map has 9 columns. The player moves along the map's paths from left to right, and every path ends at a campfire and then the act boss. Beating the boss wins the run. Each run has one of the 3 bosses at random.
- The map shows the enemy on every fight's node. On the map and in setup, every enemy is the same horned monster icon, in its type's colour. Elites have more horns, and bosses a crown. Hovering one on the map shows its name and what's special about it.
- Every fight is against one enemy. Enemies get stronger the deeper they are (see Getting stronger).
- 2 or 3 nodes from the 3rd column on are elites, a harder fight. There's always a path around one, and never two in a row.
- The player has 200 health for the whole run. A campfire heals 80, and nothing else does. Besides the one before the boss, there are 2 campfires on columns 4 to 6, never two in a row. Going there means missing that column's fight. At 0, the run is over, even if the enemy dies at the same time.
- A campfire is a choice: heal, or upgrade a move (see Upgrades).
- 2 nodes on columns 2 to 7 are random events (see Random events), never two in a row. They take the place of a regular fight.
- After every fight, the player picks 1 of 3 different moves, or skips. They can be moves the player already has, and every copy has its own uses. The new move goes to the inventory. Buttons there open popups with their chains and inventory, and with the map.
- The player starts with 1 chain. Beating an elite gives another, on top of the move. The only other way to get one is the Combat Simulator event.
- The chains are kept from fight to fight.
- A run starts with 4 moves in the first chain: 3 different ones at random from Jab, One-Two, Uppercut, Air Jab and Breather, and 1 from Rapid Jab, Grab and Lightning Strike. Starting moves are always common.
- How often a move is offered depends on its rarity (see Rarities).
- Runs aren't saved when the game closes.

### Random events

A question mark on the map. The player picks one of two options, and then sees what they got.

| Event | Big option | Small option |
|---|---|---|
| Unstable Serum | Lose 60 health, upgrade 2 moves | Upgrade a random move |
| Cloning Lab | Lose 40 health, copy a move | Copy a random move |
| Glowing Meteor | All moves turn into random upgraded moves | Turn a move into a random move |
| Combat Simulator | Lose 80 health, get another chain | Upgrade a random move |

- The player chooses the moves, unless it says random.
- The event is picked when the player gets there. They don't repeat in a run, and one where no option can be chosen doesn't come up.
- An option that would take the player's last health can't be chosen.
- A copy keeps its upgrade and goes to the inventory. A move that turns into another stays in its place in the chain.
- If the player would have no attacks left, the move turns into an attack.

### Setup

- The top right shows the enemy in the next fight: its health, what's special about it and its chains, with the damage each move does if the ones before it land.
- The player can go back to the map and pick another node until the fight starts.
- Each chain is a row, with its cooldown on the right. The top one goes first in a fight. The inventory is below.
- Drag moves between the chains and the inventory, or around in a chain.
- Every move shows how much cooldown it adds.
- Hovering a move in a chain shows its card.
- The player can't start a fight without an attack in a chain.
- Moves used to have placement rules, such as "right after 2 strikes". They were removed.

### Move types

A move's types say who it can hit. A move can have several.

| Type | Hits | Moves |
|---|---|---|
| Grounded | Anyone on the ground | Every attack except Air Jab and Air Finisher |
| Aerial | Anyone in the air | Uppercut, Rising Uppercut, Skyhook, Air Jab, Air Finisher |
| Downed | Anyone knocked down | Haymaker, Lightning Strike, Grab, Piledriver |
| Passive | Nobody. It gives a bonus instead of attacking | Breather, Empower, Rally |

- Air Jab and Air Finisher are only aerial, so something has to launch the enemy first, such as Uppercut. If the enemy is on the ground or knocked down, they miss: the full recovery plays, and it breaks combos.
- Someone who is exhausted counts as on the ground.
- Moves used to be strikes, aerials, wall slams, grabs or projectiles. Grabs and projectiles still work differently, but they aren't types.
- The card has a tag for each type. In a chain, a move's border has the colour of its least common type: downed, then aerial, then grounded.

### Combo bonuses

Some moves do something extra when the moves landed right before them in the same chain all had one type. A move with several types counts for each of them.

| Move | Charged by | Bonus |
|---|---|---|
| Big Punch | 1 to 5 grounded moves | 8 more damage for each |
| Air Finisher | 2 aerial moves | Double damage |
| Dash Kick | 2 aerial moves | Moves and attacks 1.5 times as fast for 4s |

- A miss starts the count over. Waiting, getting hit, or using a move that doesn't attack doesn't.
- Nothing carries over to the next chain.
- A move that hits several times counts once. A projectile counts as landed when it's fired.
- In setup, a combo move has its bonus icon on it. It glows and the icon lights up if the moves before it would charge it. Hovering it dims the moves that don't charge it.
- In a fight, the dots on a move in the bar fill as the combo builds.
- The move being used pulses in the bar, and burns if it has a bonus. Once it's over, it's dimmed until its chain has recharged.
- The line above each chain in the bar fills up as the chain recharges.

### Lead Jab

8 damage. If it lands, the first hit of the next attack in the chain lands twice. It's for big single hits, such as Big Punch and Haymaker. Moves with many small hits barely gain from it: those are for Rally.

- It skips over moves that don't attack.
- The first hit is the first one that lands. If the whole attack misses, the bonus is lost.
- The move it helps burns in the bar while it's used, the same as for combo bonuses.

### Empower

Doesn't attack. Every use adds 1 damage to every move in its chain, for the rest of the fight.

- It counts for moves before and after it. A move that hits several times gets it on every hit.
- It stays when the chain is interrupted. Two copies in a chain add up.

### Skyhook

10 damage. Throws the enemy up for 1.3s, and can't be blocked. Nobody can block in the air, so the aerial moves after it do full damage, even to elites and bosses.

- A shell still stops it.
- It doesn't launch a boss that is in the middle of a boss attack or has broken out. It still does its damage.

### Rally

Doesn't attack. The move right after it in the chain does 4 more damage on every hit. At the end of a chain, or right before a move that doesn't attack, it does nothing.

### Rapid Jab and its variations

| Move | Hits |
|---|---|
| One-Two | 2 × 9 |
| Rapid Jab | 8 × 4 |
| Flurry | 16 × 2 |

### Cooldowns

Every move adds this to its chain's cooldown:

| Adds | Moves |
|---|---|
| 0.3s | Jab, Lead Jab, Second Wind, Warm Up |
| 0.7s | Air Jab, Air Finisher, Last One Standing, One-Two, Breaking Point |
| 1s | Breather, Empower, Rally, Hook |
| 1.3s | Grab, Rising Uppercut, Uppercut, Skyhook, Rapid Jab, Flurry |
| 2s | Big Punch, Dash Kick, Haymaker, Lightning Strike |
| 3.3s | Piledriver |

- A move that's spent no longer counts for its chain's cooldown, and one that turns into another move counts as the new one.
- A speed boost makes the chains recharge faster too.
- A move should have one clear job.

### Stats after a fight

- Every fight ends with a row for each move: the damage its own hits did, and how many of its uses hit. A blocked hit counts as a hit.
- Moves that help the player also show how much: fatigue recovered, speed boosts, attacks doubled, recoveries from exhaustion, and damage added to the chain.
- Fatigue is what the move added to enemies who blocked. It only shows if there was any.
- A wall slam's damage counts for the move that launched the enemy.

### Upgrades

At a campfire, the player can upgrade a move instead of healing. Every move has one set upgrade, and gets it once. It raises the move's damage, makes its state last longer, or lowers the cooldown it adds. An upgraded move has a + after its name.

| Upgrade | Moves |
|---|---|
| More damage on every hit | Flurry +1, Rapid Jab +1, Air Jab +2, One-Two +3, Last One Standing +3, Lead Jab +4, Jab +4, Warm Up +4, Second Wind +6, Haymaker +10, Piledriver +20 |
| Longer state | Hook +0.4s, Uppercut +0.4s, Rising Uppercut +0.4s, Skyhook +0.4s (all three launch higher), Big Punch +1s, Air Finisher +1s |
| Less cooldown | Breaking Point -0.3s, Dash Kick -0.7s, Grab -0.7s, Lightning Strike -0.7s, Breather -0.7s, Empower -0.7s, Rally -0.7s |

- Only that copy of the move is upgraded.
- An upgraded Warm Up turns into an upgraded Hook, and that into an upgraded Big Punch.

### Rarities

Every move has a rarity. It's for how strong the move gets in a good chain, not for its damage alone.

| Rarity | Odds | Odds after an elite | Moves |
|---|---|---|---|
| Common | 65% | 35% | Jab, One-Two, Air Jab, Rapid Jab, Uppercut, Rising Uppercut, Grab, Lightning Strike, Breather |
| Uncommon | 35% | 40% | Warm Up, Big Punch, Air Finisher, Dash Kick, Haymaker, Piledriver, Second Wind, Flurry, Empower |
| Rare | Never | 25% | Lead Jab, Rally, Skyhook, Breaking Point, Last One Standing |

- **Common:** simple moves that work in any chain.
- **Uncommon:** a big hit, a payoff for the right chain, or a strong effect with a cost.
- **Rare:** a move to build a chain around, since it multiplies other moves or has a very high ceiling.
- Each of the 3 rewards after a fight rolls its rarity with these odds, then is a random move of that rarity. The 3 are always different moves.
- A run only starts with common moves.
- Random events ignore rarity, so a move can still turn into a rare one there.
- The colour of a move's name on its card shows its rarity: white, blue or gold.
- Hook is uncommon, like the Warm Up it comes from. Moves only enemies use are left as common.

### Limited moves

A move with "Limited 2" works twice per fight. After that it's spent, and leaves its chain. Uses count whether the move hits or misses, and everything resets after the fight.

| Move | Limited | What it does |
|---|---|---|
| Piledriver | 1 | A grab for 64 damage |
| Grab | 3 | A grab for 14 damage |
| Second Wind | 3 | Only recovering from exhaustion counts as a use (see Defense) |

- Last One Standing does 10 damage, and twice as much for every move spent so far in the fight.
- Some moves turn into another one in the same place instead, for the rest of the fight. That doesn't count as spent. Warm Up (12 damage) turns into Hook (18) after one use, and Hook into Big Punch.
- When a move leaves, the moves around it close up. If there are no attacks left in any chain, the hero does nothing.
- The number on a limited move in the move bar is its uses left.

### Attacks

- A move counts as used once it starts, whether it hits or misses.
- After a hit, the next move cuts off the recovery. After a miss, the full recovery plays. A projectile counts as a hit when it's fired.

### Dash

- Attacking dashes the hero to the enemy if it's close enough. If the enemy is already in range, the move happens on the spot. If it's too close for the move, the hero dashes back first, or past the enemy to the other side if there's a wall behind.
- An air move used on the ground dashes up into the air.
- Only the player dashes. Enemies walk into range.

### Air and ground

- A ground move waits until the hero has landed.
- An air move works in the air or from the ground.

### Defense

The hero, elites and bosses block by themselves and have a fatigue meter. Regular enemies never block.

- A blocked hit does no damage to health. Its damage is added to the fighter's fatigue instead.
- Fatigue starts at 0 every fight and never goes down by itself. Only moves lower it.
- It stops at full. They still block, but the next hit they block exhausts them: they go down and can't block or act. After that their fatigue is back at 0. The hero is down for 4s, elites and bosses for 3s. Hits that freeze them make it a little longer.
- Hits on someone who is down do normal damage to health, and nothing gets them up early.
- Only grabs and Skyhook go through a block. No enemy on the map has either.
- Nobody can block while they're staggered, airborne, knocked down or grabbed.
- A blocked hit counts as landed for combo bonuses and for cutting off the recovery. It doesn't stagger, but it does set off Thorns.
- The hero has 40 fatigue (`Run.MAX_FATIGUE`). Setup shows how much elites and bosses have.
- A break can interrupt a boss attack.

| Move | What it does |
|---|---|
| Breather | Doesn't attack. Takes away 15 fatigue |
| Haymaker | 39 damage. Adds 10 fatigue |
| Breaking Point | 9 damage, or 54 while fatigue is full. It doesn't use the fatigue up |
| Second Wind | 10 damage. When the hero is exhausted, they get up at once with 0 fatigue and the chain goes on. Works from any chain, 3 times per copy |

- A move changes fatigue whether it hits or misses.
- When a fighter loses fatigue, the amount shows above their head in the fatigue bar's colour.
- The bars are under the health bars at the top. When someone is exhausted, the bar turns grey and empties until the fighter is back up.

### Overtime

- A timer at the top counts down from 90s. It covers the whole fight.
- At 0, overtime starts. The hero and the enemy take damage every 0.25s until the fight ends. It is 1 damage for the first 2 seconds, then doubles every 2 seconds: 2, 4, 8, 16 and so on.
- Nothing blocks or lowers this damage. If the hero and the enemy die at the same time, the run is lost.

### Hits

- A normal hit does damage but doesn't interrupt the target. This goes for the hero and the enemies.
- Grabs interrupt. They hold the target, then let go.
- There's no knockback.

### States

Some of the heavier moves put the target in a state, which interrupts its chain. Every hit of theirs that isn't blocked does it. Enemies' moves do it to the hero too. The move's card shows the state and how long it lasts. Light moves like Jab, One-Two and Rapid Jab only do damage, or they would lock an enemy down.

| State | What it does | What it sets up | Moves |
|---|---|---|---|
| Stagger | A short stun, as long as the move's `hitstun` (0.35s to 1.1s) | Any move | Dash Kick, Hook |
| Airborne | Thrown up until they land, 1s to 1.5s | Aerial moves do 1.5 times the damage. Moves that can't hit someone in the air wait for them to land | Uppercut, Rising Uppercut, Skyhook |
| Knockdown | On the floor for 1.5s | Only downed moves hit them. Grounded moves wait for them to get up, and moves that are only aerial miss | Big Punch, Air Finisher. Enemies: Body Blow, Drop Kick, Energy Blast |

- A blocked hit never causes a state. A hit on a shell doesn't either.
- So the hero, elites and bosses are only open to one while they can't block: exhausted, grabbed, or already in a state. Regular enemies always are. Skyhook is the exception, as it can't be blocked.
- A knockdown on someone in the air slams them down first. They count as down from the moment they're slammed.
- Any hit on someone airborne keeps them up a little longer.
- Someone who is exhausted is already down, so staggers and knockdowns do nothing more. Every move still hits them. They can be thrown up, and go back down if they're still exhausted when they land.
- The rest of a move that has already started still hits someone who gets knocked down.

### Enemies

- Every enemy has 1.125 times the health in the tables below, and its hits do 0.67 times the damage of their moves. This was set when the hero attacked without a break, before cooldowns.
- Their attacks take at least 0.5s to wind up.
- They fight with chains, by the same rules as the hero: they do the first ready one in order, every move adds its cooldown, combo bonuses count, and a stagger, a grab or exhaustion interrupts it. Their chains recharge twice as fast as the player's. A chain in the tables is moves joined by →.
- Their moves don't have limited uses, and while every chain is on cooldown they stay close.
- Regular enemies never block.
- Every regular enemy is a test of how the player built their chains. It has one rule that asks for something, and one short chain of plain Jabs and Light Kicks.

| Enemy | Health | Chain | Rule | Asks for |
|---|---|---|---|---|
| Thorns | 230 | Light Kick → Jab → Light Kick | Each hit the player lands costs them 2 health | A few big hits |
| Shell | 200 | Jab → Light Kick → Jab | Its shell takes 15 hits to break. Until then, hits do nothing else. After that, hits do 50% more damage | Many hits |
| Regenerator | 260 | Light Kick → Light Kick → Jab | Heals 12 a second once it hasn't been hit for 1s | No gaps between attacks |
| Interruptor | 240 | Light Kick → Jab → Jab | Staggers the player when they start a 4th move in a row in a chain, which puts the chain on its full cooldown | Short chains |
| Decay | 240 | Jab → Jab → Light Kick | The player does 10% less damage every 5s, down to 20% of it | A lot of damage early |
| Exhaust Punisher | 240 | Jab → Light Kick → Jab | When the player gets exhausted, it drops what it's doing for a long combo: Jab → Light Kick → Jab → Rapid Jab → Light Kick → Big Punch, about 100 to 115 damage | Keeping fatigue down |

- The shell only counts hits, not damage. How much is left shows under the enemy's health.
- Overtime damage goes through the shell.
- Brawler, Berserker and Grappler are still in `enemies/`, but they aren't on the map.

Thorns damage doesn't interrupt the player, but it can kill them.

### Getting stronger

The player can't choose their first moves, so the first enemies are weak enough to beat without the right answer to their rule. The health and rules in the table above are at full strength. Regular enemies have this share of them:

| Column | Health | Damage | Thorns | Shell | Regenerator | Interruptor | Decay |
|---|---|---|---|---|---|---|---|
| 1 | 45% | 50% | 1 | 6 hits | 5 a second | 6th move | 4% |
| 2 | 63% | 58% | 1 | 8 hits | 7 a second | 6th move | 6% |
| 3 | 80% | 67% | 1 | 11 hits | 8 a second | 5th move | 7% |
| 4 | 98% | 75% | 2 | 13 hits | 10 a second | 5th move | 9% |
| 5 | 115% | 83% | 2 | 15 hits | 12 a second | 4th move | 10% |
| 6 | 133% | 92% | 2 | 15 hits | 12 a second | 4th move | 10% |
| 7 | 150% | 100% | 2 | 15 hits | 12 a second | 4th move | 10% |

- The Exhaust Punisher's combo only gets weaker through its damage.
- Elites have 10% more health for every column after the 3rd. Their damage and rule stay the same.
- Bosses are always the same.
- Setup and the map show an enemy's numbers for its column.

### Elites and bosses

Every enemy is about the hero's size. Elites and bosses have longer chains than regular enemies. The first one has a Breather in it, and the second starts with Empower.

Each elite has the rule of one regular enemy (in bold), and it never changes during the fight:

| Elite | Health | Fatigue | Chains | Rule |
|---|---|---|---|---|
| Juggernaut | 160 | 40 | Empower → Jab → Light Kick → Jab → Big Punch; Jab → Light Kick → Breather → Jab → Body Blow | **Shell**, 20 hits |
| Marksman | 160 | 30 | Empower → Triple Shot → Fireball → Triple Shot; Triple Shot → Breather → Triple Shot → Fireball | **Decay**. Keeps its distance |
| Mirror | 160 | 40 | Empower → Light Kick → Jab → Light Kick → Uppercut; Jab → Light Kick → Breather → Jab → Dash Kick | **Thorns** |
| Champion | 180 | 45 | Empower → Dash Kick → Jab → Light Kick → Drop Kick; Jab → Jab → Breather → Light Kick → Dash Kick | **Exhaust Punisher**. Rushes |

| Act boss | Health | Fatigue | Chains | At first | Later |
|---|---|---|---|---|---|
| Titan | 380 | 100 | Empower → Jab → Light Kick → Jab → Body Blow → Big Punch; Jab → Jab → Breather → Light Kick → Jab → Body Blow | **Shell**, 20 hits, and **Exhaust Punisher**. Slams and charges | 60% health: slams twice in a row and charges back and forth. 25%: also leaps, and rushes |
| Stormcaller | 320 | 80 | Empower → Triple Shot → Energy Blast → Triple Shot → Fireball; Triple Shot → Breather → Triple Shot → Energy Blast → Triple Shot | **Regenerator**, 8 a second, and **Decay**. Keeps away. Calls lightning, and blasts the player when they're close | 60% health: more lightning, faster. 25%: even more |
| Warlord | 360 | 80 | Empower → Jab → Dash Kick → Jab → Light Kick → Big Punch; Jab → Light Kick → Breather → Jab → Jab → Dash Kick | **Interruptor** and **Thorns**. Leaps | Half health: leaps 3 times in a row |

- Each act boss has the rules of two regular enemies (in bold) for the whole fight. Only its attacks change as its health drops.
- A boss's shell comes before its block: hits on it don't cause fatigue. The shell shows in place of the fatigue bar until it breaks.
- **Rushes:** stays close and attacks twice as often.
- Resisting light hits (`light_resistance`) or moves that share a type with the last one that hit them (`type_resistance`) still works in an `EnemyPhase`, but no enemy uses either.
- Setup and the map say all of this, including what changes later for a boss. When it changes, the new trait's name pops up and the body turns that trait's colour.
- After 4 or 5 hits in a row while it's staggered or grabbed, a boss breaks out: for 2.5s hits still hurt it, but it can't be staggered or grabbed. It also does this when its traits change. An icon over its head shows how long is left.
- Every enemy's health is at the top right, with its fatigue if it can block. For elites and bosses, it also marks where a boss's attacks change.

### Boss attacks

Act bosses have these. Each marks the floor in red where it will hit, and the mark fills up until it does. A boss only starts one between chains. Only exhaustion stops a boss during an attack. They can all be blocked. 

- **Slam:** hits all around the boss, then sends a shockwave both ways.
- **Charge:** runs across the screen. The boss is stunned for 1.6s at the end, which is the time to hit it.
- **Leap:** jumps onto where the player was.
- **Lightning:** strikes several marked spots, every other one on the player.
- **Blast:** a quick slam with no shockwave. The Stormcaller uses it when the player is close.

### Moves

The player can get 23:

- **Grounded:** Jab, Lead Jab, Rapid Jab, Dash Kick, Big Punch, Last One Standing, Second Wind, One-Two, Flurry, Warm Up, Breaking Point.
- **Grounded and aerial:** Uppercut, Rising Uppercut, Skyhook.
- **Grounded and downed:** Haymaker, Grab, Piledriver, Lightning Strike.
- **Aerial:** Air Jab, Air Finisher.
- **Passive:** Breather, Empower, Rally.

Moves are in `abilities/`. Hook is in `abilities/evolved/`, as the player only gets it from Warm Up. The player can't get the ones in `CUT_MOVES` in `Run`, but enemies use them.

## Where the code is

| What | Where |
|---|---|
| The run: health, chains, inventory, rewards, starting moves | `scripts/run/run.gd`, `scripts/run/chain.gd` |
| Making a map, and which enemies are on it | `scripts/run/map.gd`, `scripts/run/map_node.gd` |
| Enemy types | `enemies/`, `scripts/resources/enemy_type.gd` |
| Elite and boss traits, bosses breaking out | `scripts/resources/enemy_phase.gd`, `scripts/skirmish/enemy_phases.gd` |
| Regular enemies' rules | `scripts/skirmish/enemy_traits.gd`. The shell is in `skirmish_entity.gd`, the punish combo in `enemy_brain.gd`, and healing in `enemy_phases.gd` |
| Boss attacks | `scripts/resources/boss_attacks/`, `scripts/skirmish/states/boss_attack_state.gd`, `scripts/skirmish/fx/telegraph.gd`, `scripts/skirmish/combat/shockwave.gd` |
| Health and fatigue bars | `scripts/ui/hero_bar.gd`, `scripts/ui/enemy_bar.gd` and `scripts/ui/fatigue_bar.gd`, in `scenes/skirmish.tscn` |
| Map, reward, campfire and end screens | `scenes/map.tscn`, `scenes/move_reward.tscn`, `scenes/campfire.tscn`, `scenes/run_end.tscn`, `prefabs/ui/run/`, `scripts/ui/run/`, `scripts/ui/screen_popup.gd` |
| Random events | `scripts/run/random_event.gd`, `scripts/run/event_option.gd`, `scenes/random_event.tscn`, `scripts/scenes/random_event_screen.gd` |
| The map, on its own screen and on the reward screen | `scripts/ui/run/map_area.gd`, `scripts/ui/run/map_node_button.gd` |
| Setup screen | `scenes/sequence_setup.tscn`, `scripts/scenes/sequence_setup.gd`, `prefabs/ui/sequence_setup/`, `scripts/ui/ability_card.gd` |
| What moves do besides hitting, combo bonuses included | `scripts/resources/effects/`. `ability_effect.gd` lists everything an effect can do |
| Fight setup, and when a fight ends | `scenes/skirmish.tscn`, `scripts/scenes/skirmish.gd` |
| How the hero moves between chains and dashes | `scripts/skirmish/brains/player_brain.gd` |
| The chain rules both sides share, moves being spent or replaced | `scripts/skirmish/brains/chain_brain.gd` |
| Enemy AI | `scripts/skirmish/brains/enemy_brain.gd` |
| States hits cause | `scripts/skirmish/combat/hit_config.gd`, `_react_to_hit` in `skirmish_entity.gd`, and `hurt_state.gd`, `ragdoll_state.gd` (airborne) and `knockdown_state.gd` in `scripts/skirmish/states/` |
| Upgrades | `scripts/resources/move_upgrade.gd`, `upgraded()` in `scripts/resources/ability.gd`, `scripts/scenes/campfire.gd` |
| Fighter: movement, hits, health, fatigue | `scripts/skirmish/skirmish_entity.gd`, with its stats and boosts in `scripts/resources/entity_config.gd` |
| Starting a move, air steering | `scripts/skirmish/states/skirmish_state.gd` |
| Phases of a move, and cutting off recovery | `scripts/skirmish/states/ability_state.gd` |
| Dash | `scripts/skirmish/states/magnet_state.gd` |
| Chains in setup and on the reward screen | `scripts/ui/chain_row.gd`, `scripts/ui/sequence_slot.gd` |
| Stats about every fight | `scripts/skirmish/skirmish_log.gd`, which adds a line to `telemetry/fights.jsonl`. The file isn't in git |
| Stats screen after a fight | `prefabs/ui/skirmish/skirmish_stats_panel.tscn`, `scripts/ui/skirmish_stats_panel.gd`, with the numbers from `skirmish_log.gd` |
| Move bar | `prefabs/ui/skirmish/ability_bar.tscn`, `scripts/ui/ability_bar.gd`, `scripts/ui/chain_bar.gd`, `scripts/ui/ability_slot.gd` |

How it fits together:

- A fighter is a `SkirmishEntity` with a `ChainBrain`. Each tick, the current state asks the brain for an `Intent` and acts on it. The player and the enemies share the same states and most of their brain.
- `skirmish_entity.tscn` is the base fighter and has no brain. `player_skirmish_entity.tscn` and `enemy_skirmish_entity.tscn` inherit from it and add one.
- An `Ability` is how a move hits: melee, rapid jab, multi-hit, grab, projectile, or nothing. Everything else it does is in its list of `effects`. The brain, the states and the screens ask every effect the same questions and never check for a certain move.

## Common changes

- **Trying a moveset against an elite or boss:** run `scenes/debug/boss_test.tscn`. It has every move to pick from, and shows how the last 3 fights went. The Leave fight button or Escape leaves a fight. The code is `scripts/debug/boss_test.gd`.
- **Comparing moves:** run `scenes/debug/move_browser.tscn`. It's a table of every move, sorted by the column that's clicked. Selecting a move shows its effects and its damage in each situation, and can try it in a fight, which can be left the same way. The code is `scripts/debug/move_browser.gd`.
- **A hit's state:** `state` on the hit in the move's file. `hitstun` is how long a stagger lasts, `knockdown_seconds` a knockdown, and `launch` how high airborne goes.
- **How long a knockdown lasts by default:** `SECONDS` in `KnockdownState`.
- **Making a hit go through a block:** `ignores_block` on the hit in the move's file.
- **Who a move can hit:** `types` in the move's file. Without any, it's passive.
- **How much more aerials do to someone airborne:** `AIRBORNE_AERIAL_DAMAGE_SCALE` in `SkirmishEntity`.
- **What a move's upgrade does:** `upgrade` in its file, a `MoveUpgrade`. Without one, it can't be upgraded.
- **Which moves the player can't get:** `CUT_MOVES` in `Run`. Enemies can still use them.
- **What a move does besides hitting:** `effects` in its file in `abilities/`. A move can have several.
- **A new kind of effect:** extend `AbilityEffect`, or `ComboBonus` if the moves before it have to charge it. Override what it needs, including the text on the card. Nothing else has to change, unless it needs something no effect does yet.
- **A move's uses and what it becomes:** `LimitedEffect` and `TurnIntoEffect` in its effects.
- **How much cooldown a move adds:** `chain_cooldown` in its file in `abilities/`. Enemies use the same number.
- **How many chains the player has:** `STARTING_CHAINS` in `Run`. `clear_node` there adds one for an elite, and the Combat Simulator in `RandomEvent` gives one.
- **When overtime starts:** `FIGHT_SECONDS` in `Skirmish`.
- **How fast overtime kills:** `OVERTIME_HIT_SECONDS` and `OVERTIME_HITS_PER_STEP` in `Skirmish`.
- **How far the hero keeps away between chains:** `BACK_OFF_START` and `BACK_OFF_STOP` in `PlayerBrain`.
- **What a run can start with:** `BASIC_MOVES`, `STARTING_BASICS` and `STARTING_SPECIALS` in `Run`. Only put common moves there.
- **How much Empower and Rally add:** `damage` in the effect in their files.
- **How many hits a rapid jab has:** `jab_count` and `jab_interval` in its file.
- **Health and number of rewards:** the constants in `Run`.
- **A move's rarity:** `rarity` in its file in `abilities/`. The odds are `RARITY_ODDS` in `Run`, and `ELITE_RARITY_ODDS` after an elite. Each has to add up to 100. The colours are `RARITY_COLORS` in `UIStyle`.
- **Run length and number of paths:** the constants in `Map`.
- **A regular enemy's rule:** `thorns_damage`, `shell_hits`, `interrupts_after`, `decay` and `punish_chain` in its file in `enemies/`. A boss has them in its phases. The numbers that aren't there are in `EnemyTraits`, `EnemyPhases` (`REGEN_DELAY`) and `SkirmishEntity` (`BROKEN_SHELL_DAMAGE_SCALE`).
- **Which enemies show up and when:** `ENEMIES`, `ELITES` and `BOSSES` in `Map`.
- **An elite's or boss's traits:** `phases` in its file in `enemies/`. Elites only have one. Each of a boss's phases replaces the one before.
- **A boss's attacks:** `attacks` and `attack_seconds` in its phases. For a new kind of attack, extend `BossAttack`.
- **Healing:** `CAMPFIRE_HEAL` in `Run`.
- **Number of campfires, and where:** `CAMPFIRES` and `CAMPFIRE_FLOORS` in `Map`.
- **Number of random events, and where:** `EVENTS` and `EVENT_FLOORS` in `Map`.
- **A random event's options and numbers, or a new event:** `all` in `RandomEvent`. For a new kind of change, add to `Change` in `EventOption`.
- **Where the floor is, and where the fighters start:** `FLOOR_Y`, `HERO_X` and `VILLAIN_X` in `Skirmish`. The background's bands are in `skirmish.tscn`.
- **An enemy's health, chains and special traits:** its file in `enemies/`. A new file there also has to be added to `ENEMIES`.
- **Player's wind-up and dash speed:** `hero_startup_scale` and `hero_dash_time_scale` on the Skirmish node. Both are 0.5, and lower is faster.
- **Health and damage of all enemies:** `HEALTH_SCALE` and `DAMAGE_SCALE` in `EnemyType`. Health in `enemies/` is before scaling.
- **How enemies get stronger along the map:** the constants from `FIRST_HEALTH` to `ELITE_HEALTH_PER_FLOOR` in `EnemyType`, and `at_floor` there.
- **Enemy wind-up:** `villain_min_startup` on the Skirmish node.
- **How much fatigue a move adds or takes away:** `FatigueEffect` in its effects.
- **How much fatigue is full:** `MAX_FATIGUE` in `Run` for the hero, and `max_fatigue` in the enemy's file.
- **How far a stagger pushes:** `KNOCKBACK_SCALE` in `SkirmishEntity`. It's 0, so it doesn't.
- **How often enemies attack:** `COOLDOWN_SCALE` in `EnemyType`, and `DISTANCE` in `EnemyBrain` for how close they stay in between.
- **How long exhaustion lasts:** `hero_exhausted_seconds` and `villain_exhausted_seconds` on the Skirmish node.

## Not decided yet

- How the player gets health back during a run.
- The open questions in `RUN_DESIGN.md` and `ENEMY_DESIGN.md`.

Ask before making any other design decision.
