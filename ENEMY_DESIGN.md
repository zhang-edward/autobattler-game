# Enemy design notes

Notes for the roguelike in `ROGUELIKE.md`. Every fight is one on one. The regular enemies are Thorns, Shell, Regenerator, Interruptor, Decay and Exhaust Punisher. They have a first version, without art of their own: they're tinted for now. Three act bosses and four elites are built too, and `ROGUELIKE.md` lists them. Nothing else here is built yet.

## The idea

Each kind of enemy or fight is a test, and the player's build has to hold the answer. The fight asks a question ("can you win with few hits?"), and the player can answer it in three ways:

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
- The player sees the next fight's enemies before they build their chains. Setup shows the enemies themselves, not a name for the test.
- A fight without the right answer is much harder, but never impossible. Designing how to win it the hard way isn't a priority.
- Some enemies are hard counters: they resist or ignore a kind of move (see Hard counters).
- Resistant means less damage, not none.
- Flying enemies land now and then, so a player with no aerial moves can still fight them.

- The hero can't dodge. Every solve has to come from the chains.
- Every fight is one on one.
- The run starts with one basic enemy that has no rule, the Thug.
- The other regular enemies test the player with one rule each, not with their attacks. Rules aren't combined.
- The player's moves are all work in progress. Enemies are designed first, and the moves are made to fit them.
- An elite has one regular enemy's rule, with longer chains and a block. An act boss has two at once, and its attacks change as its health drops.
- Act bosses are a much harder class of fight. They have attacks of their own that mark the ground first. The player should expect to lose the first few tries.

| Elite | Rule | Solve |
|---|---|---|
| Juggernaut | Shell | Multi-hit moves |
| Marksman | Decay, from a distance | A lot of damage early |
| Mirror | Thorns | A few big hits |
| Champion | Exhaust Punisher, and it rushes | Keeping fatigue down |

| Act boss | Made from | Solve |
|---|---|---|
| Titan | Shell and Exhaust Punisher | Multi-hit moves, and keeping fatigue down |
| Stormcaller | Regenerator and Decay | Steady attacks, and a lot of damage fast |
| Warlord | Interruptor and Thorns | Short chains, and a few big hits |

## Enemies

The Solve column says what the player needs to be able to do. A move, a combo effect or a relic can provide it, directly or through a status effect.

| Enemy type | Tier | Test | Solve |
|---|---|---|---|
| Thorns | Regular | Can you win with few hits? Each one you land hurts you a little. | A few big hits instead of many small ones, damage over time |
| Shell | Regular | Can you hit many times? Its shell takes a number of hits to break, and then it's weaker. | Multi-hit moves |
| Regenerator | Regular | Can you keep attacking? It heals when it isn't being hit. | Good cooldown management |
| Interruptor | Regular | Can you do without long chains? It cuts them off. | Several short chains |
| Decay | Regular | Can you win fast? It weakens you over time. | A lot of damage early |
| Exhaust Punisher | Regular | Can you manage your fatigue? It does a huge combo if you get exhausted. | Keeping fatigue down |
| Flyer | Regular | Can you hit something in the air? It lands now and then. | Aerials, launchers |
| Shooter | Regular | Can you close the distance? It keeps away and fires. | Gap closers, projectiles |
| Bomber | Regular | Can you stop it before it reaches you and explodes? | Knockback, killing it fast |
| Drainer | Regular | Can you fight on low stamina? Its hits take yours. | Cheap attacks, getting stamina back |
| Rushdown | Boss | Can you make space? It stays on top of you. | Knockback, zoning |
| Adapter | Boss | Can you mix your moves? It resists the last type that hit it. | Chains that switch types often |
| Marathon | Boss | Can your chains last? It has a lot of health. | Lifesteal, damage over time |

Pack, Swarm and Bodyguard were cut because they need several enemies. The tiers are a first guess.

## Hard counters

A test asks for a certain answer. A hard counter takes one away, so the player has to change a build they rely on.

- **Resistant to projectiles:** they do less damage.
- **Can't be grabbed**
- **Can't be knocked into the air:** this also shuts down any move that only hits airborne enemies.

These are traits to add to an enemy in the table above, such as a Shooter that resists projectiles.

The player has to be able to see a counter on the enemy, since setup only shows the enemies.

## What the game is missing

- **Rushdown:** the Champion has a first version of it. The player also dashes to the enemy when they attack, which works against keeping one away.

## Open questions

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
- Statuses that do more than damage could cover other tests: a slow for Rushdown and Bomber, or one that weakens a shell.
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
