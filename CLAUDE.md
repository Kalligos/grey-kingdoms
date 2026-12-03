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
- `scripts/game_data.gd`: `GameData`, all static content (units, heroes, abilities, relics, enemies).
- `scripts/battle/battle_side.gd`: `BattleSide`, the pure battle rules. No nodes; cloneable for the AI.
- `scripts/battle/battle_ai.gd`: greedy AI over cloned `BattleSide`s.
- `scripts/battle/battle.gd`: battle view, touch input, animation and turn sequencing only. Keep rules
  out of it. It keeps its own copy of each piece (`vis`, keyed by side and piece id). After every rules
  change it animates that copy toward the rules state, then snaps to it (`_play_changes`, `_sync`).
  `BattleSide.resolve()` reports `events` (which units merged into each new formation or wall) for this.
- `scripts/battle/pixel_art.gd`: `PixelArt`, the woodcut palette, sprites and 3x5/5x7 pixel fonts.
  All are defined in code and baked into cached textures. The battle screen is a 144x256 art-pixel grid
  drawn at 5x (720x1280).
- `scripts/run_state.gd`: autoload `RunState`, the run persistence, map and enemy generation.
- `scripts/main.gd`: screen flow. `scripts/screens/`: menu and map screens.

## Commands
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd    # must print ALL PASSED
godot --headless --path . -s tests/smoke_flow.gd    # plays a full run through the UI
godot --headless --path . -s tests/sim/run_sims.gd -- 180 A,D   # AI-vs-AI balance sims
```
Run both tests after changing rules or screens. Run the sims for balance changes; the game's rule is
"D". `tests/sim/rule_variants.gd` subclasses `BattleSide` (overriding `chains`/`_make_formation`) for
the old rules A-C.

## GDScript gotchas seen in this project
- `var x := some_dict["k"]` fails to parse ("cannot infer type"): use `var x: Type = ...`.
- Autoloads (`RunState`) are not available when `-s` test scripts compile, so test scripts must not
  name classes whose scripts reference `RunState` (MapScreen, MenuScreen) directly.
  `GameData` is a `class_name` static class for this reason.

## Deploy
Pushing to `main` runs `.github/workflows/web.yml`. It tests, exports Web and force-pushes the
build to the `web-build` branch, which the static host (Vercel) serves. (Cloudflare Pages is not an option: 25 MB file cap vs ~35 MB index.wasm.) Add `?seed=N` to the URL
to reproduce a run.

## Status & next steps (handoff, 2026-12-03)
**Where things stand:** a playable prototype covering battle rules, AI, 3 heroes (Ilsa/Vesk/Oro),
a branching run map, rewards/relics, tests, and a CI web build that passes. The repo was renamed
from `ashen-banners` (the working title was "Ashen Banners"). Development moved from a cloud
session to the Claude Code VS Code extension on Windows (PowerShell; no `claude` terminal command
is installed).

**Decisions already made (don't re-open without asking):**
- The battle system starts from the Clash of Heroes style of column matching, but all names, units
  and art stay original.
- **Direction change (2026-12-03):** not a pure roguelite. The user wants a big adventure across a
  world map, with hero level-ups, item drops, heroes recruited during the campaign, and heroes switched
  per mission or sent on parallel missions. Roguelike runs become side content (quests/dungeons) later.
  Details are still being decided, and DESIGN.md sections 3-4 still describe the old roguelite plan.
- Mobile-first portrait with touch only; a desktop/landscape port maybe later.
- Formation rule "D" (2026-12-03, chosen after AI-vs-AI sims of four rules). Colour alone decides the
  match, and the formation fights as one troop type:
  - 3 of a type = empowered (+25%, gold-trimmed banner);
  - 2 of a type = standard (the majority type);
  - 3 different = militia.

  The user wants unit types to matter enough that players rotate troops when a type is used up.
- Art direction: "Woodcut" pixel art, meaning ink lines over colour washes, hatching and paper boards,
  in the spirit of 15th-century woodcuts. The team colours are the "Deep pigments" palette.
  - Sources must be original, expired-copyright or free (CC0) assets.
  - Animation pace is "Balanced". All timings are base values times `anim_speed`, so a settings
    slider can scale them later.
  - Tapping during an animation finishes it.
  - Planned for a settings page and not built yet: alternate palettes and a colour-blind mode with
    team marks on tiles. Crimson and verdant are hard to tell apart under deuteranopia.
- Web testing goes through the `web-build` branch served by Vercel (Hobby plan = non-commercial).
  Cloudflare Pages is ruled out (file size cap).

**Next steps:**
1. Connect Vercel: import the repo, framework "Other", no build command, output `.`, Production
   Branch `web-build`. Then playtest on a phone.
2. Battle feel (milestone M1).
   - Done: woodcut art, animated moves, matches, charges with hit-stops, damage numbers and
     screen shake.
   - Still to do: formations fusing into stronger attacks ("linking") and elite 1x2 units.
3. Then the hex world map (M3) and hero doctrines (M2).
4. Balance pass: in AI-vs-AI sims the player heroes' side won 20 of 30.
