# Run design notes

How a run is laid out: the map, and what the player finds on it. `ENEMY_DESIGN.md` covers the enemies. Nothing here is built yet.

## The idea

A run is a map with branching paths, like Slay the Spire. The player picks the next node to visit from the ones their current node connects to, and works their way up to a boss.

## Nodes

| Node | What happens |
|---|---|
| Regular enemy | A fight against a regular enemy type |
| Random event | Could give a relic, upgrade a move, remove a move, heal the player, or give a move |
| Campfire | Choose one: heal, or upgrade a move |
| Boss | A fight against a boss enemy type |

## Fits with what's decided

- The player sees the next fight's enemies before they build their sequence. If the map shows the enemies too, choosing a path also means choosing which test to take on.
- Relics last for one run, so every run starts without any.

## Open questions

- Does the map show which enemy is on a node, or only that it's a fight? If it shows them, for how many nodes ahead?
- What does removing a move do for the player? They already choose which moves go in their sequence, so an unwanted move can just be left out.
- What does upgrading a move change?
- What does the player get for winning a regular fight, and for beating a boss?
- Are random events the only way to get relics?
- How many nodes does a run have, and is there one boss or several?
- Does health carry over between fights? Healing at a campfire only matters if it does.

## Ideas to consider

Suggestions, not decisions.

- Show the enemies on the nodes the player can pick next, and only the node type further ahead.
- Removing a move could get rid of a junk move: one that hurts the player and has to be in the sequence.
- An upgrade could do more than add damage: cost less stamina, loosen the move's placement rule, make its combo effect easier to charge, or add a status effect.
- Add a harder kind of regular fight that gives a relic, like Slay the Spire's elites. The player could then choose to risk health for one.
- Always put a campfire right before the boss.
- Make sure paths differ in what they test, so there's a real choice.
