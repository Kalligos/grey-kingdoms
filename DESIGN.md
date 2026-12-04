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
  - *Dismiss*: drag any idle unit onto the enemy's side (or select it and press Dismiss, until that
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
  (see Troop progression). Small numbers round: +25% on a 3 is +1, so flat bonuses (+1) read best.
- **Charge times:** mostly 2 or 3 turns, a few 4. Archers strike after 1. Archer 1, Mystic 2,
  Spearman, Shieldbearer, Outrider and Militia 3, Brute 4.
- **Families** (first draft): Footmen (Spearman, Shieldbearer), Riders (Outrider, Archer) and Old
  Ways (Brute, Mystic). Each family has an elite and a champion.
- **Elites (1×2):** 2 rows tall, with gold studs in the corners. An idle elite charges when two
  units of its colour stand right behind it. They join it, and the charging elite stays 2 rows tall
  under a shorter, pointed banner with gold pole ends. Any two units work; two of its own family make
  it empowered (+50%, gold trim), the same idea as rule D. Elites move (to a column with 2 free
  rows), can be dismissed and link like any banner, but never become walls. Reinforce only places
  them where 2 rows are free and never completes one by accident.
  - **Warden** (Footmen): ATK 5, charge 3, toughness 3 while it waits. An armoured halberdier.
  - **Knight** (Riders): ATK 6, charge 3, toughness 2.
  - **Wodewose** (Old Ways): ATK 7, charge 4, toughness 3. The wild man of the woods, a stock
    figure of medieval woodcuts.
  - Each hero brings 2 of a signature elite (Ilsa Wardens, Vesk Wodewoses, Oro Knights); Leadership
    will set how many later. Campaign enemies field their own: none in early battles, 1 from the
    third layer, 2 in elite fights and 3 for the boss.
- **Champions (2×2):** 2 columns wide and 2 rows tall, with gold studs on the corners and edges. An
  idle champion charges when two units of its colour stand right behind each of its halves (4 in
  all). They join it, and it charges as one 2×2 gonfalon (three tails, an all-gold pole) down both
  its columns with one pool of power, meeting the nearest enemy piece in either column first. Any
  four units of its colour work; four of its own family make it empowered (the sims showed that
  requiring 4 of its family is far too strict, see below).
  - It stands at the same rows in both its columns: if one column is shorter, the row in front of it
    in that column stays empty.
  - Nothing sorts past a champion (a formation formed behind it charges from there), so a column
    never grows when it sorts.
  - Drag it by either half: the half you hold lands on the column you drop it on. It needs 2 free
    rows in both columns. Reinforce puts it as far forward as it fits, so there is room behind it.
  - **Castellan** (Footmen): ATK 10, charge 3, toughness 5. Crowned great helm, tower shield, sword.
  - **Destrier** (Riders): ATK 11, charge 3, toughness 4. A barded warhorse and its lancer.
  - **Ettin** (Old Ways): ATK 13, charge 4, toughness 5. The two-headed giant of English folklore.
  - Each hero brings 1 (Ilsa a Castellan, Vesk an Ettin, Oro a Destrier). Campaign enemies field one
    in elite fights and for the boss.
- **Linked charge:** formations of the same colour that strike on the same turn (same colour, same
  timer) are linked. A pair gains +25% power each, and every further banner adds a bit more
  (3 linked: +35%, 4: +45%). Linked banners show a gold chain instead of the hourglass, so you can
  plan links.
- **3+ same colour horizontally → walls.** Each unit becomes a wall (2 HP + unit/hero bonuses;
  Shieldbearers +2).
- **Walls merge:** a wall right behind another wall merges into it, up to double a single wall's
  strength (iron-strapped look). The stones join the front wall and the soldier returns to the
  reserve, so merging frees a cell and a unit. A damaged double wall tops up the same way.
- **Sorting:** walls, then formations, then idle units, front to back (but never past a champion).
- **Bonus actions:**
  - *Combo:* every match beyond the first from one move is +1 action.
  - *Cascade:* every match set off by a gap or a slide is +1 action. That covers matches after a
    dismiss, after pieces slide behind a new formation, on your side after your own formation
    charges away, and at the start of your turn, when the gaps the enemy's strikes left close. So a
    side that was hit hard can start its turn with extra actions.
- **Strike:** when the timer hits 0, the formation charges down its column. Each enemy piece absorbs
  power equal to its toughness (HP, or the remaining power of an enemy formation). Leftover power
  hits the hero (a champion strikes both its columns). Units always return to the reserve, so armies
  grind down but don't vanish. The pieces it breaks leave a gap that stays open until the struck
  side's turn (see Cascade).
- **Meter:** the damage dealt, plus unit and relic bonuses.
- **Sound:** quiet placeholder music and effects, synthesized in code (`scripts/audio/`).

- **Scale:** small numbers that upgrades will grow (2026-12-04): heroes have 14–16 HP (campaign
  enemies 5+, elite fights 9+, the boss 18). Battles take about 10 rounds in the sims, close to the
  10–12 rounds before rule D.

### What the sims say (tests/sim/run_sims.gd, 180 AI-vs-AI battles per option)
- **Damage scale:** cutting power alone made battles 40–50% longer (14–15 rounds); HP has to shrink
  with it. Halving every number made battles 15% longer (13 rounds), because toughness and walls
  can't halve cleanly (an Archer can't have 0.5 HP, a wall went from 3 to 2), so defence got
  relatively stronger. Hero HP 13 instead of 15 brings it back to 11.3 rounds.
- **Links** happen on about 1 strike in 5 when the AI aims for them. The bonus shortens battles by
  about 8%.
- **Fusion** (stacking a new formation behind a same-colour one in the same column) only comes up for
  1–2% of formations, and almost never with the same troop. It isn't worth a rule unless a hero or
  doctrine is built around it.
- **Tiredness inside a battle** (troops that struck sit out 2 turns) doesn't add variety: the AI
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
    to 11.5 rounds (an open question, see 8).
- **Current rules** (16 HP per side, 2 elites and 1 champion each): 1.24 formations per side-turn,
  18% of turns with none, about 0.30 bonus actions per turn, battles of 13.8 rounds. The player
  heroes' side wins 69% (faster Archers favour Ilsa and Oro); to be tuned in the balance pass.

### Next battle features (in rough priority order)
- **Unit families:** more types per family as units are added (keep them well spread but not too
  spread); elites to recruit; Leadership.
- **Special abilities per unit type.** No rock-paper-scissors between types, because the game will have
  many of them. Ideas: pierce (ignores walls), splash (hits neighbouring columns), regen, ranged
  (strikes the back row first), shields that counter.
- **Better AI:** 2-ply search and defensive awareness (walls in front of incoming attacks are already
  weighted).
- **Spiked walls** that damage attackers.

## 2. Heroes
- **Roster:** hand-made heroes with personalities. They join through the main story, side quests and
  "secret" events. About 6–8 for the first release; the current three are the first.
- **One hero commands each battle** (the hero is the HP pool behind the board, as now).
- **Levels:** XP from battles. Each level gives small stat gains (HP, Leadership) and a pick of 1 of 2
  talents from that hero's own tree. Level cap around 15–20. Talents can change rules (doctrines).
- **Leadership** sets the army size a hero can take and how many elites.
- **Affinities:** each hero leads some troop types better (e.g. Ilsa with Shieldbearers), and may get
  more out of some relics.
- **Equipment** (details open, see Open questions):
  - **Relics:** lasting effects that never wear out. A relic can affect the troops under the hero who
    wears it, and some give an active power.
  - **Gear (durability items):** normal equipment that loses 1 durability per battle fought.
  - **Potions:** single use.
  - **On the battle screen:** potions and relic powers share one button that opens a small tray. The
    left button becomes that tray once potions exist (dismissing is already a drag to the enemy side).
  - **Slots** open as the hero levels, for example: 1 relic slot, then 1 relic + 1 durability slot,
    and so on, until late slots accept either kind (perhaps one stays durability-only). The other
    option is to open every slot at once and limit what a hero can wear with affinity points.
- **Loot:** hand-made named items in a few rarities, from battles, bosses and quests. Random stats
  only in dungeons.

| Hero | Army | Passive | Ability | Doctrine idea |
|---|---|---|---|---|
| Marshal Ilsa | Spear/Shield/Archer | Walls +1 HP | Rally: +2 actions | Walls counter-attack for 1 |
| Vesk the Burned | Brute/Spear/Archer | +25% power | Firebrand: 2 dmg to each enemy front | Dismissed units explode for 1 dmg |
| Oro Stillwater | Archer/Mystic/Rider | Free reinforce, +1 meter | Turning Tide: advance all charges | Can move *any* unit, not just the back one |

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
  tap). Some troops are exclusive to a hero, but could become shared somehow (a questline, relationship
  levels; open).
- **Tired troops:** troops that fought rest for some days before they're fit again, so you bring
  other types (and other heroes) to the next mission.
- **Troop progression:** no per-unit levels. Talents and relics can affect troops. Whole troop types
  improve, starting from small numbers (a Spearman hits for 3) so each upgrade shows (+1 ATK is a
  third more). How they improve is open (town upgrades such as Spearman → Pikeman are one option).
- **Currency:** gold (recruit, upgrade, buy). Supplies only if travel needs a cost.

## 4. Side content
- **Quick fight:** today's roguelite run (node map, relics, boss) stays reachable from the main menu.
- **Dungeons (later):** roguelike runs inside the campaign: one hero, temporary relics, loot to take
  home. No permadeath for loved characters (to be discussed).

## 5. Saves, platform, legal
- **3 campaign save slots**, autosaved, and the game can be suspended at any moment.
- Made for fun for now; it may become commercial later. Keep everything legal and ethical: original,
  public domain or CC0 content only. Vercel Hobby (the web test host) is non-commercial only.
- Audio: quiet, basic medieval music and battle sounds now (synthesized), improved in the presentation
  milestone. The settings page adds volume, the animation speed slider, palettes and a colour-blind mode.

## 6. Architecture (current code)
```
scripts/
  game_data.gd          static content (units, heroes, abilities, relics, enemies)
  run_state.gd          autoload: run persistence + map generation + enemy generation
  main.gd               screen flow / state machine
  battle/battle_side.gd pure rules for one side (cloneable, testable)
  battle/battle_ai.gd   greedy AI using cloned simulations
  battle/battle.gd      battle view, input, animation, turn sequencing
  battle/pixel_art.gd   woodcut palette, sprites and pixel fonts, baked into textures
  audio/synth.gd        sound effects and music synthesized in code
  audio/sound.gd        autoload "Sound": plays effects, switches music
  screens/menu_screen.gd generic choice screen (menus, rewards, events)
  screens/map_screen.gd node map view
tests/
  test_rules.gd         unit tests + 30 AI-vs-AI battles
  smoke_flow.gd         drives a whole run through the real screens
  sim/run_sims.gd       AI-vs-AI balance sims per rule variant (sim/rule_variants.gd)
```
Rules are kept separate from the view on purpose. The AI, tests and balancing sims all reuse
`BattleSide` with no scene running. Auto-resolved missions will too.

**Refactors needed for the campaign:** move `GameData` into custom `Resource` types (`UnitDef`,
`HeroDef`, `ItemDef`) as `.tres` files; replace mod dictionaries with an effect/hook system
(`on_formation_created`, `on_strike`, `on_wall_hit`...) so relics, talents and doctrines can change
rules, not just numbers; a save system with 3 slots and suspend.

## 7. Milestones
1. **M1 — Battle depth (now):** rule D, charge times, linked charges, the damage scale, basic audio
   elites and champions (done); then unit special abilities, 2-ply AI, balance with the sims.
2. **M2 — Foundations:** content as Resources, 3 save slots with suspend, effect hooks, settings page.
3. **M3 — Heroes:** levels, talents, Leadership, affinities, equipment slots, relics, durability items,
   potions, relic powers, more heroes.
4. **M4 — Chapter 1 slice:** the road map with days, a town, the barracks and drafting, tired troops,
   about 6 missions, 2 recruitment quests, story scenes. About an hour of play; playtest on a phone.
5. **M5 — Parallel missions:** several heroes out at once, auto-resolve with battle reports.
6. **M6 — The campaign:** more chapters, the story structure, more heroes, units and enemies.
7. **M7 — Side content:** dungeons; quick fight polish.
8. **M8 — Presentation:** real audio, UI polish, app-store builds (Android/iOS), then a
   landscape/desktop port.

## 8. Open questions
- Story structure: viewpoint per chapter, or 3+ parallel campaigns and a final one?
- Equipment slots: unlock by level, or all open with affinity points?
- How do whole troop types improve?
- How do hero-exclusive troops become shared?
- Unit families: is the first draft (Footmen, Riders, Old Ways) right?
- Champions made battles longer (13.8 rounds): lower hero HP to 13 (11.5 rounds), or keep 14–16 and
  accept longer battles until the balance pass?
- Dungeon rules (stakes without permadeath of loved characters).
