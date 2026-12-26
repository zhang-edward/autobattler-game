# Project notes for Claude

## Current direction

The game is a roguelike auto-battler: the player builds chains of moves, and the hero fights by itself. Read `ROGUELIKE.md` before working on it. `GAME_DESIGN_SPEC.md` describes the old league game, whose code is gone.

## UI: keep it clean

- Don't add text, notes, hints or info panels that aren't needed. If the information is already conveyed elsewhere on the screen (or by a disabled button, a colour, a number), leave it out.
- Prefer simplicity and clean layouts over explaining things. When in doubt, cut it.
- Don't add explanatory sublines like "Salary is paid at the end of each season", or error lines that repeat what the UI already shows (e.g. a red "money after signing" already says you can't afford it).
