# Run design notes

How a run is laid out: the map, and what the player finds on it. `ENEMY_DESIGN.md` covers the enemies. The map is built with regular, elite and boss fights, random events, and a campfire. `ROGUELIKE.md` has the rules in the game now.

## The idea

A run is a map with branching paths, like Slay the Spire. The player picks the next node to visit from the ones their current node connects to, and works their way to a boss.

## Nodes

| Node | What happens | Built |
|---|---|---|
| Regular enemy | A fight against one regular enemy | Yes |
| Elite | A harder fight that gives another chain and a move, which can be rare | Yes |
| Random event | A choice between two options (see Random events). Could also give a relic, remove a move, or heal the player | Yes, with 4 events |
| Campfire | Choose one: heal, or upgrade a move | Yes |
| Boss | A fight against a boss enemy type | Yes |

## Random events

Each event is a choice between a big option with a cost or a risk, and a small, safe one. The numbers are first guesses.

| Event | Big option | Small option | What the choice depends on |
|---|---|---|---|
| Unstable Serum | Lose 60 health, and upgrade 2 moves the player chooses | Upgrade 1 random move | How much health they can spare, and whether a campfire is coming up |
| Cloning Lab | Lose 40 health, and copy a move the player chooses. The copy keeps its upgrade | Copy 1 random move | Whether they have a move worth having twice, such as Piledriver or Empower |
| Glowing Meteor | Every move they own turns into a random upgraded move | 1 move the player chooses turns into a random move | How attached they are to their chains |
| Combat Simulator | Lose 80 health, and get another chain | Upgrade 1 random move | Whether they have enough good moves to fill another chain |

- The map has 2, on columns 2 to 7, never two in a row. They take the place of a regular fight.
- The map only shows a question mark. The event is picked when the player gets there, and doesn't repeat in a run.
- An option that would take the player's last health can't be chosen.

## Decided

- A run is one act of up to 8 fights, and the last is the act boss. There's always a campfire right before it, and 2 more on the way that the player can rest at instead of fighting.
- Every fight is one on one. The map shows which boss it is from the start.
- Elites are optional: there's always a path around one.
- Beating an elite gives another chain and a pick of 1 of 3 moves, but no health. It could give a relic once there are relics.
- Health carries over between fights. At 0, the run is lost.
- After every fight, the player picks 1 of 3 moves. It goes to their inventory.
- Moves are common, uncommon or rare, and rarer ones are offered less often. Only elites offer rare ones. `ROGUELIKE.md` has the list and the odds.
- A run only starts with common moves.
- The player starts with 1 chain. The only ways to get more are beating elites and the Combat Simulator event.
- The player sees the next fight's enemy and its chains before they build their chains.
- Every move has one set upgrade, for its damage, how long its state lasts, or its cooldown.
- Enemies get stronger the deeper they are: health, damage and their rule. The first ones are weak, since the player can't choose their first moves.
- Relics last for one run, so every run starts without any.

## Open questions

- How far ahead does the map show the enemies? It shows all of them for now, since they're the only thing that makes paths differ.
- What does removing a move do for the player? They already choose which moves go in their chains, so an unwanted move can just be left out.
- Are random events the only way to get relics?
- Are there more acts after the first? If so, what does the player get for beating a boss?

## Ideas to consider

Suggestions, not decisions.

- Show the enemies on the nodes the player can pick next, and only the node type further ahead.
- Removing a move could get rid of a junk move: one that hurts the player and has to be in a chain.
- An upgrade could do more than add damage: make its combo effect easier to charge, or add a status effect.
- Make sure paths differ in what they test, so there's a real choice.
