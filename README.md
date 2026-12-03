# Records of the Grey Kingdoms (prototype)

A Godot 4.3 prototype: column-matching tactical battles inside a roguelite campaign.
Built **mobile-first, portrait** (720x1280 design size, touch controls).
See [DESIGN.md](DESIGN.md) for the vision and roadmap.

## Run it
- **Editor:** open `project.godot` in Godot 4.3+ and press F5. The desktop window opens at
  phone proportions (450x800). All visuals are drawn in code, so no assets are needed.
- **Phone:** every push to `main` builds the web version (see "Web builds" below).
  Add `?seed=1234` to the URL to replay the exact same run.

## How to play
- **Tap** one of your units to select it.
- If it's the back unit of its column, **tap another column** (or **drag** it there) to move it.
- With a unit selected, the left button becomes **Dismiss**.
- **3 same colour vertically** → a charging attack. It strikes when its timer (T) reaches 0.
  It fights as the type most of its units share: 3 of a type are empowered (gold trim), 2 of a type
  fight as that type, and 3 different types fight as militia.
- **3+ same colour horizontally** → walls.
- More than one match from a single action gives bonus actions.
- Fill your meter by dealing damage, then use your hero's ability.

## Tests
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd   # rules + 30 AI-vs-AI battles
godot --headless --path . -s tests/smoke_flow.gd   # plays a whole run through the UI
godot --headless --path . -s tests/sim/run_sims.gd -- 180 A,D   # balance sims (battles per rule, rules)
```

## Web builds
`.github/workflows/web.yml` runs the tests, exports the **Web** preset (single-threaded, so no
special server headers are needed and it works on iOS Safari) and force-pushes the result to the
`web-build` branch. Point any static host at that branch, with no build command:

- **Vercel:** Add New → Project → import this repo → Framework preset **Other**, leave the build
  command empty, output directory `.`; then in Settings → Git set the **Production Branch** to
  `web-build`. The `vercel.json` on `main` stops Vercel from trying to deploy `main` itself.
- **Netlify** works the same way (branch `web-build`, no build command, publish directory `.`).
  Not Cloudflare Pages: it caps single files at 25 MB, and Godot's `index.wasm` is ~35 MB.

To build locally instead: Project → Export → Web → Export Project into `build/web/`, then serve
that folder with any static server (for example `python3 -m http.server -d build/web`).
