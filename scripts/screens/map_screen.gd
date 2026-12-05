class_name MapScreen
extends Node2D
## The quick fight's branching route, drawn bottom (start) to top (boss) as a woodcut map on the battle
## screen's 180x320 art-pixel grid (PixelArt). A placeholder for the campaign's painted road map.
##
## Each place is a medallion with a woodcut icon, joined by dotted ink roads. The places you can march to
## next pulse in a red ring and their roads are inked red; your banner stands on the place you are at.
## Places behind you fade. Trees and hills fill the empty paper (laid out once from the map, so they
## never move).

signal node_selected(p: Vector2i)

const PX := PixelArt.SCALE ## design units per art pixel
const AW := 180
const AH := 320
const PANEL := Rect2i(9, 2, 162, 20) ## the hero panel, as in battle
const ARMY_Y := 25 ## the row of troop portraits
const RELICS_Y := 47
const FRAME := Rect2i(4, 54, 172, 256) ## the map's paper (x 4..175, y 54..309)
const LAYER_BOTTOM := 292 ## art y of the first layer's places
const LAYER_STEP := 27
const TAP_R := 12.0 ## art pixels around a place that take its tap (96 design units across)
const INK := PixelArt.INK

const TYPE_INFO := {
	"battle": {"label": "Battle"},
	"elite": {"label": "Elite"},
	"recruit": {"label": "Recruit"},
	"rest": {"label": "Camp"},
	"shrine": {"label": "Shrine"},
	"boss": {"label": "Keep"},
}

## Woodcut icons on the medallions: o/d ink, m paper, g gold, r rubric. 11x11 (the keep 15x15).
const ICONS := {
	"battle": [ # crossed swords
		"m.........m", "mo.......om", ".mo.....om.", "..mo...om..", "...mo.om...", "....mom....",
		"...om.mo...", ".g.o...o.g.", "..gd...dg..", ".dog...god.", "do.......od"],
	"elite": [ # a skull
		"..ooooooo..", ".ommmmmmmo.", "ommmmmmmmmo", "ommmmmmmmmo", "omoommmoomo", "omoommmoomo",
		"ommmmommmmo", ".ommmmmmmo.", "..omomomo..", "..ommmmmo..", "...ooooo..."],
	"recruit": [ # a tent with a pennant
		".....orr...", ".....orrr..", ".....o.....", "....omo....", "...ommmo...", "...ommmo...",
		"..ommommo..", "..ommommo..", ".ommooommo.", ".ommooommo.", "ooooooooooo"],
	"rest": [ # a campfire on crossed logs
		".....g.....", "....gg.....", "....ggg.g..", "...gggggg..", "..ggrrggg..", "..grrrrgg..",
		"..grrrrrg..", "...grrrg...", "oddo...oddo", "..oddoddo..", "....odo...."],
	"shrine": [ # a chapel with a cross
		".....o.....", "....ooo....", ".....o.....", "....omo....", "...ommmo...", "..ommmmmo..",
		".ooooooooo.", ".ommmommmo.", ".ommooommo.", ".ommooommo.", "ooooooooooo"],
	"boss": [ # the keep, flying a red banner
		".......orr.....", ".......orrr....", ".......o.......", "......ooo......", "o.o.o.omo.o.o.o",
		"ooooooomooooooo", "ommmmmmmmmmmmmo", "ommommmmmmmommo", "ommommmmmmmommo", "ommmmmmmmmmmmmo",
		"ommmmmooommmmmo", "ommmmooooommmmo", "ommmmooooommmmo", "ommmmooooommmmo", "ooooooooooooooo"],
}

## Map decorations: w the verdant wash, x its shade, o/d ink.
const DECOR := {
	"pine": ["...o...", "..owo..", "..owo..", ".owwwo.", ".owxwo.", "owwwwwo", "owxwxwo", "ooooooo",
		"...d...", "...d..."],
	"oak": ["..ooooo..", ".owwwwwo.", "owwwwxwwo", "owwxwwwwo", "owwwwwxwo", ".owwxwwo.", "..ooooo..",
		"....d....", "....d...."],
	"hill": [".....ooo.....", "...oo...oo...", "..o.......o..", ".o.......o.o.", "o.......o.o.o"],
	"tuft": ["o.o.o", ".ooo."],
}
## Your banner on the map, two frames of a flutter.
const FLAG := [["ooooooo", "orrrrro", "orrro..", "orrrrro", "ooooooo"],
	["oooooo.", "orrrrro", "orrrro.", "orrrrro", ".oooooo"]]

static var _cache := {}

var t := 0.0
var decor: Array = [] ## [kind, art position]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_center)
	_center()
	_lay_decor()


func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - AW * PX) / 2.0), maxf(0.0, (vp.y - AH * PX) / 2.0))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _node_at(get_local_mouse_position() / PX)
		if p.x >= 0 and RunState.reachable().has(p):
			Sound.play("tap", 0.8)
			node_selected.emit(p)


## Where a place sits on the map, in art pixels: its layer sets the height, its generated x the column.
static func node_pos(l: int, i: int) -> Vector2:
	var n: Dictionary = RunState.map[l][i]
	return Vector2(clampf(roundf(n["pos"].x / PX), FRAME.position.x + 14, FRAME.end.x - 15),
		LAYER_BOTTOM - l * LAYER_STEP)


static func _radius(type: String) -> int:
	return 11 if type == "boss" else 8


func _node_at(m: Vector2) -> Vector2i:
	for l in RunState.map.size():
		for i in RunState.map[l].size():
			if m.distance_to(node_pos(l, i)) < TAP_R:
				return Vector2i(l, i)
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- decorations

## Trees, hills and tufts on a jittered grid, kept clear of places, labels and roads. Seeded by the map,
## so a run always shows the same land.
func _lay_decor() -> void:
	decor = []
	if RunState.map.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(RunState.map[0][0]["pos"]) + str(RunState.map.size()))
	var roads: Array = []
	for l in RunState.map.size() - 1:
		for i in RunState.map[l].size():
			for j in RunState.map[l][i]["links"]:
				roads.append([node_pos(l, i), node_pos(l + 1, j)])
	for gy in range(FRAME.position.y + 6, FRAME.end.y - 8, 13):
		for gx in range(FRAME.position.x + 5, FRAME.end.x - 10, 13):
			var p := Vector2(gx + rng.randi_range(0, 6), gy + rng.randi_range(0, 6))
			var roll := rng.randf()
			var kind := "pine" if roll < 0.3 else ("oak" if roll < 0.45 else ("hill" if roll < 0.6 else "tuft"))
			if roll > 0.85:
				continue
			var size := Vector2(DECOR[kind][0].length(), DECOR[kind].size())
			if p.x + size.x > FRAME.end.x - 3 or p.y + size.y > FRAME.end.y - 3:
				continue
			var box := Rect2(p - Vector2(2, 2), size + Vector2(4, 4))
			if _crowded(box, roads):
				continue
			decor.append([kind, p])


func _crowded(box: Rect2, roads: Array) -> bool:
	for l in RunState.map.size():
		for i in RunState.map[l].size():
			var c := node_pos(l, i)
			var r := float(_radius(RunState.map[l][i]["type"]))
			if box.intersects(Rect2(c.x - r - 2, c.y - r - 2, 2 * r + 5, 2 * r + 5)) \
					or box.intersects(Rect2(c.x - 15, c.y + r, 30, 9)): # the place and its label
				return true
	for seg in roads:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		for k in 9:
			if box.grow(1).has_point(a.lerp(b, k / 8.0)):
				return true
	return false


# ---------------------------------------------------------------- textures

## A woodcut medallion for a kind of place: ink rim, coloured field hatched toward the lower right, icon.
static func medallion_tex(type: String) -> Texture2D:
	var key := "med" + type
	if _cache.has(key):
		return _cache[key]
	var r := _radius(type)
	var n := 2 * r + 1
	var fill := _fill(type)
	var shade := fill.lerp(INK, 0.3)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var d := Vector2(i - r, j - r).length()
			if d > r + 0.4:
				continue
			var c := fill
			if d > r - 0.6:
				c = INK
			elif i + j > n and (i - j + 60) % 3 == 0:
				c = shade
			img.set_pixel(i, j, c)
	var icon: Array = ICONS[type]
	var off: int = (n - icon[0].length()) / 2
	for j in icon.size():
		for i in icon[j].length():
			var ch: String = icon[j][i]
			if ch != ".":
				img.set_pixel(off + i, off + j, _icon_color(ch))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _fill(type: String) -> Color:
	match type:
		"battle":
			return PixelArt.TEAM[0]
		"elite":
			return PixelArt.dark(0)
		"recruit":
			return PixelArt.TEAM[1]
		"rest":
			return PixelArt.TEAM[2]
		"shrine":
			return PixelArt.GOLD
	return PixelArt.INK.lerp(PixelArt.TEAM[0], 0.35) # the keep


static func _icon_color(ch: String) -> Color:
	match ch:
		"m":
			return PixelArt.PAPER
		"g":
			return PixelArt.GOLD
		"r":
			return PixelArt.RUBRIC
	return INK


static func decor_tex(kind: String) -> Texture2D:
	var key := "dec" + kind
	if _cache.has(key):
		return _cache[key]
	var rows: Array = DECOR[kind]
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for j in rows.size():
		for i in rows[j].length():
			var ch: String = rows[j][i]
			if ch == ".":
				continue
			var c := INK
			if ch == "w":
				c = PixelArt.light(2)
			elif ch == "x":
				c = PixelArt.TEAM[2]
			img.set_pixel(i, j, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


# ---------------------------------------------------------------- drawing (art-pixel coordinates)

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)


func _frame(x: float, y: float, w: float, h: float, c: Color) -> void:
	_rect(x, y, w, 1, c)
	_rect(x, y + h - 1, w, 1, c)
	_rect(x, y + 1, 1, h - 2, c)
	_rect(x + w - 1, y + 1, 1, h - 2, c)


func _tex(tx: Texture2D, x: float, y: float, mod: Color = Color.WHITE) -> void:
	draw_texture_rect(tx, Rect2(x * PX, y * PX, tx.get_width() * PX, tx.get_height() * PX), false, mod)


## Pixel text (3x5 font); returns its width. outline: a 1-pixel halo in that colour, to read over roads.
func _text(s: String, x: float, y: float, col: Color, first: Color = Color(0, 0, 0, 0),
		outline: Color = Color(0, 0, 0, 0)) -> int:
	s = s.to_upper()
	for k in s.length():
		if outline.a > 0.0:
			var o := PixelArt.glyph(s[k], false, true)
			if o != null:
				_tex(o, x + k * 4 - 1, y - 1, outline)
		var g := PixelArt.glyph(s[k], false)
		if g != null:
			_tex(g, x + k * 4, y, first if k == 0 and first.a > 0.0 else col)
	return PixelArt.text_width(s)


## A dotted ink road between two places, leaving their medallions clear.
func _road(a: Vector2, b: Vector2, ra: float, rb: float, c: Color, solid: bool) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for k in range(0, n + 1):
		var p := a.lerp(b, float(k) / maxf(1, n)).round()
		if p.distance_to(a) <= ra + 2 or p.distance_to(b) <= rb + 2:
			continue
		if solid or k % 3 != 2:
			_rect(p.x, p.y, 1, 1, c)


func _draw() -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), PixelArt.BG)
	_draw_panel()
	_draw_army()
	_draw_map()
	var hint := "TAP A GLOWING PLACE. HP CARRIES OVER."
	_text(hint, floori((AW - PixelArt.text_width(hint)) / 2.0), FRAME.end.y + 2, PixelArt.BTN_OFF.lerp(INK, 0.4))


func _draw_panel() -> void:
	var x := PANEL.position.x
	var y := PANEL.position.y
	var w := PANEL.size.x
	_rect(x, y, w, PANEL.size.y, PixelArt.PANEL)
	_frame(x, y, w, PANEL.size.y, INK)
	var h := RunState.hero
	_text(str(h.get("name", "")).left(20), x + 4, y + 4, INK, PixelArt.RUBRIC)
	_text(str(h.get("title", "")).left(20), x + 4, y + 11, PixelArt.RUBRIC)
	var bw := 70
	var bx := x + w - 6 - bw
	var fill := roundi(bw * clampf(float(RunState.hp) / maxf(1.0, RunState.max_hp), 0.0, 1.0))
	_rect(bx, y + 3, bw, 9, PixelArt.HP_BG)
	_rect(bx, y + 3, fill, 9, PixelArt.HP)
	_text("HP %d/%d" % [RunState.hp, RunState.max_hp], bx + 3, y + 5, PixelArt.HP_TEXT)
	_text("ARMY %d/%d" % [RunState.army_size(), RunState.ARMY_CAP], bx, y + 14, INK)


## The army as a row of portraits (an elite's or champion's top cell), each with its count.
func _draw_army() -> void:
	var ids: Array = RunState.army.keys()
	var pitch := mini(24, floori((PANEL.size.x + 3) / maxf(1, ids.size())))
	var x0 := PANEL.position.x + floori((PANEL.size.x - (pitch * ids.size() - (pitch - PixelArt.TILE))) / 2.0)
	for k in ids.size():
		var uid: String = ids[k]
		var tx := PixelArt.unit_tex(uid, k % 3)
		var x := x0 + k * pitch
		var cx := (tx.get_width() - PixelArt.TILE) / 2
		draw_texture_rect_region(tx, Rect2(x * PX, ARMY_Y * PX, PixelArt.TILE * PX, PixelArt.TILE * PX),
			Rect2(cx, 0, PixelArt.TILE, PixelArt.TILE))
		_frame(x, ARMY_Y, PixelArt.TILE, PixelArt.TILE, INK)
		var s := str(RunState.army[uid])
		var bw := PixelArt.text_width(s) + 2
		_rect(x + PixelArt.TILE - bw, ARMY_Y + PixelArt.TILE - 7, bw, 7, INK)
		_text(s, x + PixelArt.TILE - bw + 1, ARMY_Y + PixelArt.TILE - 6, PixelArt.PAPER)
	var names: Array = RunState.relics.map(func(r): return GameData.RELICS[r]["name"])
	var line := "RELICS: " + (", ".join(names) if names.size() > 0 else "NONE")
	if line.length() > 44:
		line = line.left(41) + "..."
	_text(line, PANEL.position.x + 1, RELICS_Y, INK, PixelArt.RUBRIC)


func _draw_map() -> void:
	var f := FRAME
	_tex(PixelArt.board_tex(0, f.position.x, f.position.y, f.size.x, f.size.y), f.position.x, f.position.y)
	_frame(f.position.x - 1, f.position.y - 1, f.size.x + 2, f.size.y + 2, INK)
	_frame(f.position.x + 1, f.position.y + 1, f.size.x - 2, f.size.y - 2, INK)
	for k in 4: # corner blocks
		var cx := f.position.x - 1 if k % 2 == 0 else f.end.x - 3
		var cy := f.position.y - 1 if k < 2 else f.end.y - 3
		_rect(cx, cy, 4, 4, INK)
		_rect(cx + 1, cy + 1, 2, 2, PixelArt.GOLD)
	for d in decor:
		_tex(decor_tex(d[0]), d[1].x, d[1].y, Color(1, 1, 1, 0.75 if d[0] == "tuft" else 1.0))

	var reach := RunState.reachable()
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	for l in RunState.map.size() - 1:
		for i in RunState.map[l].size():
			var n: Dictionary = RunState.map[l][i]
			var a := node_pos(l, i)
			for j in n["links"]:
				var b := node_pos(l + 1, j)
				var next := Vector2i(l, i) == RunState.pos and reach.has(Vector2i(l + 1, j))
				var behind := l < RunState.pos.x
				var c := PixelArt.RUBRIC if next else _a(INK, 0.3 if behind else 0.7)
				_road(a, b, _radius(n["type"]), _radius(RunState.map[l + 1][j]["type"]), c, next)

	for l in RunState.map.size():
		for i in RunState.map[l].size():
			var p := Vector2i(l, i)
			var type: String = RunState.map[l][i]["type"]
			var c := node_pos(l, i)
			var r := _radius(type)
			var passed := l < RunState.pos.x or (l == RunState.pos.x and p != RunState.pos)
			var alpha := 0.4 if passed else 1.0
			if reach.has(p):
				_ring(c, r + 2, _a(PixelArt.RUBRIC, 0.35 + 0.65 * pulse))
				_ring(c, r + 3, _a(PixelArt.GOLD, 0.25 + 0.5 * pulse))
			_tex(medallion_tex(type), c.x - r, c.y - r, Color(1, 1, 1, alpha))
			var label: String = TYPE_INFO[type]["label"]
			var lw := PixelArt.text_width(label)
			_text(label, floori(c.x - lw / 2.0), c.y + r + 2, _a(INK, alpha * (1.0 if reach.has(p) or p == RunState.pos else 0.6)), Color(0, 0, 0, 0),
				_a(PixelArt.BOARD[0], alpha))
			if p == RunState.pos:
				_banner(c + Vector2(r + 1, 2))


## A ring of pixels at radius r around c.
func _ring(c: Vector2, r: float, col: Color) -> void:
	var n := int(ceil(TAU * r))
	var seen := {}
	for k in n:
		var p := (c + Vector2(r, 0).rotated(TAU * k / n)).round()
		if not seen.has(p):
			seen[p] = true
			_rect(p.x, p.y, 1, 1, col)


## Your banner, planted on the place you stand on: an ink pole and a red swallowtail that flutters.
func _banner(foot: Vector2) -> void:
	_rect(foot.x, foot.y - 9, 1, 10, INK)
	_rect(foot.x - 1, foot.y - 10, 3, 1, PixelArt.GOLD)
	var rows: Array = FLAG[int(t / 0.4) % 2]
	for j in rows.size():
		for i in rows[j].length():
			var ch: String = rows[j][i]
			if ch != ".":
				_rect(foot.x + 1 + i, foot.y - 9 + j, 1, 1, INK if ch == "o" else PixelArt.RUBRIC)


static func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)
