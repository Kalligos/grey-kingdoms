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
- `scripts/battle/battle.gd`: battle view, touch input and turn sequencing only. Keep rules out of it.
- `scripts/run_state.gd`: autoload `RunState`, the run persistence, map and enemy generation.
- `scripts/main.gd`: screen flow. `scripts/screens/`: menu and map screens.

## Commands
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd    # must print ALL PASSED
godot --headless --path . -s tests/smoke_flow.gd    # plays a full run through the UI
```
Run both tests after changing rules or screens.

## GDScript gotchas seen in this project
- `var x := some_dict["k"]` fails to parse ("cannot infer type"): use `var x: Type = ...`.
- Autoloads (`RunState`) are not available when `-s` test scripts compile, so test scripts must not
  name classes whose scripts reference `RunState` (MapScreen, MenuScreen) directly.
  `GameData` is a `class_name` static class for this reason.

## Deploy
Pushing to `main` runs `.github/workflows/web.yml`. It tests, exports Web and force-pushes the
build to the `web-build` branch, which the static host (Vercel) serves. (Cloudflare Pages is not an option: 25 MB file cap vs ~35 MB index.wasm.) Add `?seed=N` to the URL
to reproduce a run.
