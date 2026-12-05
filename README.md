# Records of the Grey Kingdoms (prototype)

A Godot 4.3 prototype: column-matching tactical battles, growing into a world-map campaign
(the current build plays a short roguelite run).
Built **mobile-first, portrait** (720x1280 design size, touch controls).
See [DESIGN.md](DESIGN.md) for the vision and roadmap.

## Run it
- **Editor:** open `project.godot` in Godot 4.3+ and press F5. The desktop window opens at
  phone proportions (450x800). All visuals and sounds are made in code, so no assets are needed.
- **Phone:** every push to `main` builds the web version (see "Web builds" below).
  Add `?seed=1234` to the URL to replay the exact same run.

## How to play
- Your army has 3 troop slots of 7 units each, plus 2 elites and a champion. Victories **muster** one
  more unit in every slot, or **retrain** a slot as a new troop.
- **Tap** one of your units to select it.
- If it's the back unit of its column, **tap another column** (or **drag** it there) to move it. While
  you drag, the unit floats just above your thumb and a dotted square shows where it will land.
- **Drag** any unit or wall onto the enemy's side to **dismiss** it (or select it and press **Dismiss**).
- On its turn the enemy shows each move first: the piece it picks lifts in a frame, and where it will
  land lights up.
- Your remaining actions are the gold pips under **End turn**.
- **3 same colour vertically** → a charging attack. It strikes when its timer (T) reaches 0.
  It fights as the type most of its units share: 3 of a type are empowered (gold trim), 2 of a type
  fight as that type, and 3 different types fight as militia.
- A charge loses power for every enemy piece in its path, as much as the piece's toughness; what is
  left hits the hero. Any idle piece it reaches falls, even a strong one (it just stops the charge).
- Banners of the same colour with the same timer strike together as a **linked charge** (gold chain
  icon) and hit harder.
- **3+ same colour horizontally** → walls.
- Walls right behind walls merge into a stronger wall (up to double).
- Each column sorts walls first, then charging banners, then idle pieces. A champion moves back for
  them only when both its columns have room.
- Build a new banner right behind a charging banner of the same colour and they **fuse**: the front
  banner keeps its timer and doubles its power (a gold band). An elite fuses into an elite, and a
  champion into a champion standing in the same two columns.
- Every troop has a **skill** (Spearmen hit charging banners twice as hard, Archers fly over walls,
  and so on). Tap any piece, yours or the enemy's, to read it in the strip between the boards.
- More than one match from a single action gives bonus actions, and so does every match set off by a
  gap or a slide (a cascade).
- Pieces the enemy breaks leave holes. They close when your turn starts, and any match that makes is
  a cascade too.
- **Elites** stand 2 rows tall. Put 2 units of the elite's colour right behind it and it charges
  (pointed banner).
- **Champions** stand 2 columns wide and 2 rows tall. Put 2 units of its colour right behind each half
  (4 in all) and it charges down both columns at once.
- Elites and champions start charging at half power and grow each turn until they strike: break them
  early.
- Fill your meter by dealing damage, then use your hero's ability.

## Tests
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd   # rules + 16 AI-vs-AI battles
godot --headless --path . -s tests/smoke_flow.gd   # plays a whole run through the UI
godot --headless --path . -s tests/sim/run_sims.gd -- 180 A,D 13   # balance sims (battles per rule, rules, hero HP)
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
