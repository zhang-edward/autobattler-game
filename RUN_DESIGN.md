# Run design notes

How a run is laid out: the map, and what the player finds on it. `ENEMY_DESIGN.md` covers the enemies. The map is built with regular, elite and boss fights, and a campfire. `ROGUELIKE.md` has the rules in the game now.

## The idea

A run is a map with branching paths, like Slay the Spire. The player picks the next node to visit from the ones their current node connects to, and works their way to a boss.

## Nodes

| Node | What happens | Built |
|---|---|---|
| Regular enemy | A fight against one regular enemy | Yes |
| Elite | A harder fight that gives a move and 40 health | Yes |
| Random event | Could give a relic, upgrade a move, remove a move, heal the player, or give a move | No |
| Campfire | Choose one: heal, or upgrade a move | Yes |
| Boss | A fight against a boss enemy type | Yes |

## Decided

- A run is one act of up to 8 fights, and the last is the act boss. There's always a campfire right before it, and 2 more on the way that the player can rest at instead of fighting.
- Every fight is one on one. The map shows which boss it is from the start.
- Elites are optional: there's always a path around one.
- Beating an elite gives a move and some health back. It could give a relic once there are relics.
- Health carries over between fights. At 0, the run is lost.
- After every fight, the player picks 1 of 3 moves. It goes to their inventory.
- The player starts with 1 chain, and gets another after winning 2 and 5 fights.
- The player sees the next fight's enemy and its chains before they build their chains.
- Every move has one set upgrade, for its damage, how long its state lasts, or its cooldown.
- The first 2 columns only have the basic enemy, without a rule.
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
