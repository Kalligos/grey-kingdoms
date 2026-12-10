extends "res://scripts/battle/battle.gd"
## A battle that plays itself, for the How to play pages: both boards start as its lesson says (Lessons)
## and a finger makes the lesson's moves through the battle's own touch handling, so the demo looks
## exactly like playing: the selection, the dragged copy, the buttons and every animation. Then it fades
## out and starts over. It takes no input and saves nothing, and its enemy only ever ends its turn.
## MenuScreen.with_demo shows it through a SubViewport, a few strips of the screen at a time.

## The finger, pointing up from below the spot it touches: o ink, w paper, r its cuff. The tip is (3, 0).
const HAND := [
	"...oo.....",
	"..owwo....",
	"..owwo....",
	"..owwo....",
	"..owwooooo",
	".oowwowowo",
	"owowwwwwwo",
	"owwwwwwwwo",
	"owwwwwwwwo",
	".owwwwwwo.",
	"..orrrro..",
	"..oooooo..",
]
const DAMP_DB := -8.0 ## its sounds play this much quieter than the game's

var lesson := 0
var rounds := 0 ## how many times it has played its lesson to the end
var finger := Vector2(-1, -1) ## the fingertip, art pixels (x < 0: hidden)
var finger_down := false
var curtain := 1.0 ## covers the screen between rounds (1 = hidden)


func _init(lesson_: int = 0) -> void:
	lesson = lesson_


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Sound.damp_db += DAMP_DB
	_play()


func _exit_tree() -> void:
	Sound.damp_db -= DAMP_DB


func _center() -> void:
	position = Vector2.ZERO


func _unhandled_input(_event: InputEvent) -> void:
	pass


func _say_skill(_p: Dictionary) -> void:
	pass # the status line keeps the lesson's captions


func _seed_turn(_who: int, _turn_seed: int) -> void:
	pass # no checkpoint, and the game's random numbers are left alone


func _run_ai() -> void:
	await _wait(T["think"] * 2.0)
	_end_turn()


# ---------------------------------------------------------------- the lesson

func _play() -> void:
	while is_inside_tree():
		_reset()
		await _fade(0.0)
		await _wait(500.0)
		for st in Lessons.PAGES[lesson]["steps"]:
			await _until_ready()
			await _step(st)
		await _until_ready()
		finger = Vector2(-1, -1)
		rounds += 1
		await _wait(1800.0)
		await _fade(1.0)


## Both boards as the lesson starts, your turn with its actions, nothing moving.
func _reset() -> void:
	sides = Lessons.sides(lesson)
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
	for s in 2:
		disp[s] = Vector2(sides[s].hp, sides[s].meter)
	_sync()
	actions = sides[PLAYER].actions_per_turn()
	busy = false
	finger = Vector2(-1, -1)
	finger_down = false


func _until_ready() -> void:
	while (busy or turn != PLAYER) and not over:
		await get_tree().process_frame


func _step(st: Array) -> void:
	var me: BattleSide = sides[PLAYER]
	match st[0]:
		"drag":
			var a: int = st[1]
			await _press(_piece_point(a, me.columns[a].size() - 1))
			await _slide_finger(_drop_point(a, st[2]), 450.0, true)
			_release()
		"dismiss":
			var from := _piece_point(st[1], st[2])
			await _press(from)
			await _slide_finger(Vector2(from.x, EF - 22.0), 450.0, true)
			_release()
		"tap":
			var b: int = ["reinforce", "ability", "satchel", "end"].find(st[1])
			await _press(Vector2(BUTTONS[b][0] + floorf(BUTTONS[b][1] / 2.0), BTN_Y + BTN_H / 2.0))
			await _wait(100.0)
			_release()
		"say":
			_flash(st[1])
			await _wait(1100.0)
		"wait":
			await _wait(float(st[1]))


## The finger comes to p and presses there.
func _press(p: Vector2) -> void:
	if finger.x < 0.0:
		finger = p + Vector2(12, 26)
	await _slide_finger(p, 380.0, false)
	await _wait(80.0)
	finger_down = true
	pointer = p
	_touch(true, p)
	await _wait(140.0)


func _release() -> void:
	pointer = finger
	_touch(false, finger)
	finger_down = false


## Moves the finger to `to`; dragging, whatever it holds goes with it.
func _slide_finger(to: Vector2, ms: float, drag: bool) -> void:
	var from := finger
	var fn := func(k: float) -> void:
		finger = from.lerp(to, k).round()
		if drag:
			pointer = finger
	await _anim(ms, fn, "in_out_quad")


## The middle of piece i of your column c, art pixels.
func _piece_point(c: int, i: int) -> Vector2:
	var me: BattleSide = sides[PLAYER]
	var p: Dictionary = me.columns[c][i]
	var row: int = me.rows()[c][i]
	return Vector2(BX + c * CELL + floorf(TILE / 2.0), PF + row * CELL + int(p["height"]) * CELL / 2)


## Where to hold the back unit of column a so that it hovers over the spot in column b where it lands.
func _drop_point(a: int, b: int) -> Vector2:
	var me: BattleSide = sides[PLAYER]
	var h: int = me.columns[a].back()["height"]
	var land: int = me.heights()[b]
	return Vector2(BX + b * CELL + floorf(TILE / 2.0), mini(PF + (land + h) * CELL + HOLD_GAP, PF + BOARD_H - 2))


func _fade(to: float) -> void:
	var from := curtain
	await _anim(300.0, func(k: float) -> void: curtain = lerpf(from, to, k))


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	super._draw()
	if finger.x >= 0.0:
		_draw_finger()
	if curtain > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), _a(PixelArt.BG, curtain))


func _draw_finger() -> void:
	var tip := finger + (Vector2(0, 1) if finger_down else Vector2.ZERO)
	if finger_down: # a ring where it touches
		for k in 20:
			var q := (finger + Vector2(5, 0).rotated(TAU * k / 20.0)).round()
			_rect(q.x, q.y, 1, 1, _a(PixelArt.RUBRIC, 0.85))
	for j in HAND.size():
		var row: String = HAND[j]
		for i in row.length():
			var ch := row[i]
			if ch == ".":
				continue
			var col := INK if ch == "o" else (PixelArt.RUBRIC if ch == "r" else PixelArt.PAPER)
			_rect(tip.x - 3 + i, tip.y + j, 1, 1, col)
