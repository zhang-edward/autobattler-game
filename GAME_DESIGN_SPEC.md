# Game Design Spec

Working title: **Superhero Battle League**.

This is the high-level guide for the game. It describes what the game should do, not how to code it. The mockups in `mockups/sports-sim/` show how each screen should look.

## Core fantasy

The player is a brilliant team manager. Through shrewd player development, draft picks and trades, they turn a bottom-feeding franchise into a championship organization.

An example run:

1. The player starts with a weak team of weak heroes. They get pummeled in the regular season.
2. They finish at the bottom of the rankings. It's not all bad: one hero developed a lot, despite mostly losing their fights.
3. They get the first pick in the draft. A very exciting prospect with a lot of hype is at the top of the board. They pick them.
4. They waive the dead weight and trim the roster down to the new prospect, the breakout hero, and maybe one or two other interesting heroes.
5. The next season goes better. The breakout hero becomes a solid contributor and wins half their fights. The prospect starts slowly, then hits their stride and starts dominating. The team still finishes in the bottom half.
6. They get the 5th pick in the draft. They draft a prospect they think is undervalued, and trim the roster again.
7. The next season is a breakout. The first pick has blossomed into a bona fide superstar. The breakout hero from the first season becomes a borderline star. The undervalued prospect isn't doing so well, but you can't win them all.
8. The team makes the post-season for the first time. They put up a good fight against the top-seeded eventual champions, but lose.
9. They get a lower draft pick. They bundle it with the borderline star and trade for a second superstar. The team is now a title contender.
10. The first superstar becomes an MVP-calibre hero, and the new superstar also tears up the box scores. The team finishes the season as the 2nd seed.
11. They demolish their first-round playoff matchup, and win the second round in an exciting series. That sets up a rematch with the top seed for the championship. After an exciting battle, they win their first ever championship.

## Gameplay loop

1. Start a new game in the Rookie League: name the team, pick its badge letters and colour, pick 2 heroes from one pool: four fresh, high-star prospects (each a different archetype) and four veterans with some mastery already. The first pick leads. They all start on the same contract: $20 a season for 3 seasons. The roster grows through the draft, and later trades and free agency (see Leagues).
2. Play through the regular season: one match per week, one against every other team.
   1. Before each match, the player sees a match preview and picks their lead hero and supports.
   2. After each match, the moves each hero used earn mastery and rank up.
3. If the team finishes high enough (top 4 or top 8, by league), it plays in the post-season.
4. At the end of the season, handle contracts and draft new heroes.
5. Repeat, building towards a championship. Winning it moves the team up to the next league.

## League structure

### Leagues

| League | Fights | Teams | Regular season | Post-season | Rank limit |
|---|---|---|---|---|---|
| Rookie League | 2v2 (lead + 1 support) | 8 | 7 matches | Top 4, 2 rounds | II |
| Intermediate League | 3v3 (lead + 2 supports) | 12 | 11 matches | Top 8, 3 rounds | III |
| Pro League | 4v4 (lead + 3 supports) | 16 | 15 matches | Top 8, 3 rounds | IV |

- The player starts in the Rookie League. Winning a league's title moves them up to the next one; there's no relegation.
- A promoted team keeps its heroes, contracts and money, and joins a newly made league with stronger teams and new free agents. The old league's news stays behind. It skips its old league's draft. Future picks it traded carry over: ones it gave away belong to one of the new teams, and ones it got become one of the new teams' picks. If it's short of the new fight size, new heroes join to fill out the team.
- Every league has its own teams: no AI team is in two of them. Each league counts its seasons from 1, so the player's first season in it is Season 1.
- AI champions stay in their league.
- Stronger leagues pay more per match, and their draft prospects and free agents come with more mastery.
- The draft and contract extensions are open from the start. Trading unlocks in the Intermediate League (AI teams don't trade before it either), and free agents in the Pro League. Until then their tabs aren't in the nav bar, and the news leaves out trade stock and free agents. The promotion that adds one shows a popup saying what it's for, with a button that opens it.

### Regular season

- The regular season is a single round robin: one match against every other team.
- Every team plays one match per week. The player's match is played out; the others are simulated from team stats.
- Standings rank teams by record (wins, losses, win %), then by round difference. Standings also show streak, last 5 results and games behind.

### Post-season

- The top teams by record make the post-season: 4 in the Rookie League, 8 in the others.
- There are no byes. With 8 seeds the first round is 1v8, 4v5, 2v7, 3v6, then semifinals and a final. With 4 seeds it starts at the semifinals: 1v4, 2v3.
- Each pairing is one best-of-5 match (first to 3 rounds).
- The winner of the final is the champion. If that's the player, they move up a league.
- During the post-season the Standings tab becomes the Bracket. A team that's out (or missed it) can sim straight to the final.

### End of season

- The end-of-season screen shows how the player's season ended (promoted, champions, eliminated, or missed the post-season), the season awards, the player's heroes, and the player's draft pick (or the league they're moving up to).
- A hero gets a Knockout for landing the hit that empties the other team's health (from the bench too), and a Flawless for leading a round their team wins with its health full. Both are counted per round. A round decided while both teams still have health left has no knockout. They're shown in the match results, the end-of-season screen and a hero's season stats.
- Season awards are league-wide: League MVP (most match MVPs), Most Improved (biggest rise in damage dealt plus healing per fight on the hero's previous season, at least 5 fights), Defender of the Year (least damage taken per fight as the lead, at least 5 fights led), Attacker of the Year (most damage), Assister of the Year (most assist utility), and Manager of the Year (best regular-season record).
- Assist utility measures how much a hero helped from the bench, in points of damage. It adds up the damage of their own assist and reaction hits, the extra damage their boost got out of the lead (half of it under Damage Boost, a third under Speed Boost), the damage the lead adds to a combo they set up, the damage they stopped with Invulnerability or a reaction, 20 for each combo a reaction ends (the lead had taken 2 or more hits), the health they healed, and 2 for each second of cooldown Refresh takes off. Damage to poise counts for a quarter, as poise refills by itself.
- The History tab keeps every finished season. My team shows the player's Pro League titles as banners, the Intermediate and Rookie League trophies, and everyone who has won MVP or an "of the Year" award. In the Pro League it also has a League page: past champions, the record book (most damage, knockouts, match MVPs, assist utility and flawless rounds in a season, least damage taken per fight, longest combo, best record, longest win streak, most titles in a row), and every team's titles, awards and record. Clicking a team opens its own history.
- The Pro League's history starts empty, with the player's first season there. Only Pro League teams and seasons count on the League page. Awards from the earlier leagues stay on the My team page, marked with their league.

## Matches

Matches use fighting game mechanics, and play out as an autobattler.

- A regular-season match is best of 3 rounds; a post-season match is best of 5.
- Each round is one fight: a lead and one to three supports per team, by league.
- Each team's lead fights the whole round. There is no tagging. The supports wait on the bench. Support 1 gives an assist and a reaction, the others only an assist (see Assists and Reactions).
- Each team shares one health bar, the sum of all its heroes' health. A team loses the round when its health bar is empty. Individual heroes can't be knocked out.
- Every hero on the field is outlined in their side's health bar color: orange for the player, blue for the opponent.
- Every move has its own cooldown (about 2 to 9 seconds), which starts when it's used. If a hero has to block in the middle of a move, that move is ready again right away.
- Each team builds a super meter during the fight.

### What the player controls

Fights play out on their own. The player has two controls:

- **Call an assist** by tapping a benched hero's tile at the bottom left, once it has recharged (see Assists).
- **Trigger a super move** when the team's super meter is full. It fires right away, whatever the hero on the field is doing: it cuts off their attack, or gets them out of a combo or a knockdown. The one exception: it can't be used while that hero is down on one knee from a broken guard. Once they're back up (slowed), it works again.

The opposing team uses assists (at a random time, 5–15 seconds after one is ready; a heal or a refresh also waits until it's needed) and supers on its own.

Everything that recharges is shown for both teams. The attacks of the hero on the field are under their team's bars. Each benched hero has a tile along the bottom (the player's on the left, the opponent's on the right) with a ring for the assist's cooldown, and Support 1's has a small ring for their reaction. A tile fades while a fighter is behind it. Any hero's info can be opened mid-fight, which pauses it: click a lead's portrait or an opponent's tile, or right-click one of the player's tiles (the ⓘ on them has a tooltip saying so). It shows their moves and their damage dealt, damage taken and poise breaks in the match so far, instead of their season stats and contract. The super button is at the bottom middle.

### Blocking

There are no dodges. Defense is blocking, plus Support 1's reaction.

- Heroes block every hit automatically, except supers, grabs and wall slams that roll a knockdown, and except while they're in the air, knocked down, mid-super or exhausted. A hero in hitstun still blocks, so ground combos only happen once poise breaks.
- Each hero has their own poise bar, in 3 segments. Its size comes from the hero's archetype (see Health and poise). A blocked hit does no health damage (Aerial moves still chip). Instead it drains the bar.
- A blocked hit on an empty bar exhausts the hero: knocked down for a moment (kneeling, grayed out), then slowed, and they can be hit freely until the bar has refilled completely. A hit while they kneel doesn't get them up. A cracked-shield icon over their head shows until the bar is full.
- The bar recovers a couple of seconds after the last blocked hit, but only to the top of its current segment (an empty bar recovers its first segment). A benched hero's bar keeps recovering.

### Assists

Each hero's assist is its own move, separate from their attacks. It's rolled at random when the hero is created (any archetype can have any assist), and never changes. The player calls it from the bench. An attack assist dashes in, does that one move, and dashes back out; they can't be hit while assisting. A boost assist works from the bench: the hero doesn't come onto the field. Each assist has its own cooldown, which starts when it's called.

Boost assists help the lead, straight from the bench. Different boosts stack; the same one again restarts its timer. The AI saves Heal until the team has lost at least as much health as it heals, and Refresh until at least 2 of the lead's moves are on cooldown.

| Assist | What it does | Cooldown |
|---|---|---|
| Heal | Heals 6% of the team's max health | 20s |
| Damage Boost | +100% damage (health and poise) for 6s | 12s |
| Speed Boost | +50% move speed, attack speed and dash distance for 6s | 9s |
| Invulnerability | Hits do nothing to the lead for 3s: no damage, poise damage or knockback, even from grabs and supers | 20s |
| Refresh | Takes all of the lead's moves off cooldown | 12s |

Attack assists are rarer: each is a third as likely as a boost, so about 1 hero in 5 has one. They're built to set up other archetypes' game plans. The hero dashes in within reach of the opponent, on the lead's side. Their hits can be blocked, and set off no reactions. They hit hard, so they recharge slower than the damage and speed boosts.

| Assist | What it does | Helps | Cooldown |
|---|---|---|---|
| Wall Toss | Grabs and throws toward the nearest wall | Wall Slammer | 16s |
| Launch Throw | Grabs and throws straight up | Aerialist | 18s |
| Web Pull | Projectile that drags the opponent toward the lead | Grappler, Rushdown | 12s |
| Pushback | Big shove away from the lead, even when blocked | Zoner | 14s |

### Reactions

Each hero has one reaction, rolled at random. It only works while the hero is Support 1, and fires on its own when something is done to the hero on the field: the benched hero dashes in, answers, and dashes back out. They can't be hit while reacting. The answer cancels the hit that set it off. Each reaction has a cooldown (5 seconds for testing).

| Reaction | Trigger | Answer |
|---|---|---|
| Anti-Air | Hit by an Aerial move | Uppercut: knocks the attacker up and away |
| Aerial Burst | Knocked into the air (not by a grab) | Burst: knocks the attacker away |
| Wall Return | Slammed into a wall (not cancelled) | Dash kick: sends the attacker into the far wall |
| Grab Break | Grabbed | The grab fails and the grabber is stunned |
| Reflect | A projectile reaches them, blocked or not | The projectile flies back at the thrower |
| Combo Breaker | Takes 5 hits in a combo | Burst: knocks the attacker away |

### Archetypes

Each hero has one archetype for life. Their attacks come from the archetype's moves plus the basic moves any hero can have; archetype moves are three times as likely as basic ones. Every hero starts with 2 attacks: an opener (never a projectile) and a combo move. Each time any of their moves ranks up, they learn a random attack they don't know, until they know as many as their stars allow. Known attacks are never replaced, and the player can't choose or swap them: to get a moveset that fits the team, draft, trade for or sign a hero who has it.

| Archetype | Moves |
|---|---|
| Basic (any hero) | Jab, Light Kick, Armored Jab, Dash Kick, Web Line |
| Aerialist | Uppercut, Rising Uppercut, Dive Kick, Air Jab, Air Punch, Air Finisher |
| Wall Slammer | Big Punch, Body Blow, Drop Kick, Side Kick, Grab |
| Grappler | Grab, Overhead Throw, Big Punch, Side Kick |
| Zoner | Energy Blast, Fireball, Hammer Throw, Lightning Strike, Repulse, Shield Toss, Triple Shot |
| Rushdown | Jab Kick, Rapid Jab |

The archetype is the hero's type in the UI (pills, "Lv 5 · Zoner").

### Hero moveset

Each hero has:

| Slot | What it is |
|---|---|
| Attacks | Always 4: at least one opener and one combo. Set for life. |
| Super | Set by the hero's hidden power type (see below). Uses the super meter. |
| Assist | One, called from the bench (see Assists). |
| Reaction | One, used from the bench (see Reactions). |

Movement (dashing) and blocking are built in for every hero, so they aren't moves.

- **Projectiles:** a hero can only have one projectile on screen, and a projectile's recovery can't be cancelled, so a missed projectile can be punished.
- **Knockdowns:** each move has its own chance to knock the opponent down (0 for most light hits, about 10% for a jab, up to 50% for Big Punch and uppercuts), rolled on every hit that isn't blocked. Supers always knock down. There are no status effects.
- **Juggles:** there's no juggle limit: a hero in the air can be hit any number of times.

### Super meter

- Each team has a super meter that fills from damage dealt and damage taken (so a team that's behind still gets its super), and a little from blocking. It goes by the share of the health or poise bar, so supers charge as fast at every level. A super's own hits (and reactions' hits) don't fill the meter of the side that dealt them, so a super can't pay for the next one; the side taking them still gains meter.
- When it's full, the player can trigger their hero's super, unless the hero is kneeling from a broken guard. The meter empties.
- The hero has super armor during a super: hits still deal damage but don't interrupt it.
- Supers can be blocked, but they're clearly announced (the screen darkens, the camera zooms in and the super's name appears), and a blocked super shows "BLOCKED!".

### Supers

Each hero has a random hidden power type that only picks their super. It isn't shown in the UI.


| Power type | Focus | Super |
|---|---|---|
| Elemental | Projectile-focused zoning | **Nova Beam:** a huge, fast energy beam that launches |
| Physical | Strike-focused | **Rush Combo:** a lunging rush that launches on contact |
| Psychic | Support-focused | **Mind Surge:** heals the team and blasts the opponent from anywhere |
| Transformation | Meter-focused | **Power Up:** for 8 seconds, Damage Boost and Speed Boost combined (+100% damage, +50% move speed, attack speed and dash distance), plus −30% damage taken and super armor (hits don't stagger) |

Power Up shows an icon over the hero with a ring that empties as the boost runs out.

### After a match

The results screen shows the winner, the round score, a box score for each hero (damage dealt and taken, healing, best combo) with the match MVP. Continue swaps the box score for the mastery each of the player's heroes' moves earned (rank, progress to the next rank, points gained), then for a match pay table: what the team earned, line by line, and the total. Leaving the mastery step shows a Rank Up pop-up for each hero whose moves ranked up, with each move's power and cooldown before and after, and any attack they learned.



## Team management

### Roster and money

- A roster holds up to 6 heroes.
- There's no salary cap. Every match pays a base rate, win or lose ($20 in the Rookie League), plus bonuses: $5 for winning the match, $3 per round won, $2 per knockout and $3 per flawless round. Each post-season win pays a bigger bonus (more in later rounds). Stronger leagues multiply all of it (1.5x, then 2x).
- Every hero's salary is paid at the end of the season (payday, before the offseason). If the team can't cover it, the player must waive heroes until the rest of the salaries fit. If they're already down to a full fight's worth of heroes, what's still missing becomes debt.
- AI teams don't track money.

### Contracts

- Each hero has a contract with a salary per season and a length in seasons.
- Drafted prospects sign rookie contracts.
- The player can extend a contract at a fixed price, or waive the hero. Waiving costs everything left on the contract, including this season and any extension, paid right away.
- Waiving is the only choice that can put the team in debt (money below zero), when the player can't afford the cost. At payday, waiving costs don't use up the money for salaries; they go on as debt instead. A team in debt can't extend contracts or sign free agents until it's earned its way out.

### Draft

- The draft is one round. Each team gets one pick. A team that was just promoted skips it.
- Teams that missed the post-season pick first, worst record first.
- Post-season teams pick next, in order of how far they went: teams knocked out in the first round up to the runner-up, then the champion.
- Every prospect has an archetype, stars and moves. Most come in fresh; some have a little mastery, more in stronger leagues. Every rookie deal pays the league minimum ($20), so the price gives nothing away.
- An unscouted prospect shows only their name and archetype: stars, attacks, super, assist and reaction are "?" until scouted. The prospects can be looked over and scouted all season, with the same 3 scout points as the draft.
- Generational prospects are rare (about one every few drafts): five stars. The news hypes them, and the board marks them once scouted.
- Some drafts (about 1 in 7) are generational classes: a few generational prospects and a deeper class overall. It's known 2 seasons ahead (the pick shows "Generational class"), and the news announces it when that season starts.

### Trades and free agency

- Signing a free agent costs a one-time fee, steep for many stars with ranks still to gain (about 4–5× their salary for a fresh 5-star; stars stop counting once their moves are maxed), plus their market salary each season; the player signs them on the Free Agents tab, from the Pro League on. AI teams fill open roster spots from the free agents first, and swap their weakest hero for a clearly better free agent before each season. In the Pro League they also sign free agents during the season, about one every three weeks across the league.
- Trades are open from the Intermediate League on, except during the post-season. They can include heroes and draft picks: the coming draft's picks until that draft starts, and picks for the next 2 drafts any time trades are open. Each hero and pick has a trade value in gems (0–5), judged against the rest of the league: the league's best hero is worth 5, the weakest hero or pick is worth ½, and stars are worth more than several lesser heroes together. A hero's value comes from their ranks, their stars and the ranks they still have to gain, their recent form (how they played in their last 5 fights), their contract, and any injury. A pick is worth the prospect expected at its slot, a little less for the risk; a future pick's slot is a guess that drifts toward the middle of the round, and it's worth a little less for every season away. Picks in a generational draft are worth more. The roster screen shows each hero's trade value, with an arrow when recent form is moving it. The other team accepts if the trade gains it value; otherwise it says whether the offer is close. Both teams must stay within the roster limits; salaries move with the heroes. A team's page has Propose trade, which opens the Trade tab with that team. AI teams also sometimes trade heroes and picks with each other, and now and then one offers the player a trade (one of their heroes for a hero and/or its draft pick); the player accepts or declines it.
- 
## Progression

Heroes grow through their moves' mastery ranks. There are no stats, levels or EXP.

### Stars

Every hero has a star rating from 1 to 5, set when they're created and fixed for life. Stars set how many attacks they can know, how fast their moves earn mastery, and only 5-star heroes' attacks can reach rank IV.

| Stars | Share of heroes | Attacks | Mastery rate |
|---|---|---|---|
| 1★ | 30% | 2 | 0.6x |
| 2★ | 35% | 3 | 0.8x |
| 3★ | 22% | 4 | 1.0x |
| 4★ | 11% | 5 | 1.25x |
| 5★ | 2% | 5 | 1.5x |

- A draft prospect's stars are hidden until they're scouted, and nothing else on the board or in the news gives them away. Generational prospects are 5-star.

### Mastery ranks

Every attack, assist, reaction and super has a mastery rank, from I to III (attacks can reach IV). Every move starts at rank I. Rank shows after the move's name from II, such as "Big Punch II".

| Rank | Damage | Cooldown |
|---|---|---|
| I | 1x | 1x |
| II | 1.25x | 0.85x |
| III | 1.5x | 0.7x |
| IV (attacks only) | 1.75x | 0.6x |

- Damage covers every hit the move deals, to health and poise.
- Boost assists grow instead: heals and durations go 6% → 8% → 10% and 6s → 8s → 10s, with 0.85x cooldown at III. Refresh's cooldown goes 12s → 10s → 8s.
- Supers keep their meter cost. Nova Beam and Rush Combo hit 1.25x / 1.5x; Mind Surge heals and hits 1.25x / 1.5x; Power Up lasts 1.25x / 1.5x as long.

Moves earn mastery points by being used, times the hero's mastery rate: 1 each time an attack lands (hit or blocked, once per use), 3 when the assist is called, 3 when the reaction fires and 5 when the super is used. Simulated matches earn them the same way. AI heroes left out of the lineup get 4 practice points per move (times their rate); the player's bench earns none. A rank-up from a promotion's higher cap teaches an attack too. Generated heroes learned theirs along the way: each rank-up from their starting mastery teaches one, with half the mastery of their other moves.

| Rank | Total points |
|---|---|
| II | 150 |
| III | 700 |
| IV | 1,800 |

- A lead's most-used attack earns about 30 points a match, an average attack about 18, and assists, reactions and supers about 20.
- Each league caps ranks: Rookie League II, Intermediate League III, Pro League IV. Points keep building past the cap, and the rank catches up on promotion.

### Ratings and salaries

A hero's rating is mostly their ranks: 5, plus 25 for each rank their kit averages above I, plus 2 per star above one. It sets their market salary ($20 for a fresh 1-star up to $180 for a seasoned 5-star in the Pro League), AI lineups and the simulated odds. Teams judge a hero's future by their rating plus their stars times the share of their kit still to rank up.

Generated heroes come with mastery points on each move as if they'd played a while, scaled by their stars: AI teams in the Rookie League about 20–160 per move, Intermediate 250–700, Pro 700–1,400.

### Health and poise

Every move has one attack type: Strike, Aerial, Wall Slam, Grab or Projectile. Wall impact damage always counts as Wall Slam. Supers have no type. Grabs can't be blocked and throw the target toward the nearest wall.

A hero's health (added to the team's bar) and their poise bar as the lead come from their archetype. Close-range archetypes walk into hits, so they get more of both.

| Archetype | Health | Poise |
|---|---|---|
| Grappler | 120 | 55 |
| Wall Slammer | 115 | 50 |
| Rushdown | 110 | 40 |
| Aerialist | 105 | 45 |
| Zoner | 100 | 35 |

- Moves do what they list, times their rank's damage. Every lead lunges into moves at the same speed.
- Injured heroes who have to play fight at 70% health and damage.
- Hitstun: each move's hit stuns for a fixed time set on the move, its recovery plus a small edge that shrinks as damage grows, so a hit leaves the attacker just ahead.
- A hit only makes a hero flinch once enough stagger builds up (from its damage, draining over time); a hero already in a combo always flinches, and a hit that rolls a knockdown always knocks down.

## Screens and navigation

### Season screens

Season screens share a nav bar: Next Match, Roster, Standings (Bracket in the post-season), News, Free Agents and Trade (once unlocked, see Leagues), Draft and History, plus a menu button. The menu has Save game and Settings (not built yet), How to play, and Quit to title. The nav bar also shows the team name and record, money and the salaries due at season's end, and roster count.

| Screen | Purpose |
|---|---|
| Next Match | Match preview: both teams; each lead's attacks with their ranks, and the super, assist and reaction the side brings (each support's assist and Support 1's reaction, marked "From" them); the bench; Play Match |
| Roster | Hero list with stars; the selected hero's attacks and their super, assist and reaction, each with its rank and progress; season stats; contract |
| Standings | League table, last week's results, league leaders |
| News | Feed by week: draft buzz (what scouts say about the coming draft's prospects, all season), trade stock (heroes whose recent form is moving their trade value), and free agents (who's signed, and who's available). Clicking an item opens the prospect or hero it's about |
| Free Agents | Sign unsigned heroes (Pro League) |
| Trade | Build and send trade offers (Intermediate League and up) |
| Draft | This season's draft prospects, to look over and scout before the draft |
| History | The team's titles, trophies and award winners; in the Pro League, past champions, records and every team's history |

### Event screens

Event screens have no nav bar: the match itself, post-match results, the draft, the post-season bracket, end of season, and new game.
