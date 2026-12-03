# Records of the Grey Kingdoms — Design Doc (v0.2)

## Pitch
A tactical column-battler, built on the "stack, match, charge" genre of puzzle combat, inside a
roguelite war campaign. Every run you lead one hero, and each hero changes the *rules* of the board,
not just the numbers, across a world map where the route you take shapes your army.

## Pillars
1. **Readable tactics.** Each board state shows what will happen: power, turns, walls.
2. **Heroes bend the rules.** A hero should change how you play, not just add +10%.
3. **The campaign is the deckbuilder.** Recruiting, losing and upgrading troops between fights is
   the meta-game, like building a deck in a card roguelite.
4. **Short battles, long consequences.** Battles take 3–6 minutes. HP, losses and relics carry over.
5. **Phone first.** Designed for a portrait phone held in one hand: touch only (no hover, no
   right-click), large tap targets, sessions you can pause at any point. Desktop/landscape is a later port.

---

## 1. Battle (implemented in the prototype)
- 8 columns × 6 rows per side. Columns stack toward the front, with no gaps.
- **Actions (3 per turn):**
  - *Move*: take the **back** unit of a column and drop it at the back of another column
    (tap it, then tap the column, or drag it).
  - *Dismiss*: select any idle unit and press Dismiss (it goes back to the reserve). Units behind
    it slide forward, which can set off matches.
  - *Reinforce*: refill the board from the reserve. Placement avoids accidental matches.
  - *Ability*: free; needs a full meter (12).
- **Layout (portrait):** enemy panel, enemy board, a status strip, your board, your panel, then
  three thumb-sized buttons (Reinforce/Dismiss, Ability, End turn).
- **3 same colour vertically → formation.** Colour alone decides the match. The formation then fights
  as one troop type:
  - **3 of a type → empowered:** that type, +25% power, with a gold-trimmed banner.
  - **2 of a type → standard:** the majority type. The odd member only fills the rank, so 2 Archers +
    1 Brute strike fast and light, like Archers.
  - **3 different → militia:** a neutral levy (ATK 3, charge 2).

  Power is 3 × the troop's ATK, charge is the troop's, meter is 3 × the troop's. This rule ("D") won
  the AI-vs-AI comparison of four rules (see `tests/sim/run_sims.gd`). It gave the most formations
  and the fewest empty turns, and every unit type shows up as its own formation.
- **3+ same colour horizontally → walls.** Each unit becomes a wall (3 HP + unit/hero bonuses).
- **Sorting:** walls, then formations, then idle units, front to back.
- **Combos:** every match group beyond the first from one action = **+1 action**.
- **Strike:** when the timer hits 0, the formation charges down its column. Each enemy piece absorbs
  power equal to its toughness (HP, or the remaining power of an enemy formation). Leftover power
  hits the hero. Units always return to the reserve, so armies grind down but don't vanish.
- **Meter:** half the damage dealt, plus unit and relic bonuses.

### Next battle features (in rough priority order)
- **Linking:** two same-colour formations stacked in one column fuse (power ×1.5, keep the longest timer).
- **Wall stacking/merging** and walls that damage attackers ("spiked").
- **Elite units (1×2) and champions (2×2)** that need 2 or 4 matching cores behind them to charge,
  like big tiles in a block puzzle.
- **Unit traits:** pierce (ignores walls), splash (hits neighbouring columns), regen, ranged (strikes
  the back row first), and so on.
- **Animations/juice:** tweened moves, screen shake, damage numbers, SFX.
- **Better AI:** 2-ply search and defensive awareness (walls in front of incoming attacks are already
  weighted).

## 2. Variable heroes (partly implemented)
Each hero = starting army + passive mod + active ability + **doctrine** (a rule change, planned).

| Hero | Army | Passive | Ability | Doctrine idea |
|---|---|---|---|---|
| Marshal Ilsa | Spear/Shield/Archer | Walls +1 HP | Rally: +2 actions | Walls counter-attack for 1 |
| Vesk the Burned | Brute/Spear/Archer | +25% power | Firebrand: 3 dmg to each enemy front | Dismissed units explode for 2 dmg |
| Oro Stillwater | Archer/Mystic/Rider | Free reinforce, +1 meter | Turning Tide: advance all charges | Can move *any* unit, not just the back one |

Further hero ideas: a necromancer whose dead return as weak undead units; a beastmaster with a
4-colour board; a tactician who sees the enemy's next 2 actions; a hero with 2 actions but 7-row columns.

**Hero XP/talents across a run:** level up after battles and pick 1 of 2 talents (a small tech tree
per hero). This is where most build variety comes from.

## 3. World map campaign (placeholder implemented)
The prototype uses a vertical branching node map, start at the bottom and boss at the top
(battle / elite / recruit / camp / shrine / boss), with persistent HP, army and relics.

**Target vision (the "completely different" part):**
- A **hex overworld of regions**, scrolled and pinch-zoomed on a portrait screen. Each region is one run "act", with factions that hold territory.
- Moving costs **supplies/days**. Enemy armies move too. Avoiding or ambushing them matters.
- **Towns** (recruit, upgrade units, buy relics), **forts** (siege battles with pre-built enemy walls),
  **events** (text choices with risk/reward), **allied heroes** you can free and swap to mid-run.
- **Army attrition:** troops lost in a battle are wounded and come back only after resting or healing,
  so a costly win hurts the next fight.
- **Doom clock:** a spreading blight (the "Ash") eats map tiles each day, which pushes you forward.

## 4. Roguelite structure
- **Run:** 3 acts × ~8 encounters + a boss each. Death ends the run.
- **Meta-progression:** unlock heroes, new unit types in the recruit pool, relics, and starting perks.
  Keep it mostly *sideways* (more options), not raw power.
- **Ascension/heat levels:** opt-in difficulty modifiers after the first win.
- **Seeds:** RunState already supports a fixed seed, so a daily run is easy to add.

## 5. Architecture (current code)
```
scripts/
  game_data.gd          static content (units, heroes, abilities, relics, enemies)
  run_state.gd          autoload: run persistence + map generation + enemy generation
  main.gd               screen flow / state machine
  battle/battle_side.gd pure rules for one side (cloneable, testable)
  battle/battle_ai.gd   greedy AI using cloned simulations
  battle/battle.gd      battle view, input, animation, turn sequencing
  battle/pixel_art.gd   woodcut palette, sprites and pixel fonts, baked into textures
  screens/menu_screen.gd generic choice screen (menus, rewards, events)
  screens/map_screen.gd node map view
tests/
  test_rules.gd         unit tests + 30 AI-vs-AI battles
  smoke_flow.gd         drives a whole run through the real screens
  sim/run_sims.gd       AI-vs-AI balance sims per matching rule (sim/rule_variants.gd)
```
Rules are kept separate from the view on purpose. The AI, tests and future balancing scripts all
reuse `BattleSide` with no scene running.

**Suggested refactors as content grows:** move `GameData` into custom `Resource` types (`UnitDef`,
`HeroDef`, `RelicDef`) as `.tres` files; replace mod dictionaries with an effect/hook system
(`on_formation_created`, `on_strike`, `on_wall_hit`...) so relics and doctrines can change rules,
not just numbers.

## 6. Milestones
1. **M1 — Fun board (now → 2 weeks):** linking, elites, animations, balance pass. Goal: battles feel
   good with placeholder art.
2. **M2 — Heroes matter:** doctrines, hero leveling and talents, 6 heroes, 12 unit types.
3. **M3 — The world:** hex overworld, supplies, moving enemy armies, towns, events.
4. **M4 — Roguelite loop:** meta unlocks, 3 acts, ascension, save/load mid-run.
5. **M5 — Presentation:** art direction, audio, UI polish, app-store builds (Android/iOS), then a
   landscape/desktop port.
