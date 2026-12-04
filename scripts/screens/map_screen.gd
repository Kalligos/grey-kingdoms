class_name MapScreen
extends Node2D
## Branching route, drawn bottom (start) to top (boss) for portrait screens. This is the placeholder for the bigger world-map campaign.

signal node_selected(p: Vector2i)

const TYPE_INFO := {
	"battle": {"label": "Battle", "glyph": "X", "color": Color(0.75, 0.35, 0.3)},
	"elite": {"label": "Elite", "glyph": "!", "color": Color(0.9, 0.55, 0.15)},
	"recruit": {"label": "Recruit", "glyph": "+", "color": Color(0.35, 0.65, 0.9)},
	"rest": {"label": "Camp", "glyph": "~", "color": Color(0.4, 0.75, 0.4)},
	"shrine": {"label": "Shrine", "glyph": "?", "color": Color(0.65, 0.45, 0.85)},
	"boss": {"label": "BOSS", "glyph": "K", "color": Color(0.9, 0.2, 0.2)},
}

var font: Font
var t := 0.0


func _ready() -> void:
	font = ThemeDB.fallback_font
	get_viewport().size_changed.connect(_center)
	_center()


func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - 720) / 2.0), maxf(0.0, (vp.y - 1280) / 2.0))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _node_at(get_local_mouse_position())
		if p.x >= 0 and RunState.reachable().has(p):
			Sound.play("tap", 0.8)
			node_selected.emit(p)


func _node_at(m: Vector2) -> Vector2i:
	for l in RunState.map.size():
		for i in RunState.map[l].size():
			if m.distance_to(RunState.map[l][i]["pos"]) < 46:
				return Vector2i(l, i)
	return Vector2i(-1, -1)


func _draw() -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), Color(0.1, 0.09, 0.08))
	var h := RunState.hero
	draw_string(font, Vector2(30, 44), "%s %s" % [h["name"], h["title"]], HORIZONTAL_ALIGNMENT_LEFT, 660, 28, Color(0.95, 0.85, 0.65))
	draw_string(font, Vector2(30, 78), "HP %d / %d     Army %d / %d" % [RunState.hp, RunState.max_hp, RunState.army_size(), RunState.ARMY_CAP], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var army_text := ""
	for uid in RunState.army:
		army_text += "%s x%d   " % [GameData.UNITS[uid]["name"], RunState.army[uid]]
	draw_string(font, Vector2(30, 106), army_text, HORIZONTAL_ALIGNMENT_LEFT, 660, 16, Color(1, 1, 1, 0.7))
	var relic_names: Array = RunState.relics.map(func(r): return GameData.RELICS[r]["name"])
	draw_string(font, Vector2(30, 132), "Relics: " + (", ".join(relic_names) if relic_names.size() > 0 else "none"), HORIZONTAL_ALIGNMENT_LEFT, 660, 16, Color(0.8, 0.7, 1, 0.8))

	var reach := RunState.reachable()
	for l in RunState.map.size() - 1:
		for i in RunState.map[l].size():
			var n: Dictionary = RunState.map[l][i]
			for j in n["links"]:
				var on_path := Vector2i(l, i) == RunState.pos and reach.has(Vector2i(l + 1, j))
				draw_line(n["pos"], RunState.map[l + 1][j]["pos"], Color(1, 1, 1, 0.45 if on_path else 0.12), 3.0 if on_path else 2.0)

	var hover := _node_at(get_local_mouse_position())
	for l in RunState.map.size():
		for i in RunState.map[l].size():
			var p := Vector2i(l, i)
			var n: Dictionary = RunState.map[l][i]
			var info: Dictionary = TYPE_INFO[n["type"]]
			var passed := l <= RunState.pos.x
			var col: Color = info["color"]
			if passed and p != RunState.pos:
				col = col.darkened(0.6)
			var r := 38.0 if n["type"] == "boss" else 30.0
			if reach.has(p):
				draw_circle(n["pos"], r + 6 + sin(t * 4.0) * 2.0, Color(1, 1, 0.7, 0.25 if p != hover else 0.5))
			draw_circle(n["pos"], r, col)
			if p == RunState.pos:
				draw_arc(n["pos"], r + 4, 0, TAU, 32, Color.WHITE, 3.0)
			draw_string(font, n["pos"] + Vector2(-r, 10), info["glyph"], HORIZONTAL_ALIGNMENT_CENTER, r * 2, 28)
			draw_string(font, n["pos"] + Vector2(-60, r + 20), info["label"], HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(1, 1, 1, 0.6))

	draw_string(font, Vector2(0, 1266), "Tap a glowing node to advance. HP carries over.", HORIZONTAL_ALIGNMENT_CENTER, 720, 16, Color(1, 1, 1, 0.5))
