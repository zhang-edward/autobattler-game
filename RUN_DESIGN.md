# Run design notes

How a run is laid out: the map, and what the player finds on it. `ENEMY_DESIGN.md` covers the enemies. The map is built with regular fights only. `ROGUELIKE.md` has the rules in the game now.

## The idea

A run is a map with branching paths, like Slay the Spire. The player picks the next node to visit from the ones their current node connects to, and works their way to a boss. For now, the last encounter is a harder regular fight.

## Nodes

| Node | What happens | Built |
|---|---|---|
| Regular enemy | A fight against regular enemy types | Yes |
| Random event | Could give a relic, upgrade a move, remove a move, heal the player, or give a move | No |
| Campfire | Choose one: heal, or upgrade a move | No |
| Boss | A fight against a boss enemy type | No |

## Decided

- A run is 8 encounters.
- Health carries over between fights. At 0, the run is lost.
- After a fight, the player picks 1 of 3 moves for their library, which holds 20.
- The player sees the next fight's enemies and their moves before they build their sequence.
- Relics last for one run, so every run starts without any.

## Open questions

- How far ahead does the map show the enemies? It shows all of them for now, since they're the only thing that makes paths differ.
- What does removing a move do for the player? They already choose which moves go in their sequence, so an unwanted move can just be left out.
- What does upgrading a move change?
- What does the player get for beating a boss?
- Are random events the only way to get relics?
- Is there one boss or several?
- Should a run give more moves? With 6 to start and 7 rewards, the library ends at 13 at most, so the limit of 20 is never reached.

## Ideas to consider

Suggestions, not decisions.

- Show the enemies on the nodes the player can pick next, and only the node type further ahead.
- Removing a move could get rid of a junk move: one that hurts the player and has to be in the sequence.
- An upgrade could do more than add damage: cost less stamina, make its combo effect easier to charge, or add a status effect.
- Add a harder kind of regular fight that gives a relic, like Slay the Spire's elites. The player could then choose to risk health for one.
- Always put a campfire right before the boss.
- Make sure paths differ in what they test, so there's a real choice.
