# Records of the Grey Kingdoms

A Godot 4.3 (GDScript) roguelite column-battler. Read DESIGN.md for the vision and roadmap,
and README.md for how to run, test and deploy.

## Platform rules (important)
- **Mobile-first, portrait.** Design size is 720x1280 with `stretch/aspect = expand`. Screens must
  work on taller phones (19.5:9 and up): Node2D screens centre themselves with a `_center()` that
  sets `position` from the viewport size (see `battle.gd`, `map_screen.gd`). Controls parented to a
  plain Node must size themselves to the viewport (see `MenuScreen._fit`).
- **Touch only.** No hover states, right-click or keyboard-only features. Use left-button press and
  release events (touch is emulated as mouse) and `get_local_mouse_position()`. Tap targets should
  be at least ~76 px in design units.
- Desktop/landscape is a possible later port: don't design for it now.
- Web export is single-threaded (`variant/thread_support=false`), so no COOP/COEP headers are needed.

## Architecture
- `scripts/game_data.gd`: `GameData`, all static content (units, heroes, abilities, relics, enemies),
  written as literal tables (`UNIT_DATA`, `HERO_DATA`, `RELIC_DATA`...) and read only through typed
  definitions in `scripts/defs/`: `GameData.unit(id)` gives a `UnitDef`, `hero(id)` a `HeroDef`,
  `item(id)` an `ItemDef`, `talent(id)` a `TalentDef`, `armies()` the `ArmyDef`s (`unit_ids()`, `talent_ids(hero)`, `hero_ids()`, `enemy_heroes()`, `boss()`, `relic_ids()`). A key
  a def doesn't have is an error (`ContentDef.fill`). Abilities and skills are still plain tables.
- Effects (`scripts/battle/effect.gd`, `effects.gd`): a hero's or relic's `mods` hold plain numbers
  (summed, read by the rules) and keys that switch on a rule `Effect` (`Effects.make`), the value being
  its parameter: `wall_thorns`, `free_reinforce` and `wall_mend` so far. `BattleSide` calls the hooks an effect
  lists (`on_turn_start`, `reinforce_cost`, `on_reinforce`, `on_formation`, `on_wall`, `on_strike`,
  `on_struck`, `on_lost`, `on_dismiss`; add more as content needs them). Effects are shared by clones and
  keep their battle state in `side.state` (cloned and saved). `BattleAI.forecast` still models
  `wall_thorns` from the mod: a new effect that changes strikes may need a line there.
- `scripts/battle/battle_side.gd`: `BattleSide`, the pure battle rules. No nodes; cloneable for the AI.
  A champion is one Dictionary in two columns ("width" 2, "col" = its left column) at the same rows in
  both: use `pieces()` to visit each piece once, `rows()`/`heights()` for positions (not a sum of
  heights), and `clone()` re-links the copies. Destroyed pieces become "hole" pieces until `settle()`.
- `scripts/battle/battle_ai.gd`: `BattleAI` plans two actions ahead over cloned `BattleSide`s and
  scores each plan by what it builds plus a forecast of the coming strikes (`BattleAI.forecast`: both
  sides' charging banners strike in turn order, with no further actions). The forecast is what makes it
  block big charges and break elites and champions early. `tests/sim/greedy_ai.gd` keeps the old
  one-action AI as a baseline for the sims.
- `scripts/battle/battle.gd`: battle view, touch input, animation and turn sequencing only. Keep rules
  out of it. It keeps its own copy of each piece (`vis`, keyed by side and piece id). After every rules
  change it animates that copy toward the rules state, then snaps to it (`_play_changes`, `_sync`).
  `BattleSide.resolve()` reports `events` (which units merged into each new formation or wall) for this.
- `scripts/battle/pixel_art.gd`: `PixelArt`, the woodcut palette, sprites and 3x5/5x7 pixel fonts.
  All are defined in code and baked into cached textures. The battle and map screens are a 180x320
  art-pixel grid drawn at 4x (720x1280): 20 px cells, 19 px pieces, 17 px troop figures.
- `scripts/audio/synth.gd`: `Synth`, every sound effect and both music loops synthesized in code (a
  Karplus-Strong pluck read at any pitch, shaped noise, tones). `scripts/audio/sound.gd`: autoload
  `Sound` (`Sound.play("hit")`, `Sound.music("battle")`). No audio files.
- `scripts/equipment.gd`: `Equipment`, what one hero wears (relics and gear, in slots that open by level,
  each taking affinity points) and the belt of potions. Made for the campaign (a hero each, a shared stash);
  the quick fight's `RunState` holds one, with a `pack`. Potions and relic powers reach the battle as
  `BattleSide.items` (`use_item`, `item_targets`); the battle's SATCHEL button (the 3rd of 4) opens them.
- `scripts/run_state.gd`: autoload `RunState`, the run in progress (map, enemies, offers, equipment, the talents taken), its save slot and
  its stage, the screen it is on as plain data (`to_dict`/`load_dict`, `save()`).
- `scripts/main.gd`: screen flow. Every screen of a run is a stage with its random picks made, saved as it
  changes (`_go`), so Continue resumes on the same screen with the same choices. `scripts/screens/`: menu
  and map screens.
- `scripts/save_game.gd`: `SaveGame`, the 3 save slots (`store_var` files under `user://saves`, written
  through a temporary file). Erasing one (the slot's menu) or all of them (the settings, from the title)
  asks twice (`main._confirm_erase`). The battle sends a checkpoint at the start of every turn and whenever the
  player may act (`Battle.checkpoint`, `BattleSide.to_dict`/`from_dict`), with a seed for the AI's ties,
  so a resumed turn plays out the same. Tapping a hero panel (map or battle) opens the pause menu; its
  "Your hero" page lists the level, passive, ability, talents and equipment (`main._hero_page`, `_equip_page`).
- `scripts/profile.gd`: `Profile`, the player across runs (`user://profile.cfg`): the name asked on first
  launch, so playtest saves show who played (the user, 2026-12-06), a random player id, and the settings
  (music and effects volume, animation speed, palette, colour-blind mode). Every save's meta carries the name and id. The settings
  page opens from the title and the pause menu. `MenuScreen.with_field` (the name, typed into an
  invisible `LineEdit`; on the web a tap opens the browser's `prompt()`, as phones don't reliably show a
  keyboard for Godot's) and `with_slider` (notched bars; `slider_off` greys one out) build these screens.
- How to play (user, 2026-12-06: a tutorial with animated examples): 9 pages from the title and the pause
  menu, and after the name on first launch (`main._how_to`). `scripts/screens/lessons.gd`: `Lessons`, each
  page's text, starting boards and finger moves (no autoloads: `test_rules` plays every lesson on the rules
  and checks it still shows what its text says, so a rules change that breaks a lesson fails the tests).
  `scripts/battle/demo_battle.gd`: a `Battle` that plays a lesson by itself, its finger pressing and
  dragging through the battle's own touch code, so a demo always looks like the real game. It saves
  nothing, skips the turn's RNG seed (`_seed_turn`), its enemy only ends its turn, and its sounds play
  quieter (`Sound.damp_db`). `MenuScreen.with_demo` renders it in a SubViewport and shows strips of it.
- The campaign (2026-12-10): an empty save slot offers it or a quick fight. `RunState.campaign` (`Campaign`,
  `scripts/campaign/campaign.gd`) holds its progress: the chapter, the step, the gold, troop-type levels and
  flags. The hero it follows (Rook) lives in RunState's usual hero fields; `campaign` is null in a quick fight.
  - A chapter is a script of steps (`Chapters`, which documents the format; Chapter 0 is `Chapter0`): title
    cards, talk scenes, "hero" steps that set the level and army by story, battles (an enemy, gold, levels,
    items given, scenes that cut in), walks through a town or the war road, drills, camps, and the end.
  - Battle events cut a scene in when the player may act: on a turn, when an enemy elite (or only a champion)
    charges, or when one is about to strike (`main._event_due`, `BattleSide.charging_soon`). One may "do"
    something after its scene: "stand" (Hadrik's, Part Two's last battle) destroys that banner
    (`Battle.stand`). A scene that does something is marked seen only once it has, so a save made under it
    plays it again. One marked "once" plays in the first of its battles where it is due, and no later one.
  - Part Three (2026-12-16): the Bannerless, an army in black that flies no banner, are the existing troops in
    the dark colours: a battle marked "dark" sets `Battle.dark` for the enemy, which draws its pieces in
    colour + `PixelArt.DARK` (the team colours sunk toward ink, figures in blackened steel; `_hue`).
  - Camps (Part Two, 2026-12-12): a "camp" step shows `main._show_war_camp`, pages of a menu where the war
    chest's gold trains a core troop type a level (up to the camp's "max_troop"), and buys potions and gear
    (prices in `Campaign`, a first draft). The battles of Part Two pay 230 gold.
  - `main._campaign_step` turns each step into a saved stage. An "advance" stage moves on.
  - Campaign battles start at full HP. A lost one retreats and is offered again, as if unfought.
  - Elites, champions and troop levels come from the story, not the hero's level (`RunState.set_army`;
    `gain_levels` leaves them alone).
  - `Chapters.check` validates a chapter in `test_rules`.
  - Towns (Part One, 2026-12-10) and the war road (Part Two, 2026-12-12, `ostry.js`: the Ostry Marches, the
    battles' sites along a road through fens, farmland and a burned village): a "walk" step shows `TownScreen` (`scripts/screens/town_screen.gd`):
    tap a place and Rook's token slides there along the streets. Maps are hand-coloured woodcut town views
    from above, ink over watercolour washes, with a token to move (user, 2026-12-12, after a bird's-eye
    ink town plan: "more like this, but with watercolors. if scrolling is needed so be it"). They are a
    pixel a design unit, so they scroll: drag to look, the view follows the token, and a pennant at the
    view's edge points to the goal. Places with a scene on the way are heard once
    (`campaign.flags["heard"]`), and Rook keeps his spot (`flags["at_<town>"]`). Node scripts in
    `tools/towns` paint each town: `wc.js` projects flat faces in 3D with a depth buffer (each thing
    turned a little toward the map's middle, a drawn view's perspective) and lays the washes; `kit.js`
    has houses, towers, walls, trees, tents, ruins, pools, hills and bridges; `hollin.js` places the landmarks and packs houses along the
    streets (`node preview.js hollin out.png [zoom] [debug] [x y w h]`). `node bake.js` writes
    `scripts/art/town_data.gd` (`TownData`, an indexed PNG; generated: don't edit).
  - Drills: a "drill" step shows `DrillBattle` (`scripts/battle/drill_battle.gd`), a `Battle` on a set board
    (`Lessons.build`) with a coach (Hadrik, or the drill's "coach": Sir Edric in Part Three) talking in beats (`Lessons.next_beat`). It saves nothing, so a resumed
    drill starts over. `test_rules` plays each drill's "solution" on the rules (`play_page`) and checks it
    reaches the last beat.
  - Talk scenes: `TalkScreen` (`setup(scene)`), people from `Chapters.PEOPLE`, several to a side. The
    portraits (`scripts/art/portraits.gd`, `Portraits`) are engraved after Urs Graf the Elder (user) at a
    pixel a design unit, with eyes and mouths that blink and talk: Rook, Hadrik and the Dark Knight (black
    plate, the visor raised over a gaunt face, a black plume; 2026-12-16). Someone not drawn yet shows an initial.
    Node scripts in `tools/portraits` paint them (`node preview.js <who> <dir>`), and `node bake.js`
    writes `scripts/art/portrait_data.gd` (generated: don't edit).

## Commands
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd    # must print ALL PASSED
godot --headless --path . -s tests/smoke_flow.gd    # a full run through the UI, with suspend/resume; SMOKE PASSED
godot --headless --path . -s tests/smoke_campaign.gd   # Chapter 0 through the UI: walks, drills, suspends, a retreat, cut-ins; CAMPAIGN SMOKE PASSED
godot --headless --path . -s tests/sim/run_sims.gd -- 180 A,D   # AI-vs-AI balance sims
godot --headless --path . -s tests/sim/run_sims.gd -- 90 VS,SV 30 weight=2   # BattleAI vs the greedy AI
godot --headless --path . -s tests/sim/run_sims.gd -- 90 D,NOAB L lv=5   # at hero level 5, hero HP by level
godot --headless --path . -s tests/sim/run_runs.gd -- 10 100   # whole quick-fight runs, AI vs AI
```
The sims are single-threaded: run several Godot processes at once for sweeps (the machine has many cores).
Run the tests after changing rules or screens (the smoke tests share their save folder: one at a time). Run the sims for balance changes; the game's rule is
"D". `tests/sim/rule_variants.gd` subclasses `BattleSide` (overriding `chains`/`_make_formation`) for
the old rules A-C.

## GDScript gotchas seen in this project
- `var x := some_dict["k"]` fails to parse ("cannot infer type"): use `var x: Type = ...`.
- Autoloads (`RunState`, `Sound`) are not available when `-s` test scripts compile, so test scripts
  must not name classes whose scripts reference them (MapScreen, MenuScreen) directly.
  `GameData` and `Synth` are `class_name` static classes for this reason.
- The web export is single-threaded, so audio uses Web Audio "sample" playback: stick to
  `AudioStreamWAV`/`AudioStreamPlayer` (no `AudioStreamGenerator`, no bus effects).

## Deploy
Pushing to `main` runs `.github/workflows/web.yml`. It tests, exports Web and force-pushes the
build to the `web-build` branch, which the static host (Vercel) serves. (Cloudflare Pages is not an option: 25 MB file cap vs ~35 MB index.wasm.) Add `?seed=N` to the URL
to reproduce a run.

## Status & next steps (handoff, 2026-12-04)
**Where things stand:** a playable prototype covering battle rules, AI, 3 heroes (Ilsa/Vesk/Oro),
a branching run map, rewards/relics, tests, and a CI web build that passes. The repo was renamed
from `ashen-banners` (the working title was "Ashen Banners"). Development moved from a cloud
session to the Claude Code VS Code extension on Windows (PowerShell; no `claude` terminal command
is installed).

**Decisions already made (don't re-open without asking):**
- The battle system starts from the Clash of Heroes style of column matching, but all names, units
  and art stay original.
- **Direction (2026-12-04): a campaign adventure, not a pure roguelite.** DESIGN.md v0.3 records the
  user's answers. The headlines:
  - a painted road map with days;
  - recruitable heroes with levels, talents, relics and durability items;
  - a shared barracks, with troops tired between missions;
  - parallel missions with AI auto-resolve;
  - no game over and no permadeath of loved characters outside story beats;
  - 3 save slots with suspend at any time;
  - today's run kept as a quick fight;
  - roguelike dungeons later.

  DESIGN.md section 8 lists what is still open.
- Linking = same colour + same timer: they strike on the same turn. A pair gets +25% each, and each
  further banner a little more (+10%). The user defined this; fusion (stacking in one column) is not
  the link.
- Fusion (user, 2026-12-05: rare but satisfying): a new banner right behind a charging banner of the same
  colour and size fuses into it (core into core, elite into elite, champion into champion in the same
  columns; user, 2026-12-05); the front keeps its timer, troop and skill. Power (user, 2026-12-06, "for
  now"): the front gains the new banner's power, but not its skill. A growing elite or champion adds what
  the new one grows to (`BattleSide._fuse`, `_fuse_gain`). Doubling the front banner, the rule before,
  is a sim variant (FDBL). Fusion is too rare between AIs (once in 5 battles) for the sims to tell the
  two apart.
- No rock-paper-scissors between unit types (there will be many types); give them special abilities.
  A first draft of one skill per troop is in (2026-12-05; the user kept it "for now", 2026-12-06; `GameData.SKILLS`,
  `BattleSide.hit_rate`). Each army should have one fast, one hard-hitting and one special core unit, as
  in CoH (user; `"role"` in `GameData.UNITS`). Ilsa's heavy unit is the Man-at-arms (Poleaxe), which
  replaced her Spearmen (user agreed, 2026-12-05); the user thinks the Brute may still be too strong.
- **Every power must work at every level** (user, 2026-12-05, after Shield wall's flat +2 doubled a
  level-1 wall): a share or multiplier, something that grows with level, or a rule (like flying over
  walls). This covers unit skills, hero abilities, passives and relics: content uses shares, not flat
  numbers (the flat `wall_hp` and `power_plus` mods are left for the sims).
- Mobile-first portrait with touch only; a desktop/landscape port maybe later.
- Formation rule "D" (2026-12-03, chosen after AI-vs-AI sims of four rules). Colour alone decides the
  match, and the formation fights as one troop type:
  - 3 of a type = empowered (+50%, gold-trimmed banner);
  - 2 of a type = standard (the majority type);
  - 3 different = militia.

  **A unit's ATK stat is its formation's power, with no hidden multiplier** (the user found a "x3"
  confusing). **Numbers start small and grow with troop upgrades** (user, 2026-12-04): a Spearman hits
  for 3, a Brute for 5. Hero HP grows with level (`GameData.HERO_HP`; user, 2026-12-07: the sims' curve
  of 12 to 48 was "way too low"): 20 at level 1, 40 when the elites join at level 3, 50 with the champion
  at 4, 100 at level 10, times the hero's `hp_scale`. Prefer flat +1 bonuses (small percentages round
  away), but they must grow with level (see above).
  The user wants unit types to matter enough that players rotate troops when a type is used up.
- Charge times are mostly 2–3, a few 4; Archers 1 (user's rule, for core troops). Elites and champions
  charge like Clash of Heroes: elites mostly 4 (a few 2–3), champions 4–6 (user, 2026-12-04).
- Elites and champions start charging at 50% of their power and grow evenly to full by the time they
  strike, so bonking them early pays (user, 2026-12-04; `BattleSide._start_ramp`, `ramp_at`). Their
  power is also their toughness while charging, as for every banner.
- Any idle piece that is hit is destroyed (an idle champion too): its toughness is only what it takes
  from the attacking banner (user, 2026-12-05; `BattleSide._charge`, `is_idle`). Walls and charging
  banners only lose what a weaker hit deals.
- Clash of Heroes is the balance reference. Its listed attack is the damage the formation does (no x3,
  user). Elites unlock there when cores are about level 2–3 and champions at 3–4, and champions always
  hit very hard (user). Level-1 stats of every CoH unit are in the user's `COH Faq.txt` (untracked; never
  commit it). Keep the CoH ratios (elites about 3x a core formation, champions about 9x) and let hero
  HP jump when elites join (user, 2026-12-05). Hero level cap 10; maybe 15+ in the final campaign.
- Champions are meant to be really strong when they hit. Their long charge is the counterplay: walls,
  elites or champions (later with defensive abilities) in front of them, and sniping their power with
  fast units while they charge (user, 2026-12-05). The AI should learn to do this.
- Hero abilities should be really powerful, as in CoH (the user's screenshots, DESIGN.md Levels), but
  each goes off according to its power: an ability needs `cost` times its level's hero HP, times `GameData.METER_SCALE` (2: the user, 2026-12-09,
  "slower to charge all around"; the shares that fill it were halved with it), in meter
  (`GameData.ABILITIES`, `meter_max`), which damage dealt fills, so stronger ones wait longer and every
  ability comes round about as often at every level (user, 2026-12-07). No ability may leave you
  defenceless (walls charging away and spent, "Advance", is kept for a later hero) or be purely
  defensive (walls rising everywhere, "Ramparts", was turned down); mix attack and defence. Ilsa's is
  Shield Bash "for now" (each wall strikes the first enemy piece in its column for its strength, and
  stands), Vesk's Firestorm (5 bolts on random columns that hold pieces), Oro's Turning Tide (charging
  banners advance 2 turns). The sims price them: each ability is given to every player hero in turn
  (`run_sims.gd` AB_*, against NOAB at `lv=1,3,5`) and should win about as much more as Shield Bash. A
  share of the hero's HP dealt straight to the hero is too strong at any cost (Firestorm's bolts on empty
  columns won about 90% even at 5 bolts of 5%), so Firestorm never hits the hero. The Mystic's Lore fills an eighth of the meter (half was too strong with big abilities; a quarter until the meters doubled). The
  AI holds its ability until it does something (`BattleSide.ability_useful`).
- Quick-fight levels (user agreed, 2026-12-07): the hero starts each run at level 1 and gains a level
  for a won battle, 2 for an elite (`RunState.gain_levels`, the "Level N!" screen). Elites join at 3,
  the champion at 4, and troops train with the hero (`GameData.troop_level`). Enemies' levels grow
  with the layer (`RunState.enemy_for`). The campaign will train troops its own way.
- Enemies in the quick fight (user, 2026-12-09): ordinary battles are against an army with no leader (no
  passive or ability; `GameData.ARMY_DATA`, `ArmyDef`, each with one enemy hero's troops); only elite
  places and the keep have enemy heroes. No enemy army is smaller than the player's starting 21 (12 ran
  out of troops after a few walls): `RunState.ENEMY_SIZE`, plus one a layer.
- Talents (user, 2026-12-08: random offers, "but in the end in the campaign there will be less random
  stuff"): each level gained offers 2 at random from the hero's own pool of 8 (`GameData.TALENT_DATA`,
  `RunState.talent_offers`), saved in the stage. Their mods add to the hero's and relics'. A mix of numbers
  and rules (Mending Crews is an Effect; Burning Ranks makes `delete()` report `burns`, which the view
  and the sims apply with `burn_columns`). The sims price each one: `run_sims.gd -- 360 T_<id> L lv=5`
  plays only its hero's battles; compare with `D` at `lv=5,hero=<hero>`, by the "HP margin" line too.
- Bonus actions: a combo (extra matches from one move) and every cascade (a match set off by a gap or
  slide: after a dismiss, after a formation sorts forward, after your own formation charges away).
  Pieces the enemy breaks leave gaps that only close when the struck side's turn starts (user's rule);
  the matches this sets off are that side's cascades ("hole" pieces, `BattleSide.knock_out()`, `settle()`).
- A column and a row at once (user, 2026-12-09): the shared unit goes into the banner and also leaves a
  wall with no soldier in its column (`members` empty, so the troop count doesn't change), in front of
  the banner if the column has room; the rest of the row become walls as usual (`BattleSide._find_matches`).
- Walls: strength 2 at hero level 1, 6–7 at level 10, the max level in CoH (user, 2026-12-04;
  `GameData.wall_hp`). Walls can be dismissed like units (user).
- Walls merge with the wall in front, up to double strength; the merged-in soldier returns to the
  reserve (keeping it locked in the wall made armies vanish into walls and stalled battles).
- Elites (1x2): two units of the elite's colour right behind it make it charge; they join it and the
  charging elite stays 2 rows tall. Elites and champions are never empowered (user, 2026-12-05; the
  family bonus made a one-family army empower them almost every time), so the families (Footmen,
  Riders, Old Ways) have no effect in battle for now. The three elites are a first draft.
- Champions (2x2, first draft, not yet confirmed by the user): 2 units of its colour right behind each
  half (any 4 of its colour) make it charge down both columns with one pool of power. The sims showed "only 4 of its family" charges about 4x less often (the user
  expected it to feel bad). Sorting is walls > charging banners > idle pieces, champions included (user,
  2026-12-05): walls sort in front of a champion, charging banners in front of an idle one, and a charging
  champion in front of idle pieces (it stopped behind one in the user's game, 2026-12-06), when both
  its columns have room (`BattleSide._sort_board`, `_pass_wide`; the other column keeps empty rows in
  front of it). Walls merge wherever two stand together. Reinforce puts it as far forward as it fits.
- Core slots (user, 2026-12-05): an army has 3 core slots, one troop type each, and every slot gives
  the same number of units (`GameData.SLOTS`, `SLOT_SIZE`, `army_list`). A troop in 2 slots gets a
  smaller empowered bonus (half, a first guess), in all 3 none (`EMPOWERED_BY_SLOTS`,
  `BattleSide.slots`). Enemies use equal slots too. The quick fight's rewards are a Muster (+N in every
  slot) or retraining one slot (`RunState.muster`, `retrain`; the user: keep it for now, 2026-12-05).
- Quick-fight map (user, 2026-12-05): no road joins two places of the same kind, and a path has at most
  2 battles in a row (`RunState._assign_types`, `MAX_BATTLES`).
- Hero passives (user, 2026-12-05, after the sims): Ilsa's walls hit the striking hero back for 50% of
  the damage they take (`wall_thorns`), instead of walls +1; Vesk's formations hit 20% harder, not 25%;
  Oro reinforces free (`free_reinforce` 1; every other turn from 2026-12-05 until the hero update, when
  he won half his quick-fight runs to Ilsa's 90%; every turn again, 75%, user 2026-12-07), and each
  strike adds a twentieth of his meter (`meter_gain`, a share since 2026-12-07; a fifth didn't help him;
  a tenth until the meters doubled, 2026-12-09).
- Dismiss = drag a unit or wall onto the enemy's side (or the left button while a unit is selected).
  Relics never wear out; only gear has durability.
- **The campaign is the main game; the quick fight is an endgame extension** (user, 2026-12-10). Design
  systems for the campaign first and let the quick fight use them.
- **Chapter 0, the tutorial, comes next** (user, 2026-12-10; DESIGN.md, Campaign, Chapter 0). It follows
  Rook (the hero throughout) in three parts:
  1. Training in his town at level 1, with Hadrik as his teacher: a tap-to-walk town map, drills, then a
     spar.
  2. The middle of a war at levels 3-5: a war map, elites, items, and troop-type levels bought with
     battle gold. Hadrik throws himself in front of a huge charge in the final battle, and Rook comes home
     to his wife and child.
  3. Two winnable fights at level 7 against an unknown army of existing troops in a dark palette,
     teaching champions. Then the Dark Knight (the only new art) kills Rook in a scene.

  Rook's child, grown up, is Chapter 1's player character. Troop promotions come later in the campaign.
- Equipment (user, 2026-12-10; DESIGN.md, Heroes, Equipment): slots open by level and every worn item
  takes affinity points, to balance strong ones. All six potions are in to try; Firepot and Smoke Pot are
  marked possibly problematic; Mason's Lime stops at the wall merge cap (going past it by less is the
  other way to try). The five relic powers are fine; the user will judge the gear in play. A fourth
  battle button, SATCHEL, opens them; items cost no action.
- Art direction: "Woodcut" pixel art, meaning ink lines over colour washes, hatching and paper boards,
  in the spirit of 15th-century woodcuts. The team colours are the "Deep pigments" palette by default
  (players can pick another, see Palettes below).
  - Sources must be original, expired-copyright or free (CC0) assets.
  - Animation pace is "Balanced". All timings are base values times `anim_speed`, which the settings
    page sets (Slow, Calm, Balanced, Quick, Fast: x0.6 to x1.7).
  - Tapping during an animation finishes it.
  - Pixel density "B" for everything (user, 2026-12-05): troops are 17 px figures (elites 17x37,
    champions 37x37) on a 180x320 grid at 4x. It was 13 px at 5x; 25 px (3x) was the other candidate.
  - The Brute is the bear-pelt berserker (user, 2026-12-05). Installed 2026-12-06 (user's picks):
    - Warden: "C gold tower" from round 7. He wears a kettle hat shading his face, carries a halberd,
      and has a shield of his colour with a gold tower.
    - Wodewose: from round 7. The round 6 top half (from the woodcut one) on the old sturdy legs,
      with a solid gold belt.
    - Castellan: the "Black King" from round 7, which the user called "amazing". He has a crowned helm
      with burning gold eyes, an ermine collar, a black mantle edged with gold, and a greatsword planted.
    - Destrier: a black warhorse rearing, from round 6 ("the big winner").
    - Knight: "B", unchanged (user: "looks cool as is"). A winged great helm and a greatsword held
      point down; the user rejected wider blades.

    - Ettin: the round 7 "Swing", refined to "A grin". Two pale, scowling ogre heads (one bald, one with
      dark hair and beard) bare their teeth on a barrel body with a gold belt, and the studded club is
      swung flat overhead in an arc. The heads were made smaller and the body bigger at the user's request.

    `install7.js` in `.previews/drafts/round7` installs figures from `round7_figures.txt`.

    Figures the user liked but hasn't placed, and the replaced ones, are kept in
    `scripts/battle/spare_art.gd`:
    - the first Brute and a maul Brute;
    - an antlered Wodewose meant for a future elite;
    - the first Warden, Wodewose, Knight, Castellan, Destrier and Ettin;
    - the second-generation figures: `warden_heater`, `wodewose_raging`, `castellan_b`, `ettin_studded` and
      `destrier_gallop`.

    Don't give units oddly spread legs.
  - Pixel density stays as it is (user, 2026-12-06): elites and champions redrawn at double density
    (34x74, 74x74) as woodcuts "didn't work" (`.previews/round5_*`), though the user loved the woodcut
    Wodewose (both arms raised, the club held overhead, a gold leaf wreath and leaf skirt, fur tufts).
    The user's verdict on round 6 (`.previews/round6_*`, 2026-12-06):
    - The rearing Destrier won and is installed.
    - Knight B stays as it is; the new Knight poses (salute, sword at the shoulder, diagonal guard) were busier.
    - The round 6 Wodewose is liked, but on the old sturdier legs and with a belt that isn't see-through.
    - The kettle-hat Warden is liked; the user asked for variations.
    - The round 6 Castellan (rally) and Ettin (close-up) were too close to what came before; the user
      wants the coolest, boldest take.
    Round 7 (2026-12-06) is in `.previews/round7_*` (rows in `round7_figures.txt`, drafts in
    `.previews/drafts/round7`).
    - Picked: the Wodewose, Warden C and the Black King.
    - Not picked, but kept in the rows file: Wardens A, B and D, the Castellan Strike and Crowned Helm,
      and the Ettin Roar.
  - Colour-blind mode (user, 2026-12-06): a settings slider (Off, Deuteranopia, Protanopia, Tritanopia)
    that switches to the team colours best told apart by that type, with heraldic hatching on tiles and
    banners as well (crimson vertical, azure horizontal, verdant diagonal; `PixelArt.COLORBLIND`,
    `set_colors`, `Profile.colorblind`). The colours were searched for the largest smallest CIEDE2000
    difference under simulation (Machado 2009): today's colours score 6/17/11, the modes 33/40/40.
    Sigils and pips on tiles were drafts the user passed over.
  - Palettes (user, 2026-12-06: players choose their palette while colour-blind mode is off): a settings
    slider with Deep pigments, Chronicle, Illuminated, Earth, Royal and Autumn (`PixelArt.PALETTES`,
    `Profile.palette`). It greys out while a colour-blind mode is on, as a mode brings its own colours.
    Chronicle is from the art-direction mock-up; the others were tuned for normal vision (smallest
    CIEDE2000 difference 42-51, today's 40), apart from the gold trim and the boards. Saffron and Faded,
    the mock-up's other two, were left out: saffron is the gold trim's colour and Faded sinks into the
    paper. The map's places follow the palette; its woods and the keep keep their own colours. The
    settings page shows a strip of troops in the current colours (`MenuScreen` art "tiles").
- Web testing goes through the `web-build` branch served by Vercel (Hobby plan = non-commercial).
  Cloudflare Pages is ruled out (file size cap).

**Next steps (milestones in DESIGN.md section 7):**
1. M1 battle depth.
   - Done: woodcut art and animation, rule D, charge times of 2–4, linked charges, damage/HP scale,
     basic audio, elites (1x2) with a first draft of families, champions (2x2), the AI that plans two
     actions ahead with a strike forecast, fusion, a first draft of unit skills (one per troop).
   - The user kept the first-draft skills and fusion adding the new banner's power "for now"
     (2026-12-06). The balance pass (the Brute; Archers in several slots) waits
     until after the hero update (user, 2026-12-06).
2. M2 foundations (done 2026-12-06):
   - 3 save slots with suspend at any moment (mid-battle too); each slot holds a quick-fight run until
     the campaign exists (user, 2026-12-06). Done;
   - a settings page (volumes, animation speed, palette, colour-blind mode and the player's name). Done;
   - effect hooks. Done (the sims play out the same as before);
   - typed content definitions (`UnitDef`, `HeroDef`, `ItemDef`) as GDScript classes in code, not
     `.tres` files (user, 2026-12-06). Done.
3. **M3 heroes (from 2026-12-07); next, M4 Chapter 0** (the tutorial, above), then the Chapter 1 slice. Slice 1 is done: quick-fight
   levels from 1, the hero HP curve, ability costs by power with Shield Bash, Firestorm on pieces only,
   Turning Tide at 0.35, Lore at a quarter, Oro's free reinforce every turn again, and the "Level N!"
   screen. Whole runs (`run_runs.gd`, 40 a hero): Ilsa wins 90%, Vesk 68%, Oro 75%; most lost runs fall
   at the Grey Emperor or an elite, and heroes arrive at nearly full HP, so ordinary battles barely hurt.
   Open: battles at level 10 run about 35 rounds against 20 at levels 1-5 (hero HP keeps growing after
   troops stop at level 5; the campaign's concern); elites no longer add "(Elite)" to the name, which the panel cut at 17 letters.
   Slice 2 (2026-12-08): talents, 8 a hero, 2 random offers a level (DESIGN.md, Heroes, has the list
   and the sims). The AI now saves Turning Tide for two banners at once or an elite or champion
   (`BattleSide.tide_hold`, sims `tidehold=N`; it fired at every chance, about 8 times a battle). Oro's
   four meter talents, which added nothing (his meter is rarely short), became Ebb Tide, Slack Water,
   Breakwater and Quick Rein (2026-12-09; with Ebb Tide the AI also uses the Tide to hold back a charging
   elite or champion, `ability_useful(foe)`). Every meter is now twice as big (`METER_SCALE`). The AI holds
   Shield Bash until its hits are worth 3 of its level's walls (`BattleSide.bash_hold`, `bash_worth`;
   sims `bashhold=N`, 0 the old "any two walls"), about 3 points of HP margin at levels 1-5. Open: Drilled
   Shields and Battering Line are still Ilsa's weakest; Vesk's whole runs fall mostly at the Grey Emperor,
   whose Tide the hold also times better.
