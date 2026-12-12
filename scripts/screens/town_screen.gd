class_name TownScreen
extends Node2D
## A campaign town (2026-12-10; Chapter 0's Hollin, DESIGN.md, Chapter 0): a hand-coloured woodcut view of the
## town from above (the user, 2026-12-12: "more like this, but with watercolors. if scrolling is needed so be
## it"; TownData, painted by tools/towns), a pixel a design unit, taller than the screen, so it scrolls. Rook is
## a token on its streets: tap a place and the token slides there along the streets, the view following (a tap
## while it moves gets it there at once); arriving says where (arrived). Drag to look around. The place the
## story wants next has a pennant bobbing over it and its name in red, and a pennant at the edge of the view
## points to it while it is out of sight (tap it to look); places with something to see on the way show a
## speech mark. Chimneys smoke and flags fly. The panel opens the pause menu.

signal arrived(place: String)
signal menu_requested

const PX := PixelArt.SCALE
const AW := 180
const PANEL := Rect2i(9, 2, 162, 20)
const GOAL_Y := 26
const VIEW_TOP := 140.0 ## the map's view starts here (design units), under the panel and the goal
const VIEW_BOTTOM := 48.0 ## and leaves this much under it for the hint
const WALK := 440.0 ## design units a second, times the animation speed
const DRAG := 14.0 ## how far a press moves before it scrolls the map instead of tapping
const INK := PixelArt.INK
const SMOKE := Color("#8f897c")
const TP := 2.0 ## the size of the token's pixels and the flags', design units
const TOKEN_RX := 7.5 ## Rook's token, a coin seen in 3/4: its face's half width and half height, in its pixels
const TOKEN_RY := 4.5
const TOKEN_LIFT := 5 ## how far its face stands above the street
const R_GLYPH := ["xx.", "x.x", "xx.", "x.x", "x.x"]
## A flag's cloth, two frames: x its colour, o ink.
const CLOTH := [["oooooo", "oxxxxo", "oxxxo.", "oxxxxo", "oooooo"], ["ooooo.", "oxxxxo", "oxxxxo", "oxxxo.", "ooooo."]]

static var _pictures := {}

var town := ""
var data: Dictionary = {}
var target := "" ## the place the story wants next
var goal := "" ## what the line under the panel says
var extras: Array = [] ## places with a scene to see on the way
var at := "" ## the node Rook stands on
var pos := Vector2.ZERO ## where he is, map pixels
var path: Array = [] ## the points still to walk to
var going := "" ## the place he walks to
var note := "" ## a line that replaces the hint for a moment
var note_t := 0.0
var paused := false
var t := 0.0
var anim_speed: float = Profile.anim_speed()
var scroll := 0.0 ## the map row at the top of the view
var follow := true ## the view keeps the token in sight
var glide := -1.0 ## a row the view glides to (the goal, when its pennant is tapped), or -1
var pressing := false
var dragging := false
var press_at := Vector2.ZERO
var press_scroll := 0.0
var drag_v := 0.0 ## the scroll's speed while dragging, rows a second
var fling := 0.0 ## and after letting go
var _last_scroll := 0.0
var _snap := true ## centre the view on the token at the first frame
var layer: Node2D ## draws the map, behind everything else


## town: a TownData id; at: the node Rook stands on ("" for the town's start); target: a place; extras:
## places with something on the way.
func setup(town_: String, at_: String, target_: String, goal_: String, extras_: Array = []) -> TownScreen:
	town = town_
	data = TownData.TOWNS[town]
	at = at_ if data["nodes"].has(at_) else str(data["start"])
	target = target_
	goal = goal_
	extras = extras_
	pos = _node(at)
	return self


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer = Node2D.new()
	layer.show_behind_parent = true
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # the picture is drawn at full size, scaled smoothly
	layer.draw.connect(_draw_map)
	add_child(layer)
	get_viewport().size_changed.connect(_center)
	_center()


func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - AW * PX) / 2.0), 0.0)
	scroll = _clamp_scroll(scroll)


func set_paused(p: bool) -> void:
	paused = p
	pressing = false
	dragging = false


static func picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		var img := Image.new()
		img.load_png_from_buffer(Marshalls.base64_to_raw(TownData.TOWNS[id]["png"]))
		_pictures[id] = ImageTexture.create_from_image(img)
	return _pictures[id]


func _node(id: String) -> Vector2:
	var p: Array = data["nodes"][id]
	return Vector2(p[0], p[1])


func _size() -> Vector2:
	return Vector2(data["size"][0], data["size"][1])


## The view of the map: where it is on the screen (local), its size.
func view_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var w := _size().x
	return Rect2((AW * PX - w) / 2.0, VIEW_TOP, w, maxf(100.0, vp.y - VIEW_TOP - VIEW_BOTTOM))


## A map pixel on the screen (local).
func to_screen(p: Vector2) -> Vector2:
	var v := view_rect()
	return Vector2(v.position.x + p.x, v.position.y + p.y - scroll)


func _clamp_scroll(s: float) -> float:
	return clampf(s, 0.0, maxf(0.0, _size().y - view_rect().size.y))


## The nodes from a to b along the streets, shortest first (a included).
func route(a: String, b: String) -> Array:
	var dist := {a: 0.0}
	var prev := {}
	var open: Array = [a]
	while not open.is_empty():
		open.sort_custom(func(x, y): return dist[x] < dist[y])
		var n: String = open.pop_front()
		if n == b:
			break
		for e in data["edges"]:
			var m := ""
			if e[0] == n:
				m = e[1]
			elif e[1] == n:
				m = e[0]
			if m == "":
				continue
			var d: float = dist[n] + _node(n).distance_to(_node(m))
			if not dist.has(m) or d < dist[m]:
				dist[m] = d
				prev[m] = n
				if not open.has(m):
					open.append(m)
	if not dist.has(b):
		return [a]
	var out: Array = [b]
	while out[0] != a:
		out.push_front(prev[out[0]])
	return out


## The place whose rect holds a map pixel, or "".
func place_at(p: Vector2) -> String:
	for k in data["places"]:
		var r: Array = data["places"][k]["rect"]
		if Rect2(r[0], r[1], r[2], r[3]).has_point(p):
			return k
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if paused:
		return
	var m := get_local_mouse_position()
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if Rect2(Vector2(PANEL.position) * PX, Vector2(PANEL.size) * PX).has_point(m):
				Sound.play("tap", 0.8)
				menu_requested.emit()
				return
			if going != "": # walking: there at once
				pos = path.back() if not path.is_empty() else pos
				path = []
				_arrive()
				return
			pressing = true
			dragging = false
			press_at = m
			press_scroll = scroll
			fling = 0.0
			drag_v = 0.0
		elif pressing:
			pressing = false
			if dragging:
				dragging = false
				fling = drag_v
			else:
				_tap(press_at)
		return
	if event is InputEventMouseMotion and pressing:
		if not dragging and m.distance_to(press_at) > DRAG:
			dragging = true
			follow = false
			glide = -1.0
		if dragging:
			scroll = _clamp_scroll(press_scroll - (m.y - press_at.y))


func _tap(m: Vector2) -> void:
	var mark := _goal_mark()
	if not mark.is_empty() and Rect2(mark["rect"]).has_point(m):
		Sound.play("tap", 0.8)
		follow = false
		glide = _clamp_scroll(_label(target).y - view_rect().size.y * 0.45)
		return
	var v := view_rect()
	if not v.has_point(m):
		return
	var k := place_at(m - v.position + Vector2(0, scroll))
	if k != "":
		walk_to(k)


## Rook sets off for a place along the streets.
func walk_to(k: String) -> void:
	var door: String = data["places"][k]["door"]
	Sound.play("tap", 0.8)
	going = k
	path = route(at, door).map(func(n): return _node(n))
	at = door
	follow = true
	glide = -1.0


func _arrive() -> void:
	var k := going
	going = ""
	if k != target and not extras.has(k):
		note = "Nothing to do at the %s yet." % str(data["places"][k]["name"]).trim_prefix("The ")
		note_t = 2.5
	arrived.emit(k)


func _process(delta: float) -> void:
	t += delta
	if paused:
		return
	note_t = maxf(0.0, note_t - delta)
	if going != "":
		var step := WALK * anim_speed * delta
		while step > 0.0 and not path.is_empty():
			var to: Vector2 = path[0]
			var d := pos.distance_to(to)
			if d <= step:
				pos = to
				step -= d
				path.pop_front()
			else:
				pos = pos.move_toward(to, step)
				step = 0.0
		if path.is_empty():
			_arrive()
	_move_view(delta)
	queue_redraw()
	if layer != null:
		layer.queue_redraw()


func _move_view(delta: float) -> void:
	var vh := view_rect().size.y
	if _snap:
		_snap = false
		scroll = _clamp_scroll(pos.y - vh * 0.5)
	elif dragging:
		drag_v = lerpf(drag_v, (scroll - _last_scroll) / maxf(delta, 0.001), 0.5)
	elif glide >= 0.0:
		scroll = lerpf(scroll, glide, minf(1.0, delta * 6.0))
		if absf(scroll - glide) < 1.0:
			glide = -1.0
	elif absf(fling) > 5.0:
		scroll = _clamp_scroll(scroll + fling * delta)
		fling *= exp(-delta * 4.0)
	elif follow:
		var y := pos.y - scroll
		if y < vh * 0.3 or y > vh * 0.7 or going != "":
			scroll = _clamp_scroll(lerpf(scroll, pos.y - vh * 0.5, minf(1.0, delta * 4.0)))
	_last_scroll = scroll


# ---------------------------------------------------------------- drawing

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	PixelArt.rect(self, Vector2.ZERO, x, y, w, h, c)


func _text(s: String, x: float, y: float, col: Color, opts: Dictionary = {}) -> void:
	PixelArt.text(self, Vector2.ZERO, s, x, y, col, opts)


## The layer behind: the paper, and the part of the town in view.
func _draw_map() -> void:
	var vp := get_viewport_rect().size
	layer.draw_rect(Rect2(-position, vp), PixelArt.BG)
	var v := view_rect()
	var h := minf(v.size.y, _size().y)
	layer.draw_rect(Rect2(v.position - Vector2(2, 2), Vector2(v.size.x, h) + Vector2(4, 4)), INK)
	layer.draw_texture_rect_region(picture(town), Rect2(v.position, Vector2(v.size.x, h)), Rect2(0, scroll, v.size.x, h))


func _draw() -> void:
	var v := view_rect()
	_draw_smoke(v)
	_draw_flags(v)
	_draw_labels(v)
	_draw_token()
	# the bands above and below the view, over anything that strays out of it
	var vp := get_viewport_rect().size
	draw_rect(Rect2(-position.x, -position.y, vp.x, v.position.y - 2 + position.y), PixelArt.BG)
	draw_rect(Rect2(-position.x, v.end.y + 2, vp.x, vp.y), PixelArt.BG)
	_draw_goal_mark()
	_draw_scrollbar(v)
	_draw_panel()
	var g := goal.to_upper()
	_text(g, floori((AW - PixelArt.text_width(g)) / 2.0), GOAL_Y, INK, {"first": PixelArt.RUBRIC})
	var hint := note.to_upper() if note_t > 0.0 else "TAP A PLACE TO GO THERE. DRAG TO LOOK."
	_text(hint, floori((AW - PixelArt.text_width(hint)) / 2.0), (v.end.y + 16) / PX, PixelArt.BTN_OFF.lerp(INK, 0.4))


func _draw_panel() -> void:
	var x := PANEL.position.x
	var y := PANEL.position.y
	_rect(x, y, PANEL.size.x, PANEL.size.y, PixelArt.PANEL)
	PixelArt.frame(self, Vector2.ZERO, x, y, PANEL.size.x, PANEL.size.y, INK)
	PixelArt.menu_mark(self, Vector2.ZERO, x + 4, y)
	var tx := x + 4 + PixelArt.MENU_MARK_W
	_text(RunState.hero.name if RunState.hero != null else "Rook", tx, y + 4, INK, {"first": PixelArt.RUBRIC})
	_text(str(data["name"]), tx, y + 11, PixelArt.RUBRIC)
	var lv := "LV %d" % RunState.level
	_text(lv, x + PANEL.size.x - 6 - PixelArt.text_width(lv), y + 8, INK)


func _in_view(v: Rect2, p: Vector2, margin: float) -> bool:
	return p.y > v.position.y - margin and p.y < v.end.y + margin


func _draw_smoke(v: Rect2) -> void:
	for i in data["smoke"].size():
		var c: Array = data["smoke"][i]
		var base := to_screen(Vector2(c[0], c[1]))
		if not _in_view(v, base, 60.0):
			continue
		for k in 4:
			var life := fmod(t * 0.45 + k * 0.25 + i * 0.37, 1.0)
			var p := base + Vector2(sin(life * 5.0 + i) * 3.0 + life * 10.0, -life * 40.0)
			var s := 3.0 + life * 5.0
			draw_rect(Rect2(p.round() - Vector2(s, s) / 2.0, Vector2(s, s)), Color(SMOKE, (1.0 - life) * 0.6))


func _draw_flags(v: Rect2) -> void:
	var colors := {"RUBRIC": PixelArt.RUBRIC, "BLUE": Color("#3566b8"), "GOLD": PixelArt.GOLD}
	for i in data["flags"].size():
		var b: Array = data["flags"][i]
		var top := to_screen(Vector2(b[0], b[1])).round()
		if not _in_view(v, top, 30.0):
			continue
		var rows: Array = CLOTH[int(t / 0.35 + i) % 2]
		for j in rows.size():
			for k in rows[j].length():
				var ch: String = rows[j][k]
				if ch != ".":
					draw_rect(Rect2(top.x + (1 + k) * TP, top.y + j * TP, TP, TP), INK if ch == "o" else colors.get(b[2], PixelArt.RUBRIC))


## Where a place's name goes, map pixels.
func _label(k: String) -> Vector2:
	var p: Array = data["places"][k]["label"]
	return Vector2(p[0], p[1])


## The places' names on paper slips (but not under the pennant pointing to the goal); the one the story wants
## in red under a bobbing pennant, those with something to see with a speech mark beside the name.
func _draw_labels(v: Rect2) -> void:
	var mk := _goal_mark()
	for k in data["places"]:
		var c := to_screen(_label(k))
		if not _in_view(v, c, 40.0):
			continue
		var name_ := str(data["places"][k]["name"]).to_upper()
		var w := PixelArt.text_width(name_)
		var x := clampf(roundf(c.x / PX - w / 2.0), v.position.x / PX + 1, v.end.x / PX - w - 1)
		var y := roundf(c.y / PX - 2)
		if not mk.is_empty() and Rect2(mk["rect"]).grow(8).intersects(Rect2((x - 2) * PX, (y - 2) * PX, (w + 3) * PX, 9 * PX)):
			continue # under the pennant pointing to the goal
		_rect(x - 2, y - 2, w + 3, 9, PixelArt.PAPER)
		PixelArt.frame(self, Vector2.ZERO, x - 2, y - 2, w + 3, 9, INK)
		_text(name_, x, y, PixelArt.RUBRIC if k == target else INK)
		if k == target:
			_pennant(Vector2(roundf(x + w / 2.0), roundf(y - 4 + 1.5 * sin(t * 4.0))))
		elif extras.has(k):
			var sx := x + w + 6
			if sx + 4 > v.end.x / PX:
				sx = x - 7
			_speech(Vector2(sx, y + 5))


## The pennant at the top or bottom of the view pointing to the goal while it is out of sight: its rect (to
## tap) and which way, or {}.
func _goal_mark() -> Dictionary:
	if target == "" or not data["places"].has(target):
		return {}
	var v := view_rect()
	var c := to_screen(_label(target))
	if c.y >= v.position.y + 20.0 and c.y <= v.end.y - 10.0:
		return {}
	var up := c.y < v.position.y + 20.0
	var name_ := str(data["places"][target]["name"]).to_upper()
	var w := (PixelArt.text_width(name_) + 14) * PX
	var x := clampf(c.x - w / 2.0, v.position.x + 4, v.end.x - w - 4)
	var y := v.position.y + 6.0 if up else v.end.y - 6.0 - 11 * PX
	return {"rect": Rect2(x, y, w, 11 * PX), "up": up, "name": name_}


func _draw_goal_mark() -> void:
	var mk := _goal_mark()
	if mk.is_empty():
		return
	var r: Rect2 = mk["rect"]
	var x := r.position.x / PX
	var y := r.position.y / PX
	_rect(x, y, r.size.x / PX, 11, PixelArt.PAPER)
	PixelArt.frame(self, Vector2.ZERO, x, y, r.size.x / PX, 11, INK)
	var ax := x + 5
	for j in 4: # an arrowhead in red, up or down
		var row := j if mk["up"] else 3 - j
		_rect(ax - row, y + 4 + j, row * 2 + 1, 1, PixelArt.RUBRIC)
	_text(mk["name"], x + 10, y + 3, PixelArt.RUBRIC)


func _draw_scrollbar(v: Rect2) -> void:
	var h := _size().y
	if h <= v.size.y:
		return
	var len_ := v.size.y * v.size.y / h
	var y := v.position.y + (v.size.y - len_) * scroll / (h - v.size.y)
	draw_rect(Rect2(v.end.x + 4, y, 4, len_), Color(INK, 0.35))


## A red pennant on a short pole, its point down over the place.
func _pennant(at_: Vector2) -> void:
	var rows := [".ooooooo.", "orrrrrrro", ".orrrrro.", "..orrro..", "...oro...", "....o...."]
	for j in rows.size():
		for i in rows[j].length():
			var ch: String = rows[j][i]
			if ch != ".":
				_rect(at_.x - 4 + i, at_.y - 6 + j, 1, 1, INK if ch == "o" else PixelArt.RUBRIC)


## A small speech scroll: something to hear here.
func _speech(at_: Vector2) -> void:
	var rows := ["ooooooo", "owwwwwo", "owgwgwo", "owwwwwo", "oooo.o.", "...oo.."]
	var a := 0.6 + 0.4 * sin(t * 3.0)
	for j in rows.size():
		for i in rows[j].length():
			var ch: String = rows[j][i]
			if ch == ".":
				continue
			var c := INK if ch == "o" else (PixelArt.GOLD if ch == "g" else PixelArt.PAPER)
			_rect(at_.x - 3 + i, at_.y - 6 + j, 1, 1, Color(c, a if ch == "g" else 1.0))


static func _in_face(x: int, y: int) -> bool:
	return pow((x + 0.5) / TOKEN_RX, 2) + pow((y + 0.5) / TOKEN_RY, 2) <= 1.0


func _tp(c: Vector2, x: float, y: float, col: Color) -> void:
	draw_rect(Rect2(c.x + x * TP, c.y + y * TP, TP, TP), col)


## Rook's token (the user, 2026-12-12: "just move a token"): a coin in his red with a gold rim and a gold R,
## seen from above in 3/4 like the town, its edge showing below its face, its shadow on the street. It hops
## as it moves.
func _draw_token() -> void:
	var foot := to_screen(pos).round()
	for y in range(-2, 3):
		for x in range(-8, 10):
			if pow((x - 0.5) / 8.0, 2) + pow(y / 2.5, 2) <= 1.0:
				_tp(foot, x, y, Color(INK, 0.4))
	var lift := TOKEN_LIFT + (roundf(2.0 * absf(sin(t * 11.0))) if going != "" else 0.0)
	var c := foot - Vector2(0, lift * TP)
	var edge := PixelArt.RUBRIC.darkened(0.4)
	var rx := int(TOKEN_RX) + 1
	var ry := int(TOKEN_RY) + 1
	for y in range(-ry - 1, ry + 4):
		for x in range(-rx - 1, rx + 1):
			var face := _in_face(x, y)
			var side := not face and (_in_face(x, y - 1) or _in_face(x, y - 2))
			var col := Color(0, 0, 0, 0)
			if face:
				var v := pow((x + 0.5) / TOKEN_RX, 2) + pow((y + 0.5) / TOKEN_RY, 2)
				col = PixelArt.GOLD if v > 0.62 else PixelArt.RUBRIC
			elif side:
				col = edge
			else:
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if _in_face(nx, ny) or _in_face(nx, ny - 1) or _in_face(nx, ny - 2):
						col = INK
			if col.a > 0.0:
				_tp(c, x, y, col)
	for j in R_GLYPH.size():
		for i in 3:
			if R_GLYPH[j][i] == "x":
				_tp(c, i - 1, j - 2, PixelArt.GOLD)
