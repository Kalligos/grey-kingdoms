class_name MenuScreen
extends Control
## Generic "title + text + list of choices" screen, used for menus, rewards and events. It is drawn as a
## woodcut page on the battle screen's 180x320 art-pixel grid (PixelArt): a red initial, a woodcut rule,
## and each choice on a plate like the battle buttons, with its description and optional troop
## portraits. An invisible Button over each plate takes the tap (touch is emulated as mouse), so there is
## no hover state; a pressed plate sinks.
## options: Array of [label: String, description: String, callback: Callable, portraits: Array (optional:
## [unit id, count] pairs, count 0 = no badge)]
## art: "" or "banners" (three hanging banners above the title).

const PX := PixelArt.SCALE ## design units per art pixel
const AW := 180
const AH := 320
const PAGE := Rect2i(5, 5, 170, 310)
const TEXT_W := 158 ## title and body lines, art pixels
const PLATE_X := 12
const PLATE_W := 156
const PAD := 5 ## inside a plate
const LINE := 7 ## from one text line to the next
const GAP := 4 ## between plates
const MIN_PLATE := 20 ## 80 design units, a comfortable tap target
const BANNERS_H := 70 ## the title art
const INK := PixelArt.INK
const FADED := Color("#5d5340") ## descriptions: ink worn into the paper

var _title := ""
var _body := ""
var _options: Array = []
var _art := ""
var _title_lines: Array = []
var _body_lines: Array = []
var _plates: Array = [] ## per option: {y, h, label (lines), lines (description), portraits}
var _top := 0 ## art y where the content starts
var _down := -1 ## the plate being pressed
var _buttons: Array = []


func setup(title: String, body: String, options: Array, art: String = "") -> MenuScreen:
	_title = title
	_body = body
	_options = options
	_art = art
	return self


func _ready() -> void:
	# Our parent is a plain Node, so anchors don't follow the viewport: size ourselves.
	get_viewport().size_changed.connect(_fit)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layout()
	for i in _options.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.button_down.connect(func() -> void: _down = i; queue_redraw())
		b.button_up.connect(func() -> void: _down = -1; queue_redraw())
		b.pressed.connect(func() -> void: Sound.play("tap", 0.8))
		b.pressed.connect(_options[i][2])
		add_child(b)
		_buttons.append(b)
	_fit()


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var o := _origin()
	for i in _buttons.size():
		var p: Dictionary = _plates[i]
		_buttons[i].position = o + Vector2(PLATE_X, p["y"]) * PX
		_buttons[i].size = Vector2(PLATE_W + 1, p["h"] + 1) * PX
	queue_redraw()


## Where the 720x1280 page sits: centred when the phone is taller or wider than 9:16.
func _origin() -> Vector2:
	return Vector2(maxf(0.0, (size.x - AW * PX) / 2.0), maxf(0.0, (size.y - AH * PX) / 2.0))


## Wraps the text and stacks title, rule, body and plates, centred on the page.
func _layout() -> void:
	_title_lines = PixelArt.wrap(_title, TEXT_W, 2)
	_body_lines = PixelArt.wrap(_body, TEXT_W)
	_plates = []
	var h := BANNERS_H if _art == "banners" else 0
	h += _title_lines.size() * 13 - 3 + 12 # title, then the rule
	if not _body_lines.is_empty():
		h += _body_lines.size() * LINE - 2 + 9
	for opt in _options:
		var label := PixelArt.wrap(opt[0], PLATE_W - 2 * PAD)
		var lines := PixelArt.wrap(opt[1], PLATE_W - 2 * PAD)
		var portraits: Array = opt[3] if opt.size() > 3 else []
		var ph := PAD + label.size() * LINE - 2 + PAD
		if not lines.is_empty():
			ph += 3 + lines.size() * LINE - 2
		if not portraits.is_empty():
			ph += 4 + PixelArt.TILE
		ph = maxi(ph, MIN_PLATE)
		_plates.append({"y": 0, "h": ph, "label": label, "lines": lines, "portraits": portraits})
		h += ph + GAP
	if not _plates.is_empty():
		h -= GAP
	_top = PAGE.position.y + maxi(8, (PAGE.size.y - h) / 2)
	var y := _top + h
	for i in range(_plates.size() - 1, -1, -1): # plates stack up from the bottom of the content
		y -= _plates[i]["h"]
		_plates[i]["y"] = y
		y -= GAP


# ---------------------------------------------------------------- drawing (art-pixel coordinates)

func _draw() -> void:
	var o := _origin()
	draw_rect(Rect2(Vector2.ZERO, size), PixelArt.BG)
	PixelArt.paper(self, o, PAGE)
	var y := _top
	if _art == "banners":
		_draw_banners(o, y)
		y += BANNERS_H
	for k in _title_lines.size():
		var s: String = _title_lines[k]
		var opts := {"scale": 2}
		if k == 0:
			opts["first"] = PixelArt.RUBRIC
		PixelArt.text(self, o, s, floori((AW - PixelArt.text_width(s) * 2) / 2.0), y, INK, opts)
		y += 13
	PixelArt.rule(self, o, AW / 2, y + 1, 28)
	y += 12
	for s in _body_lines:
		PixelArt.text(self, o, s, floori((AW - PixelArt.text_width(s)) / 2.0), y, INK)
		y += LINE
	for i in _plates.size():
		_draw_plate(o, i)


## A choice: a plate like the battle buttons (it sinks while pressed), its label with a red initial, the
## description in faded ink and a row of portraits.
func _draw_plate(o: Vector2, i: int) -> void:
	var p: Dictionary = _plates[i]
	var down := 1 if _down == i else 0
	var x := PLATE_X + down
	var y: int = p["y"] + down
	if down == 0:
		PixelArt.rect(self, o, PLATE_X + 1, p["y"] + 1, PLATE_W, p["h"], INK)
	PixelArt.rect(self, o, x, y, PLATE_W, p["h"], PixelArt.PANEL.lerp(INK, 0.15) if down else PixelArt.PANEL)
	PixelArt.frame(self, o, x, y, PLATE_W, p["h"], INK)
	var content: int = p["label"].size() * LINE - 2
	if not p["lines"].is_empty():
		content += 3 + p["lines"].size() * LINE - 2
	if not p["portraits"].is_empty():
		content += 4 + PixelArt.TILE
	var ty := y + maxi(PAD, (p["h"] - content) / 2)
	for k in p["label"].size():
		var s: String = p["label"][k]
		var opts := {"first": PixelArt.RUBRIC} if k == 0 else {}
		PixelArt.text(self, o, s, x + floori((PLATE_W - PixelArt.text_width(s)) / 2.0), ty, INK, opts)
		ty += LINE
	ty += 1
	if not p["lines"].is_empty():
		ty += 2
		for s in p["lines"]:
			PixelArt.text(self, o, s, x + floori((PLATE_W - PixelArt.text_width(s)) / 2.0), ty, FADED)
			ty += LINE
	var ports: Array = p["portraits"]
	if not ports.is_empty():
		ty += 2
		var pitch := PixelArt.TILE + 4
		var px := x + floori((PLATE_W - (ports.size() * pitch - 4)) / 2.0)
		for k in ports.size():
			PixelArt.portrait(self, o, ports[k][0], k % 3, px + k * pitch, ty, ports[k][1])


## Three formation banners hanging from a spar, in the three colours, with their charges.
func _draw_banners(o: Vector2, y: int) -> void:
	var troops := ["spear", "shield", "rider"]
	var w := PixelArt.TILE + 2
	var gap := 8
	var x0 := floori((AW - (3 * w + 2 * gap)) / 2.0)
	PixelArt.rect(self, o, x0 - 8, y, 3 * w + 2 * gap + 16, 2, INK)
	PixelArt.rect(self, o, x0 - 10, y - 1, 3, 4, PixelArt.GOLD)
	PixelArt.rect(self, o, x0 + 3 * w + 2 * gap + 7, y - 1, 3, 4, PixelArt.GOLD)
	for k in 3:
		var bx := x0 + k * (w + gap)
		PixelArt.rect(self, o, bx + w / 2, y + 2, 1, 2, INK) # the cord
		PixelArt.tex(self, o, PixelArt.banner_tex(k, false, k == 1), bx, y + 4)
		var ex := bx + 1 + floorf((PixelArt.TILE - 13) / 2.0)
		PixelArt.tex(self, o, PixelArt.emblem_tex(troops[k]), ex, y + 4 + 18)
