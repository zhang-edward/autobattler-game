# Enemy design notes

Notes for the roguelike in `ROGUELIKE.md`. Swarm, Armored and Thorns have a first version, without art of their own: they're tinted and resized for now. Brawler, a plain enemy with no test, is also in the game. Three act bosses and four elites are built too, and `ROGUELIKE.md` lists them. Nothing else here is built yet.

## The idea

Each kind of enemy or fight is a test, and the player's build has to hold the answer. The fight asks a question ("can you deal with being surrounded?"), and the player can answer it in three ways:

- **Moves:** what a move does by itself.
- **Combo effects:** what a move does when the moves before it charge it. This is about the order, not just which moves they have.
- **Relics:** buffs to the player that last for the whole run.

Any of these can also apply **status effects** to enemies, such as burn or poison. A status can be a solve by itself (damage over time), or as part of a combination: burn an enemy, then detonate the burn for burst damage.

## Decided

- Enemies come first. The moves and their combo bonuses will be reworked to fit these designs, so these notes don't refer to the current ones.
- A solve can come from a move, a combo effect or a relic. It doesn't have to be a move.
- Relics only last for one run.
- The player can put status effects on enemies, and these count as solves.
- Ticks of damage over time don't count as hits. They only take away health, so they don't set off Thorns, stop Regenerator from healing, or change what Adapter resists.
- The player sees the next fight's enemies before they build their sequence. Setup shows the enemies themselves, not a name for the test.
- A fight without the right answer is much harder, but never impossible. Designing how to win it the hard way isn't a priority.
- Some enemies are hard counters: they resist or ignore a kind of move (see Hard counters).
- Resistant means less damage, not none.
- Flying enemies land now and then, so a player with no aerial moves can still fight them.

- The hero can't dodge. Every solve has to come from the sequence.
- Elites punish a wrong answer: it does much less damage and doesn't make them flinch, so they hit back through it.
- Elites test the whole kit. They mix the boss types below with traits from regular enemies, and gain or swap traits as their health drops.
- Act bosses are a much harder class of fight. They have attacks of their own that mark the ground first. They were designed for a player who dodges, so their solves need changing (see Open questions). The player should expect to lose the first few tries.

| Elite | Made from | Solve |
|---|---|---|
| Juggernaut | Rushdown + Armored | Heavy hits, which also stop its slam. Knocking it away and shields help |
| Mirror | Adapter + Thorns | A sequence that switches types |
| Hive | Swarm + Regenerator | Hitting several at once: each Swarm alive protects and heals it |
| Champion | Marathon + Armored, Thorns and Adapter in turn | An all-round kit |

| Act boss | Made from | Solve |
|---|---|---|
| Titan | Armored + Marathon | Dodging, heavy hits, saving damage for when it's stunned |
| Stormcaller | Shooter | Dodging, gap closers |
| Warlord | Bodyguard + Rushdown | Killing guards fast, burst damage while it's alone |

## Enemies

The Solve column says what the player needs to be able to do. A move, a combo effect or a relic can provide it, directly or through a status effect.

| Enemy type | Tier | Test | Solve |
|---|---|---|---|
| Pack | Regular | Can you fight enemies on every side? | Hitting all around the player |
| Swarm | Regular | Can you clear many weak enemies without running out of stamina? | Hitting several at once, cheap attacks |
| Blocker | Regular | Can you get through a guard? | Breaking poise, grabs |
| Armored | Regular | Can you hurt something that light hits don't make flinch? | Heavy hits, grabs, stagger, damage over time |
| Thorns | Regular | Can you win with few hits? Each one you land hurts you a little. | A few big hits instead of many small ones, damage over time |
| Flyer | Regular | Can you hit something in the air? It lands now and then. | Aerials, launchers |
| Shooter | Regular | Can you close the distance? It keeps away and fires. | Gap closers, projectiles |
| Bodyguard | Regular | Can you reach the weaker partner it protects, who heals or buffs? | Knocking the guard away, hitting past it |
| Bomber | Regular | Can you stop it before it reaches you and explodes? | Knockback, killing it fast |
| Interrupter | Regular | Can you keep attacking while quick, weak hits interrupt you? | Attacks that can't be interrupted, shields, stagger |
| Drainer | Regular | Can you fight on low stamina? Its hits take yours. | Cheap attacks, getting stamina back |
| Rushdown | Boss | Can you make space? It stays on top of you. | Knockback, zoning |
| Adapter | Boss | Can you mix your moves? It resists the last type that hit it. | A sequence that switches types often |
| Regenerator | Boss | Can you do a lot of damage at once? It heals when it isn't being hit. | Burst damage (such as burn + detonate), stagger |
| Marathon | Boss | Can your sequence last? It has a lot of health. | Lifesteal, getting stamina back, damage over time |

Pack, Blocker and Rushdown are the original three. The tiers are a first guess.

## Hard counters

A test asks for a certain answer. A hard counter takes one away, so the player has to change a build they rely on.

- **Resistant to projectiles:** they do less damage.
- **Can't be grabbed**
- **Can't be knocked into the air:** this also shuts down any move that only hits airborne enemies.

These are traits to add to an enemy in the table above, such as a Shooter that resists projectiles.

The player has to be able to see a counter on the enemy, since setup only shows the enemies.

## What the game is missing

- **Pack:** pressure. Enemies attack one at a time unless their type says otherwise (`max_attackers`). Only Swarm does, with three.
- **Blocker:** enemies who block, and poise. The old league game had a poise bar and a broken guard state, and that code is still there, but blocked hits don't drain poise any more.
- **Rushdown:** the Juggernaut and Berserker have a first version of it. The player also dashes to the nearest enemy when they attack, which works against keeping a boss away.

## Open questions

- What are the act bosses' solves, now that dodging isn't one? The ones in the table are from when the player could dodge.
- How much less damage does a resistance do?
- How many different answers should each test have?
- Which hard counters can a relic get around? Maybe some, but be careful: getting around a counter could break an enemy entirely. This goes for any counter, not just grabs, so check each relic against every enemy that has the counter it gets around.
- With 6 moves, how many tests can one fight combine?
- Which status effects are there, besides burn and poison?
- Does a detonate count as a hit? Probably yes, since the player sets it off with a move.
- Can enemies be immune or resistant to a status, as another hard counter?

## Ideas to consider

Suggestions, not decisions.

- Give each test at least two answers from different sources, such as a move and a relic, so it doesn't come down to owning one thing.
- Have relics help with a test rather than solve it alone. They're always on, so a full solve would switch that test off for good.
- Statuses that do more than damage could cover other tests: a slow for Rushdown and Bomber, a burn that spreads for Pack and Swarm, or one that weakens a guard for Blocker.
- Teach a test with a weak version early in a run, then bring it back harder or mixed with another.
- Offer an answer to a test, as a move or a relic, before the fight that needs it.

## Template for a new enemy

- **Enemy type:**
- **Tier:** regular or boss
- **Test:** what it asks of the player
- **Solve:** what the player needs to be able to do, and how a move, a combo effect, a relic or a status effect could provide it
- **Hard counters, if any:**
- **How the player can tell by looking at it:**
- **What needs building:**
