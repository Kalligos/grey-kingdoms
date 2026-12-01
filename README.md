# Ashen Banners (prototype)

A Godot 4.3 prototype: column-matching tactical battles inside a roguelite campaign map.
See [DESIGN.md](DESIGN.md) for the full vision and roadmap.

## Run it
Open `project.godot` in Godot 4.3+ and press F5. All visuals are drawn in code, so no assets are needed.

## How to play
- **Left-click** a column to pick up its back unit, then left-click another column to drop it there.
- **Right-click** an idle unit to dismiss it.
- **3 same colour vertically** → a charging attack. It strikes when its timer (T) reaches 0.
- **3+ same colour horizontally** → walls.
- More than one match from a single action gives bonus actions.
- Fill your meter by dealing damage, then use your hero's ability.

## Tests
```
godot --headless --path . --import
godot --headless --path . -s tests/test_rules.gd   # rules + 30 AI-vs-AI battles
godot --headless --path . -s tests/smoke_flow.gd   # plays a whole run through the UI
```
