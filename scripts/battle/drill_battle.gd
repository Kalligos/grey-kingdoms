extends "res://scripts/battle/battle.gd"
## A drill (Chapter 0, Part One; the user, 2026-12-10: "drills, then a spar"): a battle on a set board with
## one goal, a coach (Hadrik, unless the drill names another) talking from a box over the empty back rows of
## his board. A drill (a chapter's "drills", Chapters) starts both boards as a How to play page does
## (Lessons.build) and lists its beats: what the coach says, what to look at ("show": marks that pulse on a
## piece, a landing spot, a column, a button or his side), and the event that moves on ("until"). The beat
## with no "until" is the goal met: the words stay up and a tap ends the drill (finished). Its "fail" event,
## or more of your turns than "turns", and the coach says "again": the boards start over. His side only ends
## its turn. Nothing is saved: a resumed drill restarts.
##
## Events: formed (you made a banner), wall, cascade, link (two of your banners are linked), reinforced,
## end (you ended your turn), struck (your banners hit him), linked (a linked charge hit him), hurt (his
## banners hit you), blocked (his banners struck and you took nothing).

const COACH := Rect2i(4, 25, 172, 40) ## over the back two rows of his board
## The coach's head in their portrait, design units; someone not drawn yet shows an initial.
const FACES := {"hadrik": Rect2(46, 52, 152, 152), "rook": Rect2(70, 40, 150, 150), "dark_knight": Rect2(50, 40, 150, 150)}
const CPS := 40.0

var def: Dictionary = {}
var beat := 0
var done := false ## the goal is met: a tap ends the drill
var resetting := false ## failed: the boards start over in a moment
var turns_taken := 0
var say := "" ## what the coach says
var typed := 0.0
var eyes := Portraits.EYES_OPEN
var mouth := Portraits.MOUTH_SHUT
var blink := 2.0
var flap := 0.0
var ended := false
var t := 0.0


func _init(def_: Dictionary = {}) -> void:
	def = def_
	label = str(def.get("title", "Drill"))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_center)
	_center()
	_reset()


## Both boards as the drill starts, your turn, his first words.
func _reset() -> void:
	sides = Lessons.build(def, 31, ["Rook", str(Chapters.person(str(def.get("coach", "hadrik"))).get("name", "Hadrik"))])
	vis = {}
	loose = []
	parts = []
	nums = []
	tweens = []
	over = false
	won = false
	turn = PLAYER
	selected = NONE
	dragging = false
	pressing_selected = false
	pressed_btn = -1
	aim = {}
	banner_t = 0.0
	shake_t = 0.0
	skipping = false
	queued = []
	undo = {}
	for s in 2:
		disp[s] = Vector2(sides[s].hp, sides[s].meter)
	_sync()
	beat = 0
	done = false
	turns_taken = 0
	_say(str(def["beats"][0]["text"]))
	resetting = false
	actions = sides[PLAYER].actions_per_turn()
	_set_ready()


func _say(s: String) -> void:
	say = s
	typed = 0.0


## Something happened: on to the next beat if it is the one this beat waits for; the drill's fail event
## starts it over.
func _event(e: String) -> void:
	if done or resetting:
		return
	var next := Lessons.next_beat(def, beat, e)
	if next < 0:
		_fail()
		return
	if next == beat:
		return
	beat = next
	var beats: Array = def["beats"]
	_say(str(beats[beat]["text"]))
	if not beats[beat].has("until"):
		done = true
		Sound.play("win")


func _fail() -> void:
	resetting = true
	busy = true
	_clear_selection()
	_say(str(def.get("again", "Again.")))
	Sound.play("lose")
	await get_tree().create_timer(2.2 / anim_speed).timeout
	if is_inside_tree():
		_reset()


# ---------------------------------------------------------------- the battle's flow, watched

func _seed_turn(_who: int, _turn_seed: int) -> void:
	pass # nothing is saved, and the game's random numbers are left alone


func _start_turn(who: int, turn_seed: int = -1) -> void:
	if resetting:
		return
	if who == PLAYER and not done:
		turns_taken += 1
		if def.has("turns") and turns_taken > int(def["turns"]):
			_fail()
			return
	super._start_turn(who, turn_seed)


func _set_ready() -> void:
	if resetting:
		return
	super._set_ready()


func _run_ai() -> void:
	await _wait(T["think"] * 2.0)
	if not resetting and turn == ENEMY:
		_end_turn()


func _after_action(r: Dictionary, cost: int = 1, hint: Dictionary = {}) -> void:
	if turn == PLAYER:
		if int(r.get("formations", 0)) > 0:
			_event("formed")
		if int(r.get("walls", 0)) > 0:
			_event("wall")
		if int(r.get("cascades", 0)) > 0:
			_event("cascade")
		if Lessons.linked(sides[PLAYER]):
			_event("link")
	await super._after_action(r, cost, hint)


func _on_left_button() -> void:
	var reinforcing: bool = _my_turn() and selected == NONE and sides[PLAYER].can_reinforce()
	super._on_left_button()
	if reinforcing:
		_event("reinforced")


func _on_end() -> void:
	if _my_turn():
		_event("end")
	super._on_end()


func _do_strikes(who: int, ready: Array) -> int:
	var hp := [sides[PLAYER].hp, sides[ENEMY].hp]
	var link := false
	for rd in ready:
		for p in sides[who].columns[rd[0]]:
			if p["id"] == rd[1] and int(p.get("link", 0)) >= 2:
				link = true
	var bonus: int = await super._do_strikes(who, ready)
	if ready.is_empty():
		return bonus
	if who == PLAYER and sides[ENEMY].hp < hp[1]:
		_event("struck")
		if link:
			_event("linked")
	elif who == ENEMY:
		_event("hurt" if sides[PLAYER].hp < hp[0] else "blocked")
	return bonus


func _check_over() -> bool:
	return false if resetting else super._check_over()


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if done and not paused and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if typed < say.length():
			typed = say.length()
		elif not ended:
			ended = true
			Sound.play("tap", 0.8)
			finished.emit(true, sides[PLAYER].hp)
		return
	super._unhandled_input(event)


func _process(delta: float) -> void:
	super._process(delta)
	if paused:
		return
	t += delta
	if typed < say.length():
		typed = minf(say.length(), typed + CPS * anim_speed * delta)
		flap -= delta
		if flap <= 0.0:
			flap = 0.08
			var ch := say.substr(maxi(0, int(typed) - 1), 1).to_upper()
			mouth = Portraits.MOUTH_OPEN if "AEIOUY".contains(ch) else (Portraits.MOUTH_HALF if ch != ch.to_lower() else Portraits.MOUTH_SHUT)
	else:
		mouth = Portraits.MOUTH_SHUT
	blink -= delta
	eyes = Portraits.EYES_SHUT if blink < -0.05 and blink > -0.13 else (Portraits.EYES_HALF if blink < 0.0 and blink > -0.18 else Portraits.EYES_OPEN)
	if blink < -0.18:
		blink = randf_range(2.0, 5.0)
	queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	super._draw()
	if not done and not resetting and _my_turn():
		_draw_marks()
	_draw_coach()


## What the beat points at, pulsing.
func _draw_marks() -> void:
	var me: BattleSide = sides[PLAYER]
	var a := 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 6.0))
	var c := _a(PixelArt.RUBRIC, a)
	for m in def["beats"][beat].get("show", []):
		match str(m[0]):
			"piece":
				var col: int = m[1]
				var i: int = m[2]
				if i < me.columns[col].size():
					var p: Dictionary = me.columns[col][i]
					var y: int = PF + me.rows()[col][i] * CELL
					_frame(BX + col * CELL - 2, y - 2, TILE + 4, int(p["height"]) * CELL - 1 + 4, c)
					_frame(BX + col * CELL - 1, y - 1, TILE + 2, int(p["height"]) * CELL - 1 + 2, c)
			"to":
				var col: int = m[1]
				var y: int = PF + me.heights()[col] * CELL
				_dotted(BX + col * CELL, y, TILE, TILE, c)
			"col":
				_rect(BX + int(m[1]) * CELL, PF, TILE, BOARD_H, _a(PixelArt.RUBRIC, 0.1 + 0.08 * a))
			"foe":
				_rect(BX, EF - BOARD_H + COACH.size.y, BOARD_W, BOARD_H - COACH.size.y, _a(PixelArt.RUBRIC, 0.06 + 0.08 * a))
			"button":
				var b: int = ["reinforce", "ability", "satchel", "end"].find(str(m[1]))
				_frame(BUTTONS[b][0] - 2, BTN_Y - 2, BUTTONS[b][1] + 4, BTN_H + 4, c)


## The coach's head in a frame and what they say, written out as he speaks; once the drill is won, a mark to go on.
func _draw_coach() -> void:
	var r := COACH
	_rect(r.position.x + 1, r.position.y + 1, r.size.x, r.size.y, INK)
	_rect(r.position.x, r.position.y, r.size.x, r.size.y, PixelArt.PANEL)
	_frame(r.position.x, r.position.y, r.size.x, r.size.y, PixelArt.RUBRIC if done else INK)
	var f := Rect2(r.position.x + 2, r.position.y + 2, 36, 36)
	var who := Chapters.person(str(def.get("coach", "hadrik")))
	var face := str(who.get("portrait", ""))
	if FACES.has(face):
		draw_texture_rect_region(Portraits.texture(face, eyes, mouth), Rect2(f.position * PX, f.size * PX), FACES[face])
	else:
		_rect(f.position.x, f.position.y, f.size.x, f.size.y, PixelArt.PAPER)
		var ch := str(who.get("name", "?")).trim_prefix("Sir ").trim_prefix("The ").left(1)
		PixelArt.text(self, Vector2.ZERO, ch, f.position.x + (f.size.x - PixelArt.text_width(ch) * 3) / 2.0,
			f.position.y + f.size.y / 2.0 - 7, PixelArt.RUBRIC, {"scale": 3})
	_frame(f.position.x - 1, f.position.y - 1, f.size.x + 2, f.size.y + 2, INK)
	var x := r.position.x + 42
	var y := r.position.y + 4
	var left := int(typed)
	for row in PixelArt.wrap(say, r.size.x - 46):
		var s := str(row)
		_text(s.left(maxi(0, left)), x, y, INK)
		left -= s.length() + 1
		y += 7
	if done and typed >= say.length() and fmod(t, 1.2) < 0.8:
		var hint := "TAP TO GO ON"
		_text(hint, r.end.x - 4 - PixelArt.text_width(hint), r.end.y - 7, PixelArt.RUBRIC)
