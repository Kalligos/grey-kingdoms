# Records of the Grey Kingdoms — Design Doc (v0.3)

## Pitch
A tactical column-battler, built on the "stack, match, charge" genre of puzzle combat, inside a big
adventure across a world map. You gather a roster of heroes, level them up, equip them with relics
and items, and send them on missions, some at the same time. Each hero changes the *rules* of the
board, not just the numbers. Roguelike dungeons are side content, not the main game.

## Pillars
1. **Readable tactics.** Each board state shows what will happen: power, timers, links, walls.
2. **Heroes bend the rules.** A hero should change how you play, not just add +10%.
3. **The barracks is the deck.** Choosing which troops and which hero go on each mission is the
   meta-game. Troops that fought need rest, so you rotate types and heroes.
4. **Short battles, long consequences.** Battles take 3–6 minutes. Wounds, tired troops, loot and
   time carry over.
5. **Phone first.** Portrait, one hand, touch only (no hover, no right-click), large tap targets.
   You can suspend at any moment and pick up where you left off. Desktop/landscape is a later port.
6. **Loved characters don't die outside story beats.** Losing costs time, troops and wounds, not
   heroes.
7. **Original and legal.** All content is original, public domain or CC0. Art and audio are made in code.

---

## 1. Battle (implemented in the prototype)
- 8 columns × 6 rows per side. Columns stack toward the front. The one exception: pieces the enemy
  breaks leave a gap, and the pieces behind only move up when your own turn starts.
- **Actions (3 per turn)**, shown as gold pips under End Turn:
  - *Move*: take the **back** unit of a column and drop it at the back of another column
    (tap it, then tap the column, or drag it).
  - *Dismiss*: drag any idle unit or wall onto the enemy's side (or select it and press Dismiss, until that
    button becomes the potions/powers tray). It goes back to the reserve. Units behind it slide
    forward, which can set off matches.
  - *Reinforce*: refill the board from the reserve. Placement avoids accidental matches.
  - *Ability*: free; needs a full meter (12).
- **Layout (portrait):** enemy panel, enemy board, a status strip, your board, your panel, then
  three thumb-sized buttons (Reinforce/Dismiss, Ability, End turn).
- **3 same colour vertically → formation.** Colour alone decides the match. The formation then fights
  as one troop type ("rule D", chosen after AI-vs-AI sims of four rules):
  - **3 of a type → empowered:** that type, +50% power. Gold-trimmed banner.
  - **2 of a type → standard:** the majority type. The odd member only fills the rank, so 2 Archers +
    1 Brute strike fast and light, like Archers.
  - **3 different → militia:** a neutral levy (ATK 3, charge 3, pitchfork banner).

  **A unit's ATK is its formation's power** and its charge is the timer, so the stats say exactly
  what the banner will show: Archers 2 (empowered 3), Spearmen 3 (5), Outriders 4 (6), Brutes 5 (8),
  before hero bonuses. The numbers start small on purpose, so troop upgrades can grow them later
  (see Troop progression). Small numbers round: +25% on a 3 is +1, so flat bonuses (+1) read best,
  but a flat bonus must grow with level, or it is huge early and nothing late (see Unit skills).
- **Charge times:** mostly 2 or 3 turns, a few 4. Archers strike after 1. Archer 1, Mystic 2,
  Spearman, Shieldbearer, Outrider and Militia 3, Brute and Man-at-arms 4.
- **Families** (first draft): Footmen (Spearman, Shieldbearer, Man-at-arms), Riders (Outrider, Archer) and Old
  Ways (Brute, Mystic). Each family has an elite and a champion.
- **Elites (1×2):** 2 rows tall, with gold studs in the corners. An idle elite charges when two
  units of its colour stand right behind it. They join it, and the charging elite stays 2 rows tall
  under a shorter, pointed banner with gold pole ends. Any two units work. Elites and champions are
  never empowered (the user, 2026-12-05; until then two of its own family did it, which an army of
  one family made almost certain). Elites move (to a column with 2 free
  rows), can be dismissed and link like any banner, but never become walls. Reinforce only places
  them where 2 rows are free and never completes one by accident.
  - **Charging grows:** elites and champions start charging at half their power and grow evenly to
    all of it by the time they strike, so hitting them early pays (the user's rule). Their power is
    their toughness while they charge, as for every banner, and damage they take is lost for good.
  - **Charge times** follow Clash of Heroes: elites mostly 4 (a few 2–3), champions 4–6.
  - **Warden** (Footmen): ATK 13, charge 4, toughness 4 while it waits. An armoured halberdier.
  - **Knight** (Riders): ATK 12, charge 3, toughness 3.
  - **Wodewose** (Old Ways): ATK 16, charge 4, toughness 3. The wild man of the woods, a stock
    figure of medieval woodcuts.
  - Each hero brings 2 of a signature elite (Ilsa Wardens, Vesk Wodewoses, Oro Knights); Leadership
    will set how many later. Campaign enemies field their own: none in early battles, 1 from the
    third layer, 2 in elite fights and 3 for the boss.
- **Champions (2×2):** 2 columns wide and 2 rows tall, with gold studs on the corners and edges. An
  idle champion charges when two units of its colour stand right behind each of its halves (4 in
  all). They join it, and it charges as one 2×2 gonfalon (three tails, an all-gold pole) down both
  its columns with one pool of power, meeting the nearest enemy piece in either column first. Any
  four units of its colour work (the sims showed that requiring 4 of its family is far too strict,
  see below); it is never empowered.
  - It stands at the same rows in both its columns: if one column is shorter, the row in front of it
    in that column stays empty.
  - Sorting is walls, then charging banners, then idle pieces, champions included (the user,
    2026-12-05). So walls sort in front of it, and charging banners in front of it while it is idle,
    when both its columns have room: it moves back to stand behind the column with more in front of
    it, and the other column keeps empty rows in front of it (3 for a charging banner). With no room,
    they stay behind it (and walls still merge there).
  - Drag it by either half: the half you hold lands on the column you drop it on. It needs 2 free
    rows in both columns. Reinforce puts it as far forward as it fits, so there is room behind it.
  - **Castellan** (Footmen): ATK 50, charge 5, toughness 12. Crowned great helm, tower shield, sword.
  - **Destrier** (Riders): ATK 45, charge 4, toughness 9. A barded warhorse and its lancer.
  - **Ettin** (Old Ways): ATK 60, charge 6, toughness 11. The two-headed giant of English folklore.
  - The elite and champion numbers are a draft (2026-12-04) scaled from Clash of Heroes at about 0.8x:
    an elite hits about 3x a core formation of the level it joins at, a champion about 9x (see Levels).
  - Each hero brings 1 (Ilsa a Castellan, Vesk an Ettin, Oro a Destrier). Campaign enemies field one
    in elite fights and for the boss.
  - **Meant to hit really hard** (the user, 2026-12-05). The long charge is the counterplay: walls in
    its path, elites or champions (later with defensive abilities) in front of it, and fast units
    sniping its power while it grows.
- **Linked charge:** formations of the same colour that strike on the same turn (same colour, same
  timer) are linked. A pair gains +25% power each, and every further banner adds a bit more
  (3 linked: +35%, 4: +45%). Linked banners show a gold chain instead of the hourglass, so you can
  plan links.
- **Fusion** (the user's rule, 2026-12-05: "it doesn't happen much, but it's really satisfying when it
  does"): a new banner that forms right behind a charging banner of its colour and size fuses into
  it. The front banner keeps its timer, troop and skill and **gains the new banner's power** but not
  its skill (the user, 2026-12-06, "for now"; doubling the front banner was the rule before). A gold
  band on the banner marks each fusion. The new banner's units join it and return to the reserve when
  it strikes; its rows free up, which can set off cascades. An elite fuses into an elite and a
  champion into a champion in the same two columns (the user, 2026-12-05); a growing one adds what the
  new one would grow to (a Warden growing 7 to 13 that takes in another Warden becomes 14 growing to
  26). A Brute banner (5) fused into Archers (2) strikes for 7 after one turn, which the user had
  feared was too strong; the sims keep "double" as a variant (FDBL).
- **Unit skills** (first draft, 2026-12-05; the user kept it "for now", 2026-12-06). Every troop has one; a banner fights with its troop's
  skill (militia has none). Tap any piece, yours or the enemy's, to read its skill in the status strip.
  "x2" means each point of power counts double against that piece. **Every skill must work at every
  level** (the user, 2026-12-05, after a flat +2 doubled a level-1 wall): a share or multiplier,
  something that grows with level, or a rule like flying over walls. No flat numbers.

  | Troop | Role | Skill |
  |---|---|---|
  | Archer | fast | **Volley:** flies over walls (skips them) |
  | Spearman | special | **Pikes:** x2 vs charging banners |
  | Shieldbearer | special | **Shield wall:** its walls +50% (rounded down) |
  | Mystic | special | **Lore:** fills an eighth of the hero meter when it strikes (half, then a quarter, before) |
  | Outrider | heavy | **Pursuit:** +50% to the damage that reaches the hero |
  | Brute | heavy | **Smash:** x2 vs walls |
  | Man-at-arms | heavy | **Poleaxe:** x2 vs elites and champions, idle or charging |
  | Warden (elite) | | **Brace:** takes half damage while charging |
  | Knight (elite) | | **Lance:** x2 vs the first piece it hits |
  | Wodewose (elite) | | **Regrowth:** heals 1/8 of its power a turn (of what it lost) while charging |
  | Castellan (champion) | | **Fortify:** every wall on its side +50% when it starts charging |
  | Destrier (champion) | | **Trample:** x2 vs walls and idle pieces |
  | Ettin (champion) | | **Two heads:** also strikes each neighbouring column for 1/4 of its power |

  **Roles** (the user, from Clash of Heroes): each army should have one fast unit, one hard-hitting
  unit and one special core unit (like CoH's Pixie or Spearman). Ilsa: Archer, Man-at-arms,
  Shieldbearer. Vesk: Archer, Brute, Spearman. Oro: Archer, Outrider, Mystic. The Man-at-arms (Footmen;
  ATK 5, charge 4, like the Brute) replaced Ilsa's Spearmen on 2026-12-05 (the user agreed); the user
  thinks the Brute may still be too strong.

  **Core slots** (the user, 2026-12-05): an army has 3 core slots, each one troop type, and every slot
  gives the same number of units (7 in the quick fight, `GameData.SLOT_SIZE`; the old armies were 6, 9
  and 6). A troop may fill 2 or 3 slots, but 3 alike then come together far more often, so its
  empowered bonus shrinks: half (+25%) in 2 slots, none in all 3 (`GameData.EMPOWERED_BY_SLOTS`; "half"
  is a first guess). Enemies field equal slots too (the Grey Emperor has 4). In the quick fight, troops
  join as a Muster (+1 in every slot after a victory, +2 at a Recruiting Post) or by retraining one slot
  as an offered troop (the user: keep this for now, 2026-12-05).
- **3+ same colour horizontally → walls.** Each unit becomes a wall. Wall strength grows with the
  hero's level: 2 at level 1, 7 at level 10 (the user's numbers; Clash of Heroes walls end at 6–7),
  plus hero bonuses, then +50% for Shieldbearers. Walls can be dismissed like units (the soldier goes
  back to the reserve).
- **A column and a row at once** (the user, 2026-12-09): a unit that completes both a banner and a row
  goes into the banner and also leaves a wall in its column, in front of the banner. That wall holds no
  soldier, so the troop count stays the same (dismissing it brings no one back); it needs a free cell.
  Before, the banner took the unit and the row was one short, so only the banner formed.
- **Walls merge:** a wall right behind another wall merges into it, up to double a single wall's
  strength (iron-strapped look). The stones join the front wall and the soldier returns to the
  reserve, so merging frees a cell and a unit. A damaged double wall tops up the same way.
- **Sorting:** walls, then charging banners, then idle pieces, front to back. A champion moves back
  for them only when both its columns have room (see Champions).
- **Bonus actions:**
  - *Combo:* every match beyond the first from one move is +1 action.
  - *Cascade:* every match set off by a gap or a slide is +1 action. That covers matches after a
    dismiss, after pieces slide behind a new formation, on your side after your own formation
    charges away, and at the start of your turn, when the gaps the enemy's strikes left close. So a
    side that was hit hard can start its turn with extra actions.
- **Strike:** when the timer hits 0, the formation charges down its column. Each enemy piece absorbs
  power equal to its toughness (HP, or the remaining power of an enemy formation). Leftover power
  hits the hero (a champion strikes both its columns). An idle piece that is hit always falls,
  whatever its toughness (user, 2026-12-05): its toughness only takes that much power from the
  charge, so Archers (2) fell an idle Castellan (12) and their charge stops there. A wall or a
  charging banner that is stronger than what is left only loses that much. Skills change what a
  piece costs (see Unit skills): x2 against a piece of toughness 5 costs 3 power. Units always return to the reserve, so armies
  grind down but don't vanish. The pieces it breaks leave a gap that stays open until the struck
  side's turn (see Cascade).
- **Meter:** the damage dealt, plus unit and relic bonuses.
- **Look:** woodcut pixel art (ink lines over colour washes, hatching, paper boards) on a 180x320
  art-pixel grid drawn at 4x: 17 px troops on 20 px cells, elites 17x37, champions 37x37, walls and
  banners to match (density "B", the user, 2026-12-05; it was 13 px figures at 5x). The quick
  fight's map uses the same grid: a woodcut medallion for each kind of place (no labels: the user,
  2026-12-06; they hid the roads going straight up), dotted ink roads (the next ones in red), trees and hills, the hero panel and a row of troop portraits.
- **Sound:** quiet placeholder music and effects, synthesized in code (`scripts/audio/`).

- **Scale:** small numbers that upgrades will grow (2026-12-04). In the quick fight heroes have 28–32 HP
  (doubled when elites and champions got their Clash of Heroes numbers; campaign enemies 10+, elite
  fights 18+, the boss 36). Before that: heroes 14–16 HP (campaign
  enemies 5+, elite fights 9+, the boss 18). Battles take about 12 rounds between two AIs that plan
  ahead (with skills, 2026-12-05; 14 before the skills), close to the
  10–12 rounds before rule D.

### What the sims say (tests/sim/run_sims.gd, 180 AI-vs-AI battles per option)
- **Damage scale:** cutting power alone made battles 40–50% longer (14–15 rounds); HP has to shrink
  with it. Halving every number made battles 15% longer (13 rounds), because toughness and walls
  can't halve cleanly (an Archer can't have 0.5 HP, a wall went from 3 to 2), so defence got
  relatively stronger. Hero HP 13 instead of 15 brings it back to 11.3 rounds.
- **Links** happen on about 1 strike in 5 when the AI aims for them. The bonus shortens battles by
  about 8%.
- **Fusion** comes up about once in 5 battles between AIs (0.6% of formations; the AI takes one when
  it sees it but doesn't set them up). That is too rare to move the win rates or battle length, so
  "double the front banner" and "add the new banner's power" can't be told apart in the sims (270
  battles each, 2026-12-05). The choice is about feel and the case the user worried about: Archers
  (2) fused with Brutes strike after one turn for 4 if doubled, 7 if added. An earlier sim found the
  same rarity (1–2% of formations, almost never the same troop) and judged it not worth a rule; the
  user added it anyway because it is satisfying when it happens.
- **Unit skills** (first draft, 270 battles each, 2026-12-05) make battles about 13% shorter (12.4
  rounds instead of 14.2) and raise hero damage per side-turn from 1.9 to 2.1. Champions deal more per
  strike (30 instead of 27: Trample, Two heads), and fewer elites are broken before they strike (10%
  instead of 12%: Brace, Regrowth). The player-hero side wins as often (66%). Per hero: Ilsa 53%,
  Vesk 70%, Oro 76% (without skills 56%, 68%, 76%; each about ±5 points). Ilsa, the army without a
  heavy hitter, is the weakest with or without skills. With skills, the AI that plans ahead beats the
  greedy AI in 71% of battles, over both seatings (75% before the skills, from 180 battles).
- **Scaling skills and Ilsa's Man-at-arms** (360 battles each, 2026-12-05): battles stay at 12.6
  rounds. Per hero: Ilsa 50%, Vesk 70%, Oro 79% (each about ±5 points). The Man-at-arms didn't lift
  Ilsa (53% with Spearmen, though her Shield walls also went from 5 to 4 at level 1), and with ATK 4 she
  did no worse (61%, within the noise), so its ATK isn't what holds her back; her hero kit (passive,
  Rally) is the likelier cause, for M3. A Brute with ATK 4 changed nothing for Vesk (69%): his edge
  comes from his +25% passive more than from Brutes, which are only 6% of the AI's formations. The
  sims can't judge how strong a troop feels in a player's hands.
- **Ilsa's passive** (270 of her battles per variant, 2026-12-05; level 10 at 48 HP). Level 1: now
  (walls +1) 53%, no passive 52%, walls +100% 59%, walls +50% that merge up to triple 56%, and Vesk's
  +25% power instead 76%. Level 10: now 64%, none 60%, walls +50% 68%, +100% 69%, +50% and triple 66%.
  Walls are a weak lever: the best wall passive is worth about 6 points and makes her battles longer
  (16-17 rounds, against 12.6 for all heroes), while +25% power is worth 23 points and shortens them.
  So Vesk's passive is what makes him strong, and Ilsa's walls-only kit is what holds her back.
- **Idle pieces always fall; walls that hit back; Vesk at +15%** (2026-12-05; 270 battles per
  variant for one hero, about ±5 points; 351 for all three heroes).
  - With the idle rule, battles take about 13.4 rounds (12.5–14.3 between seed sets; 12.6 before)
    and the player-hero side wins 69%. Per hero: Ilsa 59% (level 10: 61%), Vesk 69%, Oro about 80%.
  - Walls that hit the striking hero back for a share of the damage they soak (`wall_thorns`, now
    Ilsa's passive at 50%): 50% lifts Ilsa to 68% (level 10: 75%), 100% to 75% (83%).
    Walls +50% on top of 50% thorns adds nothing (68%). Thorns also shorten her long battles: 18.3
    rounds become 16.0 at 50% and 14.0 at 100% (level 10: 23.6 become 16.5 and 13.1). So 50% thorns
    puts her level with Vesk.
  - Vesk at +15% power instead of +25%: 53% instead of 69%, so 10% power is worth about 16 points.
    About +20% would bring him to Ilsa's 60%.
  - The user chose walls that hit back for 50% for Ilsa and +20% for Vesk. In these runs a striker
    felled by walls hitting back played on (fixed since), so the thorns numbers are a little low.
- **The new passives, and Oro's kit** (2026-12-05, 360 battles each, about ±5 points; the old 6/9/6
  armies). Ilsa (walls hit back 50%) 69%, 15.9 rounds; Vesk (+20%) 61%, 14.0 rounds; Oro 79%, 11.1
  rounds. Oro's edge is the free reinforce: without his passive he wins 58%, with only +1 meter per
  strike 57%, with only the free reinforce 79%. Turning Tide isn't it (Rally instead: 84%), nor his 9
  Archers (6 Archers and 9 Mystics: 76%). A free reinforce is about one extra action every turn.
- **Core slots of 7** (2026-12-05, 360 battles each; enemies in equal slots too). The heroes draw
  closer: Ilsa 63% (16.5 rounds), Vesk 67% (14.0), Oro 71% (11.2). Oro without the free reinforce
  48%; free once every 2 turns 66%, every 3 turns 63%. Doubling a troop still pays despite the smaller
  empowered bonus: Oro with Archers in 2 slots (and Mystics) 82%, in all 3 slots 84%. With fewer types,
  fewer banners are militia (17% of all banners down to 8%), Archers strike every turn, and with every
  unit a Rider the family bonus makes his Knights and Destrier empowered far more often (champions 83%
  of the time instead of 19%). The user took "free once every 2 turns" for Oro for now (2026-12-05);
  more balance after the hero update (M3).- **Tiredness inside a battle** (troops that struck sit out 2 turns) doesn't add variety: the AI
  already repeats the same troop type only about 20% of the time. It only starves the board: empty
  turns go from about 15% to 28%. So tiredness lives between missions (see 3. Campaign).
- **Walls that kept every merged unit** were sinks: whole armies ended up inside walls and 2 battles
  in 180 stalled. Returning the merged-in soldier to the reserve fixed it.
- **Gaps that wait for their turn:** closing them at turn start sets off a match only about once in
  1,000 turns. AI boards are sparse (walls in front, banners behind, few loose units), so a column
  moving up rarely lines up three loose units. The rule mostly keeps the struck board still and
  readable during the enemy's turn.
- **Elites** (2 per side) hit hard: they are about 20% of all charges, and 44% of those are
  empowered. At the same HP they cut battles from 11.3 to 8.6 rounds; 4 per side changes little more
  (8.8). Toning them down by 1 ATK would have made a Warden weaker than a standard Brute banner, so
  hero HP went from 13 to 16 instead (10.3 rounds).
- **Champions** (1 per side): "any 4 of its colour" against "only 4 of its family".
  - Any 4 of its colour: about 0.9 champion charges per battle (both sides together). A champion
    waits about 24 of its side's turns per charge; 13% of charges are empowered.
  - Only 4 of its family: 0.2 charges per battle and about 113 turns of waiting per charge, so 4
    times rarer, and most champions never charge. Too strict, as expected.
  - Where a champion enters matters. Placed at the back, champions charged only 0.4 times a battle,
    waited about 59 turns, and jammed boards (1–3 stalled battles in 180). Placing them as far
    forward as they fit, with an AI that keeps the rows behind them for their colour, fixed both.
  - An idle champion takes 4 cells and holds two columns, so battles got longer: 10.3 to 13.8 rounds
    with one per side (1.24 formations per side-turn instead of 1.35; 31% of strikes reach the hero
    instead of 39%). Lower toughness barely helps: at toughness 2, battles take 13.0 rounds, and
    champions are broken before they fill (0.63 charges per battle). Hero HP 13 brings battles back
    to 11.5 rounds (superseded by the Clash of Heroes numbers below).
- **Rules before the Clash of Heroes numbers** (16 HP per side, 2 elites and 1 champion each): 1.24
  formations per side-turn, 18% of turns with none, about 0.30 bonus actions per turn, battles of 13.8
  rounds. The player heroes' side wins 69% (faster Archers favour Ilsa and Oro).
- **Clash of Heroes numbers** (2026-12-04; elites about 3x a core formation, champions about 9x,
  charges like CoH, a half-power start): the quick fight (everything level 1) needs about 30 HP per
  side for 10.5 rounds (28 HP: 9.8 rounds; 16 HP: 7.1 rounds with 1.3 strikes a battle taking half a
  hero). The player heroes' side wins 60–66%.
- **The AI that plans two actions ahead** (2026-12-05) against the old greedy one, 90 battles in each
  seating: it wins about 75% of its battles (the player heroes' side wins 67% with equal AIs). It
  defends, so battles between two of them run longer: 14.1 rounds at 30 HP instead of 10.1 (26 HP:
  12.3; 24 HP: 11.8). Elite strikes take 5.4 HP from a hero instead of 8.6 and champion strikes 27.6
  instead of 38; 12% of elites and 7% of champions are broken before they strike (6% and 0% before).
  Hero HP for the quick fight is up to the balance pass: a human may defend less than the AI.

### Levels (draft, 2026-12-04)
Reference: Clash of Heroes (`COH Faq.txt`, the user's copy of a DS walkthrough, for level-1 stats;
level-5 stats from a fan site). There, a unit's listed attack is the damage its formation does.
Elites hit about 3x a core formation all game and champions 9–12x; elites unlock when cores are about
level 2–3 and champions at 3–4; hero levels go to 10 and troops to 5; toughness grows much more slowly
than attack. Our numbers sit at about 0.8x theirs. **Decided (the user, 2026-12-05): keep these
ratios**, and let hero HP jump when elites join. Hero level cap 10; the final campaign may go to 15+.

The user's screenshots of hero screens in CoH (2026-12-05):

| Hero level | HP | Wall strength | Army size |
|---|---|---|---|
| 4 | 28 | 4 | 25 |
| 6 | 45 | 4 | 32 |
| 9 | 82 | 6 | 32 |
| 10 | 100 | 5–7 (by faction) | 32 |

- HP grows about x1.22 a level, which puts level 1 at about 15. At our 0.8x that would be about 12 at
  level 1, 22 at level 4, 36 at level 6 and 80 at level 10. From the sims below, battles would then run
  about 6 rounds at hero level 3, 9 at level 5 and 15 at level 10: short when elites arrive, long late
  (where CoH's strong hero spells add damage).
- Our walls (2, 2, 3, 3, 4, 4, 5, 5, 6, 7 by level) match theirs closely (4 at level 4 there, 3 here).
- Army size reaches its cap of 32 by level 6. CoH uses the same 8x6 board; our heroes bring 24 pieces
  (21 cores, 2 elites, 1 champion).
- A level-5 core there (Gremlin): ATK 14, charge 2, toughness 3.
- **Hero spells are really powerful there**, for example: 5 random lightning strikes on the enemy
  board; every wall launched as an attack; a shield of 50% of max HP for a turn that sends any
  leftover power back doubled; every idle unit gathered into one huge attack. Each faction also has a
  wall trait (extra strength per wall formed, regrowing 2 HP a turn, burning attackers that cross).
  Our abilities (Rally, Firebrand, Turning Tide, Bulwark) are far weaker; M3 should make ours big,
  with our own designs.

- **Hero levels 1–10:** wall strength 2 → 7 (`GameData.wall_hp`, the user's numbers); hero HP from the
  table below (open).
- **Troop levels 1–5 (whole troop types, no per-unit levels):** flat steps per level
  (`GameData.GROWTH`): cores +1 ATK (+1 toughness by level 5), elites +2 ATK (+0.5 toughness),
  champions +7 ATK (+2 toughness).
- **Sims at four checkpoints** (90 battles each): the hero HP for battles of about 10.5 rounds.

  | Checkpoint | Draft elites (3x a core) | Elites at 2/3 (2x a core) |
  |---|---|---|
  | Hero level 1: cores 1, no elites or champions | 12 | 12 |
  | Hero level 3: cores 2, elites 1 (elites just joined) | about 40 | about 26 |
  | Hero level 5: cores 3, elites 2, champions 1 | about 38 | about 26 |
  | Hero level 10: cores 5, elites 5, champions 4 | about 48 | about 38 |

  - Elites make the big step: with the draft numbers an elite strike takes 11 HP from the hero at
    level 3 (5.5 at 2/3 ATK).
  - Champions hit hard everywhere: 32–40 hero damage per strike, so about 85% of a hero at the HP
    above (with the draft elites; at 2/3 elites the HP is lower and a champion would kill a full
    hero, so champions would need trimming too).
  - Bonking early happens rarely for the AI: 5–11% of elites and 3–7% of champions are broken before
    they strike. The greedy AI only aims for it when a new banner happens to line up; walls sort in
    front of charging banners and protect them. A player who plans for it will do better. (These
    checkpoint sims used the greedy AI; the AI that plans ahead breaks about twice as many.)

### Next battle features (in rough priority order)
- **Unit families:** more types per family as units are added (keep them well spread but not too
  spread); elites to recruit; Leadership.
- **Special abilities per unit type:** a first draft is in (see Unit skills). No rock-paper-scissors
  between types, because the game will have many of them. More ideas for later units: splash (hits
  neighbouring columns), ranged (strikes the back row first), shields that counter, elites that guard
  what stands behind them, spiked walls.
- **Better AI:** the AI now plans two actions ahead and forecasts the coming strikes (see What the sims
  say). Still to do: abilities timed with the forecast, and plans that look at what the enemy can build
  on its next turn. Against a charging champion it should build walls in its path, put elites or
  champions in front of it, and snipe its power with fast units; it does some of this now.
- **Difficulty:** the old greedy AI could be "easy", and planning from 8 first actions instead of 4
  "hard" (about 3 points stronger, 30% slower).
- **Spiked walls** that damage attackers.

## 2. Heroes
- **Roster:** hand-made heroes with personalities. They join through the main story, side quests and
  "secret" events. About 6–8 for the first release; the current three are the first.
- **One hero commands each battle** (the hero is the HP pool behind the board, as now).
- **Levels:** XP from battles. Each level gives small stat gains (HP, Leadership) and a pick of 1 of 2
  talents from that hero's own tree. Level cap: 10, as in Clash of Heroes (the user, 2026-12-05); the
  final campaign may raise it to 15+. Talents can change rules (doctrines). Levels also raise wall
  strength and HP (see 1. Battle, Levels).
- **Abilities** should be really powerful, as hero spells are in Clash of Heroes (see 1. Battle,
  Levels).
- **Leadership** sets the army size a hero can take and how many elites.
- **Affinities:** each hero leads some troop types better (e.g. Ilsa with Shieldbearers), and may get
  more out of some relics.
- **Equipment** (first draft, 2026-12-10; `Equipment`, `GameData.RELIC_DATA`, `GEAR_DATA`, `POTION_DATA`):
  - **Campaign first** (the user, 2026-12-10: "I really want the main thing to be the campaigns, with
    rogue mode only as an endgame extension"). Every hero carries an `Equipment`: the relics and gear
    they wear and a belt of 3 potions. Unworn items wait in a stash the heroes share. The campaign's
    loot is hand-made and comes from battles, bosses, quests and town shops; the quick fight uses the
    same model with its own hand-outs (below).
  - **Slots and affinity points** (the user: both). Slots open with the level: 1 relic and 1 gear at
    level 1, then a slot for either kind at 3, 5 and 8. Each worn item takes 1-3 affinity points out of
    the hero's (level + 2), so a strong item crowds out others and is balanced by its cost. Potions take
    none.
  - **Relics** last. Seven give numbers or rules. Five have a power, used once a battle:
    - War Bell: a charging banner strikes now.
    - Lodestone: move any unit to the back of another column.
    - Mason's Hammer: a wall rises at the front of a column.
    - Horn of Recall: the idle units go back to the reserve and fresh ones come, free.
    - Hourglass: take back the last move, dismiss or reinforce.
  - **Gear** wears out: it loses 1 durability per battle fought and breaks after 3. It is stronger than
    a relic of its kind. The user will judge them in play:
    - Tempered Blades: formations +25%.
    - Spiked Pavises: walls hit back for a quarter of what they take.
    - Fresh Horses: heavy troops charge a turn faster.
    - Fletcher's Sheaf: fast troops +25%.
    - Barding: elites and champions start charging at three quarters of their power.
    - Signal Flags: +1 action on the first turn.
  - **Potions** (the user: all six, to see how they go):
    - Healing Draught: heals a quarter of the HP.
    - Firepot (**possibly problematic**, the user): an aimed bolt on an enemy column with pieces, a
      quarter of the level's hero HP to its first piece.
    - Draught of Haste: +2 actions.
    - Smoke Pot (**possibly problematic**, the user): the enemy's charging banners wait a turn longer.
    - Mason's Lime: walls half as strong again, never past what two walls merge to
      (`BattleSide.wall_cap`). The other way, kept to try: past the cap, but by less.
    - Spirit Tonic: a third of the meter.
  - **On the battle screen:** a fourth button, SATCHEL, opens a tray of the potions and relic powers.
    Using one costs no action; one with a target lights up what can be tapped. Dismissing stays a drag.
  - **The quick fight:**
    - Every run starts with a Healing Draught.
    - An ordinary battle's spoils offer a potion beside Muster and Bind wounds, and the campfire brews one.
    - A new place, the Armourer, offers 1 of 3 gear.
    - Relics come from shrines and elites as before.

    What doesn't fit goes in the pack. "Your hero", then Equipment, wears and takes off items (out of
    battle only).
  - The AI never uses items and enemies carry none yet, so the sims don't price them.
- **Loot:** hand-made named items in a few rarities, from battles, bosses and quests. Random stats
  only in dungeons.

| Hero | Army | Passive | Ability | Doctrine idea |
|---|---|---|---|---|
| Marshal Ilsa | Man-at-arms/Shield/Archer | Walls hit back for 50% of what they take (walls +1 HP until 2026-12-05) | Shield Bash (for now): each wall strikes the first enemy piece in its column for its strength, and stands (Rally until 2026-12-07) | Walls that hit back harder |
| Vesk the Burned | Brute/Spear/Archer | +20% power (+25% until 2026-12-05) | Firestorm: 5 bolts on random enemy columns that hold pieces, a quarter of the level's hero HP each (Firebrand until 2026-12-07) | Dismissed units explode for 1 dmg |
| Oro Stillwater | Archer/Mystic/Rider | Free reinforce (every other turn 2026-12-05 to 12-07), a twentieth of the meter per strike (a tenth until the meters doubled, 2026-12-09) | Turning Tide: charging banners advance 2 turns (1 until 2026-12-07); costs 0.35 of the hero HP, the cheapest of the three | Can move *any* unit, not just the back one |

**Abilities (the user, 2026-12-07):** really powerful, but each goes off according to its power: the
meter fills with damage dealt, and an ability needs its cost (a share of its level's hero HP) to go off,
so stronger ones wait longer and every one comes round about as often at every level. None may leave you
defenceless or be purely defensive. Costs (share of the level's hero HP): Shield Bash 0.45, Firestorm 0.5,
Turning Tide 0.35; the enemies' Rally 0.25, Bulwark 0.3, Firebrand 0.35. Every meter is twice that
(`METER_SCALE`, the user, 2026-12-09: "slower to charge all around"), and Lore, Oro's passive, the Runed
Stone and the meter talents fill half the share they did. Abilities then came about a third less
often (level 5: Ilsa 3.5 a battle to 2.3, Vesk 4.4 to 2.5, Oro 7 to 4.5), battles ran about a tenth
longer, and whole runs gave Ilsa 75%, Vesk 60%, Oro 60% (before: 75%, 45%, 70%). With the bigger meters
Kindling and Scars add about 8 each, Drilled Shields 4, Stonemason's Pay 1, and Oro's four meter talents
still nothing (-4 to +1): he still has the Tide 4-5 times a battle. In the sims (every player hero
given one ability, against none) each wins about 10-25 points more, Bulwark nothing. Firestorm's bolts
first burned the hero on empty columns: about 90% won at any cost or size, so they fall only on pieces. Ideas kept for later heroes: **Advance** (every wall charges down
its column for twice its strength and is spent). Turned down: **Ramparts** (a wall rises in every
column), purely defensive.

**Talents (first draft, 2026-12-08):** each level a hero gains offers 2 talents at random from that hero's
own pool of 8, none taken twice (two levels at once: pick one, then one more). The quick fight keeps the
random offers; the campaign will be less random (the user, 2026-12-08). Like every power they are shares
or rules, so they work at every level (`GameData.TALENT_DATA`, `TalentDef`, `RunState.talents`). Some
change numbers, some rules. Each hero's pool leans on that hero's kit:
- **Ilsa (walls):** Masonry (walls +25%), Mending Crews (walls mended to full at the turn's start),
  Iron Thorns (walls hit back for 75%, not half), Drilled Shields (Shield Bash a third cheaper),
  Battering Line (Shield Bash +50%), Poleaxe Drill (heavy troops +20%), Warden's Oath (elites charge a
  turn faster), Stonemason's Pay (each wall raised fills a twentieth of the meter; the meter talents
  were halved with the meters, 2026-12-09).
- **Vesk (power and fire):** Bloodlust (formations +10%), Wildfire (6 bolts), Kindling (Firestorm a
  third cheaper), Brute Strength (heavy troops +20%), Pack Howl (linked banners +10% more), Burning Ranks
  (a dismissed unit burns the first enemy piece in its column for 10% of Vesk's full HP), Berserker (below
  half HP, new formations +25%), Scars (damage taken fills the meter as damage dealt does).
- **Oro (tempo):** Undertow (Turning Tide advances 3 turns), Ebb Tide (the Tide also holds the enemy's
  charging banners back a turn), Slack Water (the Tide gives one more action), Breakwater (the Tide also
  makes each wall a quarter stronger), Swift Arrows (fast troops +25%), Knight's Vow (elites a turn
  faster), Quick Rein (heavy troops, his Outriders, charge a turn faster), Riptide (banners the Tide sends
  in at once +20%). Ebb Tide, Slack Water, Breakwater and Quick Rein replaced his four meter talents
  (Moon's Pull, Spring Tide, Tidal Lore, Second Wave; 2026-12-09), which added nothing in the sims even
  with the bigger meters: he has the Tide 4-5 times a battle anyway. Priced again at level 5 with the
  bigger meters: Riptide +8, Slack Water +5, Breakwater +4, Undertow +2, and Quick Rein, Knight's Vow,
  Swift Arrows and Ebb Tide 0 to -2. Oro wins 93% of those battles (HP margin +68), so they barely tell
  his talents apart; whole runs gave Ilsa 75%, Vesk 60%, Oro 62%.

The sims price each talent (`run_sims.gd` T_<id>, against the same hero without it, at `lv=5`; their
"HP margin" tells talents apart where a hero wins nearly every battle). Deep Ranks (walls merge to triple
strength) added nothing and was replaced by Mending Crews; the meter talents started at half their
values. At level 5 (120 battles each, HP margin in points against the hero without it; about +-5 is
noise): Vesk's all add 3-7; Ilsa's 2.5 (Drilled Shields) to 14 (Warden's Oath), with Iron Thorns and
Stonemason's Pay about 13; Oro's Swift Arrows 6.5 and Riptide 4, but his six tempo and meter talents add
about nothing, as the AI fires Turning Tide at every chance (about 8 times a battle) and more or bigger
tides change little. Whole runs taking the first talent offered (40 a hero): Ilsa 92%, Vesk 75%,
Oro 65% (without talents 90%, 68%, 75%). So the AI now saves the Tide until it sends in two banners at
once, or an elite or champion (`BattleSide.tide_hold` 2, 2026-12-09; 3 was also tried). Oro's talents
then add: Riptide 8, Knight's Vow 5, Undertow 4, Swift Arrows 3, but Tidal Lore 2, Moon's Pull 1, Spring
Tide and Second Wave 0: he still has the Tide about 7 times a battle, so more meter adds little. The
hold also makes the Grey Emperor's Tide better timed: whole runs (with the bigger enemies and the
column-and-row walls) gave Ilsa 75%, Vesk 45%, Oro 70%, Vesk mostly falling to the Emperor (hold 3:
77%, 32%, 70%). Shield Bash is held the same way (2026-12-09): the AI tries it on copies of both boards and
fires when its hits are worth 3 of its level's walls (damage to the hero and power off charging banners
in full, strength off walls half, idle units knocked back to the reserve nothing; `BattleSide.bash_hold`,
`bash_worth`). Ilsa's battles at levels 1, 3 and 5 gained about 3 points of HP margin (holds 2, 4 and 6
did less), and she bashes 1.7-1.9 times a battle, not 2.3-2.6. Drilled Shields (+3), Battering Line (+2)
and Stonemason's Pay (+1) still add little at level 5. Whole runs gave Ilsa 68%, Vesk 55%, Oro 60%, within
the runs' noise: the AI breaks ties with the unseeded global random numbers, so the same seeds don't
replay exactly. The hero page (pause menu, "Your hero") lists the talents
and relics taken.

Further hero ideas: a necromancer whose dead return as weak undead units; a beastmaster with a
4-colour board; a tactician who sees the enemy's next 2 actions; a hero with 2 actions but 7-row columns.

## 3. Campaign
- **World map:** a painted map in the woodcut style, with roads between places (towns, forts,
  mission sites, dungeons). Heroes are tokens that travel along roads. This replaces the hex plan.
- **Time:** days. Travel and missions cost days; a day passes when you tap "End day". No real-time
  timers.
- **Story:** a written main quest plus a recruitment quest per hero, told in short text scenes with
  portraits. Kept simple at first, for testing. There will be different species and viewpoints. Open:
  does the viewpoint change by chapter, or are there 3+ parallel campaigns and then one big final
  campaign that brings them together (where the roguelike dungeons open)?
- **Missions:** story missions must be played. Side missions can be played or auto-resolved; some
  missions always require playing. Auto-resolve runs the real battle rules AI against AI, so the
  outcome depends on the hero and troops you sent, and you get a short report.
- **Parallel missions:** several heroes can be out on different missions at once.
- **Losing:** no game over. You retreat: troops are wounded, the hero is out for some days, and story
  missions can be retried.
- **Barracks:** troops are shared, and you draft an army for each mission ("same as last time" is one
  tap) by filling its 3 core slots (see Core slots). Some troops are exclusive to a hero, but could become shared somehow (a questline, relationship
  levels; open).
- **Tired troops:** troops that fought rest for some days before they're fit again, so you bring
  other types (and other heroes) to the next mission.
- **Troop progression:** no per-unit levels. Talents and relics can affect troops. Whole troop types
  improve, starting from small numbers (a Spearman hits for 3) so each upgrade shows (+1 ATK is a
  third more). How they improve is open (town upgrades such as Spearman → Pikeman are one option). The
  sims model it as troop-type levels 1–5 with flat steps (see 1. Battle, Levels).
- **Currency:** gold (recruit, upgrade, buy). Supplies only if travel needs a cost.

### Chapter 0: Rook (the tutorial; the user, 2026-12-10)
Before Chapter 1, a tutorial chapter follows Rook through three points of his life. It takes about an
hour to play. Rook is the hero you play throughout; Hadrik, the gruff lieutenant with the eyepatch, was
his teacher. Rook's child, grown up, is the player character of Chapter 1 (a person, not a battle hero).

**The user's decisions:**
- **Part 1, the town:** young Rook trains in his home town, with Hadrik as his teacher. Rook is level 1,
  with no elites or champions. The town is a painted map: tap a place and Rook walks the streets to it.
  The lessons are drills (a set board with one goal, Hadrik talking you through it), then a full
  sparring bout against Hadrik.
- **Part 2, the war:** a world map of a war campaign, starting in the middle of Rook's campaign and
  ending with Hadrik's sacrifice in the final battle and Rook coming home to his wife and child. It
  teaches elites, items, and troop upgrades bought with the gold the battles give. Rook goes from level
  3 to 5. Troop upgrades are levels of a whole troop type; promotions (Spearman to Pikeman) come later
  in the campaign. The enemies are the peoples already in the game.
- **Hadrik's sacrifice:** Rook fights every battle. In the final battle, when a huge enemy charge is
  about to land, a scene cuts in: Hadrik throws himself in front of it and dies, and the battle goes on.
- **Part 3, the last days:** two fights against an unknown army, teaching champions, with Rook at level
  7. Both are harder, but not too hard. The unknown army uses the existing troops in a dark palette;
  only the Dark Knight is new art. Both fights can be won. After the second, the Dark Knight arrives and
  kills Rook in a story scene, so the player never has to lose on purpose.

**Draft outline (Claude's, for the user to change):**
- **Rook's kit:** a new hero, Rook, Captain of the Grey Company: Spearmen, Archers and Men-at-arms
  (the special, fast and heavy roles), the Knight as his elite and the Destrier as his champion. His
  passive and ability are to be drafted and priced by the sims like the others.
- **Unlocks by story:** in the campaign, elites and champions join at story points, not at the quick
  fight's levels 3 and 4 (part 2 is at levels 3-5 but has no champions).
- **Levels skipped between parts** (1 to 3, 5 to 7): Rook takes the talent picks of the skipped levels
  at the start of the next part.
- **Losing** a battle in Chapter 0 retreats and offers it again, as everywhere in the campaign.
- **No days** in Chapter 0: the war map is a road of missions with a camp. Days come in Chapter 1.
- **Part 1 (about 15 minutes):**
  - Places in town: home, the training yard, the smithy, the tavern and the gate. The girl Rook will
    marry lives in the town, so the homecoming in part 2 lands.
  - Four drills: a formation that charges and strikes; a wall that stops a charge; dismissing,
    reinforcing and bonus actions; linked charges.
  - The spar against Hadrik shows the hero's ability.
  - It ends with Rook leaving with Hadrik to join the Grey Company, then years pass.
- **Part 2 (about 35 minutes):** 6-7 battles along the war road.
  - The camp, between battles, sells troop levels, potions and gear.
  - The first battle brings Rook's Knights in a scene, teaching elites.
  - Later battles teach breaking an enemy elite early, the camp, a relic with a power and the satchel,
    and gear.
  - An enemy hero leads the last battle before the final one.
  - The final battle is against Gorran Mudjaw's Marsh Warband (elites only), with Hadrik's sacrifice.
  - Rook reaches level 4 and then 5 along the road. Then Hadrik is buried, and Rook comes home.
- **Part 3 (about 10 minutes):**
  - Years later, the unknown army comes to the town.
  - The first fight brings Rook's champion and teaches blocking a champion's charge and sniping its
    power while it charges.
  - The second fight is the harder one.
  - The Dark Knight then kills Rook, while the child hides.
  - New portraits: young Rook, Rook's wife, the child and the Dark Knight.
- **Placeholder names:** Maren (the wife) and Wren (the child: a bird, like Rook).
- **Building order:**
  1. The campaign framework: chapter progress in a save slot, scene scripts as data (the talk screen
     generalised), battle setups from data (fixed armies, levels, unlocks, scripted events), retry on a
     loss. **Done 2026-12-10**:
     - An empty save slot offers the campaign or a quick fight.
     - Chapter 0 is a skeleton that runs through every kind of step: a part 1 spar with Hadrik (a scene
       cuts in on turn 2), part 2 with one battle, part 3 with one fight, and the scenes between.
     - Campaign battles start at full HP. A lost one is offered again as if unfought (potions come back).
     - Rook's passive and ability are placeholders (none, and Rally) until his kit is drafted.
     - People not drawn yet (young Rook, Maren, Wren, the Dark Knight) show an initial.
  2. Part 1: the town map, the drills (from the How to play lessons, with goals) and the spar. **Done
     2026-12-10**:
     - Hollin, the town, is painted in code (`tools/towns`) and baked into `TownData`, as a hand-coloured
       woodcut town view from above (the user, 2026-12-12: maps in 3/4, "just move a token"; then, after
       a bird's-eye ink town plan, "more like this, but with watercolors. if scrolling is needed so be
       it"): a walled town on a river, with a bridge, a mill, the market and town hall, the chapel, the
       training yard and about 480 houses packed along the streets. It is 688 x 1560, so it scrolls. Tap
       a place and Rook's token slides there along the streets.
     - The spar is 21 troops a side, like every other army (it was 15, and AI-vs-AI spars ran about 40
       turns each, some stalling), with Hadrik at 8 HP (40% of a level-1 hero): the AI won 16 of 16 in
       about 21 turns each. The place the story wants has a red pennant; places with
       something to hear on the way (the bakery, the tavern) show a speech mark, once each.
     - Four drills on set boards, with Hadrik coaching from a box over his empty back rows: the march (a
       banner charges), the wall (walls stop his charge; it starts over if the charge gets through),
       the cascade (dismiss, then Reinforce) and the link. Each has a solution the tests play on the
       rules.
     - The story: the morning walk to the yard (helping Maren with the baker's cart on the way), two
       drills, an errand to Oswin the smith (Old Bess at the Crooked Pike on the way), two more drills,
       the spar, an evening at the bakery, and Rook leaving with Hadrik from the east gate.
     - Open: the spar doesn't teach the hero's ability yet (Rook's is a placeholder). Maren, Oswin and
       Bess show initials until they are drawn.
  3. Part 2: the war map, gold and the camp, the item and elite lessons, Hadrik's sacrifice. **Done
     2026-12-12**:
     - The war road is a map like Hollin's (`tools/towns/ostry.js`): the Ostry Marches, 688 x 1800. The road
       runs north from the Grey Company's camp at Ostry Ford, along the old causeway through the fens, through
       burned Fenwick, past the Greywatch tower, over Saltbridge, past the Hagstone, to Mudhold, Gorran
       Mudjaw's stockade on an island in a mere. Rook's token walks it between battles.
     - Twelve years on, Rook is level 3 with level 2 troops. Sir Edric brings two Knights, and a drill shows
       how an elite charges. Six battles:
       - the causeway (the Warband, no elites);
       - Fenwick (a Wodewose; Hadrik cuts in when it starts charging: hit it early), then level 4;
       - the Greywatch, which gives the War Bell, the first relic with a power (the satchel);
       - Saltbridge (the Free Company; Hadrik reminds you of the satchel);
       - the Hagstone, Captain Rusk leading (the first enemy hero), then level 5;
       - Mudhold: Gorran Mudjaw and two Wodewose.
     - Hadrik's sacrifice: in Mudhold, when an enemy elite is about to strike (from Rook's second turn; any
       charging banner from his fourth, so it always happens), a scene cuts in, Hadrik throws himself in front of it and the banner is
       destroyed. After the battle he dies ("Not bad, boy. Not good. But not bad."), is buried under the
       Greywatch, and Rook walks home through Hollin to Maren and Wren.
     - Gold: the battles pay 230 in all into a war chest. Three camps (after Fenwick, Saltbridge and the
       Hagstone) train a core troop type a level (to 3, then 4 at the last: 30 and 60 gold), and sell potions
       (15) and, from Saltbridge, where Oswin is now the Company's armourer, gear (25 + 5 an affinity point).
       All prices are a first draft.
     - AI vs AI (16 games each, Rook at level 2-3 troops without items): the causeway, Fenwick, the
       Greywatch and Saltbridge 16 of 16; the Hagstone 13 (Rusk at 40% of a hero's HP; 2 of 16 at 65%);
       Mudhold 12 with Hadrik's stand, 10 without (it fired in all 16, about Rook's eighth turn, while
       any banner could set it off only from his seventh; a smoke run then won before it, so now his fourth; another then won before any banner was about to strike, so from then any charging banner will do, 2026-12-16). Gorran's
       third Wodewose and 80% HP made it 0-3 of 16.
     - Open: Rook has no talents yet, so his level-ups only say so. Sir Edric, Captain Rusk and Gorran show
       initials until they are drawn.
  4. Part 3: the dark palette, the champion lessons, the two fights, the Dark Knight and the ending. **Done
     2026-12-16** (first draft):
     - Eight years after the war, back in Hollin, Rook is level 7 with level 4 troops and level 3 Knights. The
       watch bell rings; Rook walks to the east gate, where old Sir Edric brings the duke's destriers (the
       champion joins at level 2) and a drill shows how it charges (two of its colour behind each half).
     - The Bannerless are the existing troops in the dark colours (the team colours sunk toward ink, figures in
       blackened steel): Brutes, Shieldbearers and Outriders with Wardens and a Castellan, at level 7.
       - The east gate: two Wardens and the Castellan, at 40% of a hero's HP. Edric cuts in when their
         champion charges: wall it, or hit it while it's weak (once in the chapter: at the market if the
         gate's never charged). It pays 80 gold.
       - Oswin's forge: the last camp, training core troops to level 5 (100 gold) and selling every potion and
         piece of gear.
       - Rook sends Maren and Wren west over the bridge, and holds the market: the same army at 60% HP, with
         Turning Tide.
     - Then the Dark Knight (the new portrait: black plate, the visor raised over a gaunt face, a black plume)
       comes for Rook: "It was never the town we came for. It was you." A card tells the duel; Wren, hidden
       under the baker's cart, saw it all. Maren finds Wren in the market: "One day I'll find him."
     - AI vs AI (16 games each, Rook's level 4 troops and no items): the gate 16 of 16 (Rook keeps about three
       quarters of his HP); the market 10 of 16 (15 of 16 with level 5 troops). Both run about 20-40 rounds
       each, longer than Part Two's (the open problem of high levels: hero HP keeps growing).
     - Open: Sir Edric, Maren and Wren show initials until drawn.

## 4. Side content
- **Quick fight:** today's roguelite run (node map, relics, boss) stays reachable from the main menu.
  Its map never joins two places of the same kind by a road, and no path has more than 2 battles in
  a row (the user asked for fewer repeats, 2026-12-05). Ordinary battles are against an army with no
  leader (the Marsh Warband, the Abbey Levy, the Free Company: the troops of an enemy hero's people,
  with no passive or ability); only elite places and the keep have enemy heroes (the user, 2026-12-09).
  No enemy army is smaller than the player's starting 21: battles 21 troops plus one a layer, elites
  24 plus one a layer, the keep 32. With 12 at first, enemies built a few walls and had nothing left.
- **Dungeons (later):** roguelike runs inside the campaign: one hero, temporary relics, loot to take
  home. No permadeath for loved characters (to be discussed).

## 5. Saves, platform, legal
- **3 save slots**, autosaved, and the game can be suspended at any moment (mid-battle too). Built in
  M2 (the user, 2026-12-06): until the campaign exists, each slot holds a quick-fight run. Saves
  happen at every screen change and in battle at the start of each turn and whenever you may act; tap
  your hero panel (the three bars) for the pause menu: Resume, or Save and quit. The title offers
  Continue (the newest save) and the slot list, where a run can be continued or erased. A finished
  run frees its slot. Erasing asks twice (the user, 2026-12-10), with the erasing answer in a different
  place on each page so a double tap keeps the save; the settings page (from the title) can erase
  every save the same way.
- Made for fun for now; it may become commercial later. Keep everything legal and ethical: original,
  public domain or CC0 content only. Vercel Hobby (the web test host) is non-commercial only.
- Audio: quiet, basic medieval music and battle sounds now (synthesized), improved in the presentation
  milestone. The settings page (title and pause menu) has music and effects volume and the animation
  speed, the palette (Deep pigments, Chronicle, Illuminated, Earth, Royal, Autumn: the team colours,
  for players who prefer another look) and a colour-blind mode (Off, Deuteranopia, Protanopia,
  Tritanopia): the team colours best told apart by that type, with heraldic hatching on tiles and banners
  as well. A colour-blind mode replaces the palette.
- **How to play** (the user, 2026-12-06: a tutorial with animated examples): 9 short pages (moving,
  banners, the charge, walls, cascades, linked charges, fusion, elites and champions, your hero), each
  with a demo the real battle plays by itself. A new player sees it after choosing a name; it opens from
  the title and the pause menu too. A guided first battle could come with the campaign.
- **Player name** (the user, 2026-12-06): asked on first launch and kept with every save (with a random
  player id), so human playtests can tell who did what. It can be changed in the settings.

## 6. Architecture (current code)
```
scripts/
  game_data.gd          static content (units, heroes, abilities, relics, enemies) as literal tables
  defs/                 typed definitions read from those tables: UnitDef, HeroDef, ItemDef, TalentDef,
                        ArmyDef
  run_state.gd          autoload: the run in progress, its slot and stage (to_dict/load_dict)
  save_game.gd          the 3 save slots (files in user://saves)
  profile.gd            the player across runs: name, id and settings (user://profile.cfg)
  main.gd               screen flow: every screen of a run is a saved stage
  battle/battle_side.gd pure rules for one side (cloneable, testable)
  battle/battle_ai.gd   AI: plans two actions ahead on cloned boards, forecasts the coming strikes
  battle/effect.gd      rule effects switched on by mods (effects.gd), with hooks BattleSide calls
  battle/battle.gd      battle view, input, animation, turn sequencing
  battle/pixel_art.gd   woodcut palette, sprites and pixel fonts, baked into textures
  audio/synth.gd        sound effects and music synthesized in code
  audio/sound.gd        autoload "Sound": plays effects, switches music
  screens/menu_screen.gd generic choice screen (menus, rewards, events, settings), with a text field,
                        sliders and a live demo (How to play)
  screens/lessons.gd    the How to play pages: text, starting boards and moves of each demo
  battle/demo_battle.gd a battle that plays a lesson by itself, through the real view and touch code
  screens/map_screen.gd woodcut route map (quick fight)
tests/
  test_rules.gd         unit tests + 16 AI-vs-AI battles
  smoke_flow.gd         drives a whole run through the real screens, suspending and resuming on the way
  sim/run_sims.gd       AI-vs-AI balance sims per rule variant (sim/rule_variants.gd)
  sim/greedy_ai.gd      the old one-action AI, a baseline for the sims
```
Rules are kept separate from the view on purpose. The AI, tests and balancing sims all reuse
`BattleSide` with no scene running. Auto-resolved missions will too.

**Refactors for the campaign (done in M2, 2026-12-06):** typed definitions (`UnitDef`, `HeroDef`,
`ItemDef`) as GDScript classes in code, not `.tres` files (the user: one source of truth, readable
diffs); effect hooks, so relics, talents and doctrines can change rules, not just numbers (a mod key
either adds a number or switches on an `Effect`; hooks: turn start, reinforce, formation, wall, strike,
struck, piece lost, dismiss); a save system with 3 slots and suspend.

## 7. Milestones
1. **M1 — Battle depth:** rule D, charge times, linked charges, the damage scale, basic audio
   elites and champions, the two-action AI, fusion, a first draft of unit skills (done); then a
   balance pass with the sims.
2. **M2 — Foundations (now, from 2026-12-06):** typed content definitions in code, 3 save slots with suspend, effect hooks, settings page.
3. **M3 — Heroes:** levels, talents, Leadership, affinities, equipment slots, relics, durability items,
   potions, relic powers, more heroes.
4. **M4 — Chapter 0, the tutorial (next, the user 2026-12-10):** Rook's town, war and last days (see 3.
   Campaign, Chapter 0). About an hour of play; playtest on a phone. Then the Chapter 1 slice: the road
   map with days, a town, the barracks and drafting, tired troops, about 6 missions, 2 recruitment
   quests and story scenes. Leadership and troop affinities (M3) can wait for the barracks.
5. **M5 — Parallel missions:** several heroes out at once, auto-resolve with battle reports.
6. **M6 — The campaign:** more chapters, the story structure, more heroes, units and enemies.
7. **M7 — Side content:** dungeons; quick fight polish.
8. **M8 — Presentation:** real audio, UI polish, app-store builds (Android/iOS), then a
   landscape/desktop port.

## 8. Open questions
- Story structure: viewpoint per chapter, or 3+ parallel campaigns and a final one?
- Equipment numbers (2026-12-10, first draft): the slots by level, the affinity points by level and each
  item's cost. Hero affinities (an item costing less for the hero it suits) are not in yet.
- How do whole troop types improve?
- How do hero-exclusive troops become shared?
- Unit families: is the first draft (Footmen, Riders, Old Ways) right?
- Unit skills: the first draft stays for now (the user, 2026-12-06); revisit after play. Is the Brute too
  strong? (Hero abilities, relics and enemy passives became shares on 2026-12-07, so they work at every
  level.)
- Fusion: adding the new banner's power is the rule "for now" (the user, 2026-12-06); revisit after
  play.
- Hero HP by level: decided 2026-12-07 (the sims' 12 → 48 was "way too low"): 20, 24, 40 (elites),
  50 (champion), then about +12% a level to 100 at level 10 (`GameData.HERO_HP`). Tune by play.
- Enemy abilities: Bulwark (the Pale Abbess) is purely defensive, which the user doesn't like for heroes,
  and the sims say it adds nothing to a side's wins and makes battles longer. Kept for now, to revisit with
  the enemy heroes (user, 2026-12-07; offered: Benediction, her charging banners +25% and walls +50%, or
  Penance, the enemy's charging banners -25% and her walls +50%).
- Talents in the campaign: less random than the quick fight's 2 random offers (the user, 2026-12-08).
  A fixed tree per hero, or offers from a list the player can see ahead?
- Dungeon rules (stakes without permadeath of loved characters).
