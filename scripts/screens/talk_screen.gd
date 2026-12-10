class_name TalkScreen
extends Node2D
## A conversation in the campaign (first test, 2026-12-10): the one spoken to at the top right, the
## player's hero at the bottom left, each with a woodcut portrait (Portraits, at four times the battle's pixel
## density) that blinks and moves its mouth while its line is written out. Between them the talk so far, as
## speech scrolls (the one at the top's on the right, the hero's on the left), the newest at the bottom,
## typed out; older ones faded and, once they don't fit, gone off the top. A tap writes the line out at
## once, or goes on to the next; after the last, finished.

signal finished

const PX := PixelArt.SCALE
const AW := 180
const AH := 320
const W := AW * PX
const H := AH * PX
const PAGE := Rect2i(5, 5, 170, 310)
const INK := PixelArt.INK
const FADED := Color("#5d5340")
const PW := Portraits.W * Portraits.SCALE / PX ## a portrait in art pixels: 64 x 74
const PH := Portraits.H * Portraits.SCALE / PX
const AT := {"top": Vector2i(104, 13), "bottom": Vector2i(12, 233)} ## the portraits
const LOG := Rect2i(12, 96, 156, 130) ## where the speech scrolls go, art pixels
const TEXT_W := 112 ## a line of a speech scroll, art pixels
const PAD := 5
const GAP := 4
const CPS := 36.0 ## characters written a second (times the animation speed)
const FLAP := 0.08 ## seconds between mouth shapes
const VOWELS := "AEIOUY"

## Who talks: {top: {id, name, title, pitch}, bottom: {...}}. id: a Portraits bust.
var people := {
	"top": {"id": "hadrik", "name": "Hadrik", "title": "Your lieutenant", "pitch": 0.7},
	"bottom": {"id": "rook", "name": "Rook", "title": "Captain of the Grey Company", "pitch": 1.05}}
var place := "The camp at Ostry Ford"
var when := "Day 3, evening"
## [who, text]
var lines: Array = [
	["top", "Scouts are back, Captain. The Marsh Warband burned the mill at Ostry Ford."],
	["bottom", "Survivors?"],
	["top", "A handful. The miller's lad says they're camped on the old causeway, thirty strong."],
	["bottom", "Then we march at first light. How many can we field?"],
	["top", "Forty spears, a dozen bows. And me, for what one eye is worth."],
	["bottom", "One eye on the road is all I need from you, Hadrik."],
	["top", "Hmph. Then I'll keep it on you. Last time you wandered off a cliff."],
	["bottom", "It was a hill."],
	["top", "It was a cliff by the time you'd finished falling down it."]]

var anim_speed: float = Profile.anim_speed()
var at := -1 ## the line being spoken
var shown := 0.0 ## its characters written so far
var eyes := {"top": Portraits.EYES_OPEN, "bottom": Portraits.EYES_OPEN}
var mouth := {"top": Portraits.MOUTH_SHUT, "bottom": Portraits.MOUTH_SHUT}
var blink := {"top": 2.4, "bottom": 3.7} ## seconds to the next blink; below 0, how far into one
var flap := 0.0
var blips := 0
var t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_center)
	_center()
	_next()


func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - W) / 2.0), maxf(0.0, (vp.y - H) / 2.0))
	queue_redraw()


func _who() -> String:
	return lines[at][0] if at >= 0 and at < lines.size() else ""


func _text() -> String:
	return str(lines[at][1]) if at >= 0 and at < lines.size() else ""


func _typing() -> bool:
	return at >= 0 and at < lines.size() and shown < _text().length()


func _next() -> void:
	if at >= 0 and at < lines.size():
		mouth[_who()] = Portraits.MOUTH_SHUT
	at += 1
	if at >= lines.size():
		finished.emit()
		return
	shown = 0.0
	flap = 0.0
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if _typing():
		shown = _text().length()
	else:
		Sound.play("tap", 0.8)
		_next()


func _process(delta: float) -> void:
	t += delta
	var who := _who()
	if _typing():
		var before := int(shown)
		shown = minf(_text().length(), shown + CPS * anim_speed * delta)
		flap -= delta
		if flap <= 0.0:
			flap = FLAP
			mouth[who] = _mouth_for(_text().substr(maxi(0, int(shown) - 1), 1), mouth[who])
		if int(shown) / 3 > before / 3 and _text()[mini(int(shown), _text().length() - 1)] != " ":
			Sound.play("tap", people[who]["pitch"] + 0.08 * (blips % 3), -14.0)
			blips += 1
	elif who != "":
		mouth[who] = Portraits.MOUTH_SHUT
	for k in blink:
		blink[k] -= delta
		var into: float = -blink[k]
		if into < 0.0:
			eyes[k] = Portraits.EYES_OPEN
		elif into < 0.05:
			eyes[k] = Portraits.EYES_HALF
		elif into < 0.13:
			eyes[k] = Portraits.EYES_SHUT
		elif into < 0.18:
			eyes[k] = Portraits.EYES_HALF
		else:
			eyes[k] = Portraits.EYES_OPEN
			blink[k] = randf_range(2.0, 5.0)
	queue_redraw()


## The mouth shape for the letter just written: open on a vowel, half on a consonant, shut between words.
## The same shape twice in a row closes a little, so a long word still moves.
static func _mouth_for(ch: String, was: int) -> int:
	var m := Portraits.MOUTH_SHUT
	if VOWELS.contains(ch.to_upper()):
		m = Portraits.MOUTH_OPEN
	elif ch.to_upper() != ch.to_lower():
		m = Portraits.MOUTH_HALF
	if m == was and m != Portraits.MOUTH_SHUT:
		m -= 1
	return m


# ---------------------------------------------------------------- drawing (art-pixel coordinates)

func _draw() -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), PixelArt.BG)
	PixelArt.paper(self, Vector2.ZERO, PAGE)
	PixelArt.text(self, Vector2.ZERO, place, 12, 13, INK, {"first": PixelArt.RUBRIC})
	PixelArt.text(self, Vector2.ZERO, when, 12, 20, FADED)
	for k in ["top", "bottom"]:
		_draw_portrait(k)
	_draw_names()
	_draw_log()


func _draw_portrait(k: String) -> void:
	var p: Vector2i = AT[k]
	var speaking := _who() == k
	if speaking:
		PixelArt.frame(self, Vector2.ZERO, p.x - 2, p.y - 2, PW + 4, PH + 4, PixelArt.RUBRIC)
	PixelArt.rect(self, Vector2.ZERO, p.x + 1, p.y + 1, PW + 1, PH + 1, INK)
	var tex := Portraits.texture(people[k]["id"], eyes[k], mouth[k])
	var tint := Color.WHITE if speaking else Color(0.9, 0.88, 0.84)
	draw_texture_rect(tex, Rect2(Vector2(p) * PX, Vector2(PW, PH) * PX), false, tint)
	PixelArt.frame(self, Vector2.ZERO, p.x - 1, p.y - 1, PW + 2, PH + 2, INK)


func _draw_names() -> void:
	var top: Dictionary = people["top"]
	var nm := str(top["name"])
	var right := AT["top"].x - 5
	PixelArt.text(self, Vector2.ZERO, nm, right - PixelArt.text_width(nm) * 2, AT["top"].y + PH - 21, INK,
		{"scale": 2, "first": PixelArt.RUBRIC})
	var ti := str(top["title"])
	PixelArt.text(self, Vector2.ZERO, ti, right - PixelArt.text_width(ti), AT["top"].y + PH - 7, FADED)
	var bot: Dictionary = people["bottom"]
	var left := AT["bottom"].x + PW + 6
	PixelArt.text(self, Vector2.ZERO, str(bot["name"]), left, AT["bottom"].y + 2, INK,
		{"scale": 2, "first": PixelArt.RUBRIC})
	var ty := AT["bottom"].y + 15
	for r in PixelArt.wrap(str(bot["title"]), LOG.end.x - left):
		PixelArt.text(self, Vector2.ZERO, str(r), left, ty, FADED)
		ty += 7
	if not _typing() and at < lines.size() and fmod(t, 1.2) < 0.8:
		var hint := "TAP TO GO ON" if at < lines.size() - 1 else "TAP TO END"
		PixelArt.text(self, Vector2.ZERO, hint, PAGE.end.x - 7 - PixelArt.text_width(hint), PAGE.end.y - 10,
			FADED)


## The talk so far, top-down from the top of LOG; once it is taller, the newest line sits at the bottom
## and the oldest go off the top.
func _draw_log() -> void:
	var last := mini(at, lines.size() - 1)
	var sizes: Array = []
	var total := -GAP
	for i in last + 1:
		var sz := _scroll_size(i)
		sizes.append(sz)
		total += sz.y + GAP
	var y := LOG.position.y if total <= LOG.size.y else LOG.end.y - total
	for i in last + 1:
		var sz: Vector2i = sizes[i]
		if y >= LOG.position.y:
			_draw_scroll(i, y, sz)
		y += sz.y + GAP


func _scroll_size(i: int) -> Vector2i:
	var rows := PixelArt.wrap(str(lines[i][1]), TEXT_W)
	var w := 0
	for r in rows:
		w = maxi(w, PixelArt.text_width(r))
	return Vector2i(w + PAD * 2, rows.size() * 7 - 2 + PAD * 2)


## Line i's speech scroll at y, on its speaker's side: the one being spoken is written out so far, in ink;
## older ones are faded.
func _draw_scroll(i: int, y: int, sz: Vector2i) -> void:
	var text := str(lines[i][1])
	var live := i == at
	var x := LOG.end.x - sz.x if lines[i][0] == "top" else LOG.position.x
	var line_col := INK if live else PixelArt.BTN_OFF
	PixelArt.rect(self, Vector2.ZERO, x + 1, y + 1, sz.x, sz.y, line_col)
	PixelArt.rect(self, Vector2.ZERO, x, y, sz.x, sz.y, PixelArt.PANEL)
	PixelArt.frame(self, Vector2.ZERO, x, y, sz.x, sz.y, line_col)
	var left := int(shown) if live else text.length()
	var ty := y + PAD
	for r in PixelArt.wrap(text, TEXT_W):
		var row := str(r)
		PixelArt.text(self, Vector2.ZERO, row.left(maxi(0, left)), x + PAD, ty, INK if live else FADED)
		left -= row.length() + 1
		ty += 7
	if live and not _typing() and fmod(t, 0.8) < 0.5: # written out: a mark to go on
		PixelArt.rect(self, Vector2.ZERO, x + sz.x - 6, y + sz.y - 5, 3, 1, PixelArt.RUBRIC)
		PixelArt.rect(self, Vector2.ZERO, x + sz.x - 5, y + sz.y - 4, 1, 1, PixelArt.RUBRIC)
