class_name MenuScreen
extends Control
## Generic "title + text + list of choices" screen, used for menus, rewards and events. It is drawn as a
## woodcut page on the battle screen's 180x320 art-pixel grid (PixelArt): a red initial, a woodcut rule,
## and each choice on a plate like the battle buttons, with its description and optional troop
## portraits. An invisible Button over each plate takes the tap (touch is emulated as mouse), so there is
## no hover state; a pressed plate sinks.
## options: Array of [label: String, description: String, callback: Callable, portraits: Array (optional:
## [unit id, count] pairs, count 0 = no badge)]
## art: "" or "banners" (three hanging banners above the title) or "tiles" (a strip of the board, with troops
## in the three colours: the settings, where the colours change).
## with_field() adds a text field under the body (the player's name). Its text is drawn in the pixel font;
## an invisible LineEdit takes the typing, and Enter presses the first choice. On the web build a tap on
## the field opens the browser's own text prompt instead, the one way a phone reliably shows its keyboard.
## with_slider() adds a notched bar under the body and field (the settings): tap a notch or drag along it.
## slider_off() greys one out and shows why (the palette, while colour-blind mode is on).
## with_demo() shows a node that draws a 720x1280 screen (a DemoBattle, for How to play) between the title
## and the body: it renders into a SubViewport and the page shows strips of it, stacked. with_note() puts
## a short note in the page's top right corner (the page number).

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
const TILES_H := 31 ## the settings' strip of the board, and the gap below it
const TILES := [["spear", 0], ["shield", 1], ["rider", 2], ["archer", 0], ["man_at_arms", 1], ["mystic", 2]]
const INK := PixelArt.INK
const FADED := Color("#5d5340") ## descriptions: ink worn into the paper
const FIELD_H := 22 ## the text field, art pixels (88 design units)
const FIELD_GAP := 8 ## below the field
const BAR_H := 20 ## a slider's bar, art pixels (80 design units)
const SLIDER_H := 30 ## its label line, then the bar
const SLIDER_GAP := 7 ## below a slider
const DEMO_X := 8 ## the demo's strips: their art x on the page and on the demo's screen
const DEMO_W := 164
const DEMO_GAP := 3 ## between two strips
const DEMO_BELOW := 8 ## between the demo and the body

var field_text := "" ## what the text field holds
var _field := false
var _field_hint := ""
var _field_chars := ""
var _field_max := 0
var _field_y := 0
var _field_tap: Control = null ## the LineEdit, or on the web a Button that opens the browser's prompt
var _blink := 0.0
var _sliders: Array = [] ## {label, min, max, value, names, cb, y, off: why it is greyed out ("" if not)}
var _drag := -1 ## the slider being dragged
var _demo: Node = null
var _demo_view: Array = [] ## strips of the demo's screen, [top, bottom] in art pixels
var _demo_vp: SubViewport = null
var _demo_y := 0
var _note := ""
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


## A text field holding text, showing hint while empty. Typing keeps only the characters in chars (any
## case), no leading or double spaces, and at most max_len characters.
func with_field(text: String, hint: String, chars: String, max_len: int) -> MenuScreen:
	_field = true
	_field_hint = hint
	_field_chars = chars
	_field_max = max_len
	field_text = _filter(text)
	return self


## A demo between the title and the body: node draws a whole 180x320 art-pixel screen at 4x (a
## DemoBattle) and the page shows the strips in view ([top, bottom] art rows), one under the other.
func with_demo(node: Node, view: Array) -> MenuScreen:
	_demo = node
	_demo_view = view
	return self


func with_note(text: String) -> MenuScreen:
	_note = text
	return self


## A notched bar for a value from lo to hi (hi notches; lo is 0 or 1). It shows names[value - lo] if
## given, else the number (0 is "Off"). cb(value, final) is called as it moves, with final true when the
## finger lifts.
func with_slider(label: String, lo: int, hi: int, value: int, cb: Callable, names: Array = []) -> MenuScreen:
	_sliders.append({"label": label, "min": lo, "max": hi, "value": clampi(value, lo, hi), "names": names,
		"cb": cb, "y": 0, "off": ""})
	return self


## Greys out the slider with this label (it ignores taps) and shows why in place of its value; "" brings it
## back.
func slider_off(label: String, why: String) -> void:
	for sl in _sliders:
		if sl["label"] == label:
			sl["off"] = why
	queue_redraw()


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
	if _field: # after the choices, so their buttons keep the options' order
		_make_field()
	if _demo != null:
		_demo_vp = SubViewport.new()
		_demo_vp.size = Vector2i(AW * PX, AH * PX)
		_demo_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_demo_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(_demo_vp)
		_demo_vp.add_child(_demo)
	_fit()


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var o := _origin()
	for i in _buttons.size():
		var p: Dictionary = _plates[i]
		_buttons[i].position = o + Vector2(PLATE_X, p["y"]) * PX
		_buttons[i].size = Vector2(PLATE_W + 1, p["h"] + 1) * PX
	if _field_tap != null:
		_field_tap.position = o + Vector2(PLATE_X, _field_y) * PX
		_field_tap.size = Vector2(PLATE_W, FIELD_H) * PX
	queue_redraw()


# ---------------------------------------------------------------- sliders

## Notch pitch and the x of the first notch, art pixels.
func _notches(sl: Dictionary) -> Vector2i:
	var pitch: int = (PLATE_W - 3) / int(sl["max"])
	return Vector2i(pitch, PLATE_X + 2 + ((PLATE_W - 3) - pitch * int(sl["max"])) / 2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var a := (get_local_mouse_position() - _origin()) / PX
			for k in _sliders.size():
				var by: int = _sliders[k]["y"] + SLIDER_H - BAR_H
				if _sliders[k]["off"] == "" and Rect2(PLATE_X - 4, by - 4, PLATE_W + 8, BAR_H + 8).has_point(a):
					_drag = k
					_slide(false)
		elif _drag >= 0:
			_slide(true)
			_drag = -1
	elif event is InputEventMouseMotion and _drag >= 0:
		_slide(false)


## Sets the dragged slider from the finger: the middle of a notch fills it, the left of the first empties all.
func _slide(final: bool) -> void:
	var sl: Dictionary = _sliders[_drag]
	var nt := _notches(sl)
	var ax := (get_local_mouse_position().x - _origin().x) / PX
	var v := clampi(floori((ax - nt.y) / nt.x + 0.6), sl["min"], sl["max"])
	if v != sl["value"] or final:
		sl["value"] = v
		sl["cb"].call(v, final)
		queue_redraw()


func _slider_text(sl: Dictionary) -> String:
	var v: int = sl["value"]
	if not sl["names"].is_empty():
		return str(sl["names"][v - int(sl["min"])])
	return "Off" if v == 0 else str(v)


# ---------------------------------------------------------------- the text field

func _make_field() -> void:
	if OS.has_feature("web"):
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(_web_prompt)
		_field_tap = b
	else:
		var e := LineEdit.new()
		for st in ["normal", "focus", "read_only"]:
			e.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for c in ["font_color", "font_selected_color", "font_placeholder_color", "caret_color",
				"selection_color", "clear_button_color", "font_uneditable_color"]:
			e.add_theme_color_override(c, Color(0, 0, 0, 0))
		e.context_menu_enabled = false
		e.middle_mouse_paste_enabled = false
		e.text = field_text
		e.caret_column = field_text.length()
		e.text_changed.connect(_on_typed)
		e.text_submitted.connect(func(_t: String) -> void: _options[0][2].call())
		_field_tap = e
		e.call_deferred("grab_focus")
	add_child(_field_tap)


func _on_typed(t: String) -> void:
	var e := _field_tap as LineEdit
	var f := _filter(t)
	if f != t:
		var at := e.caret_column - (t.length() - f.length())
		e.text = f
		e.caret_column = clampi(at, 0, f.length())
	field_text = f
	_blink = 0.0
	queue_redraw()


func _web_prompt() -> void:
	var js := "prompt(%s, %s)" % [JSON.stringify(_title.replace("\n", " ")), JSON.stringify(field_text)]
	var r: Variant = JavaScriptBridge.eval(js, true)
	if typeof(r) == TYPE_STRING:
		field_text = _filter(str(r)).strip_edges()
		queue_redraw()


func _filter(t: String) -> String:
	var out := ""
	for ch in t:
		if ch == " " and (out == "" or out.ends_with(" ")):
			continue
		if _field_chars.contains(ch.to_upper()):
			out += ch
	return out.left(_field_max)


func _process(delta: float) -> void:
	if _field_tap is LineEdit and _field_tap.has_focus():
		var was := fmod(_blink, 1.0) < 0.5
		_blink += delta
		if (fmod(_blink, 1.0) < 0.5) != was:
			queue_redraw()


## Where the 720x1280 page sits: centred when the phone is taller or wider than 9:16.
func _origin() -> Vector2:
	return Vector2(maxf(0.0, (size.x - AW * PX) / 2.0), maxf(0.0, (size.y - AH * PX) / 2.0))


## Wraps the text and stacks title, rule, body and plates, centred on the page.
func _layout() -> void:
	_title_lines = PixelArt.wrap(_title, TEXT_W, 2)
	_body_lines = PixelArt.wrap(_body, TEXT_W)
	_plates = []
	var h := _art_h()
	h += _title_lines.size() * 13 - 3 + 12 # title, then the rule
	var above_demo := h
	if _demo != null:
		h += _demo_h() + DEMO_BELOW
	if not _body_lines.is_empty():
		h += _body_lines.size() * LINE - 2 + 9
	var above_field := h
	if _field:
		h += FIELD_H + FIELD_GAP
	var above_sliders := h
	h += _sliders.size() * (SLIDER_H + SLIDER_GAP)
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
	_field_y = _top + above_field
	_demo_y = _top + above_demo
	for k in _sliders.size():
		_sliders[k]["y"] = _top + above_sliders + k * (SLIDER_H + SLIDER_GAP)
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
	elif _art == "tiles":
		_draw_tiles(o, y)
	y += _art_h()
	for k in _title_lines.size():
		var s: String = _title_lines[k]
		var opts := {"scale": 2}
		if k == 0:
			opts["first"] = PixelArt.RUBRIC
		PixelArt.text(self, o, s, floori((AW - PixelArt.text_width(s) * 2) / 2.0), y, INK, opts)
		y += 13
	PixelArt.rule(self, o, AW / 2, y + 1, 28)
	y += 12
	if _demo != null:
		_draw_demo(o)
		y += _demo_h() + DEMO_BELOW
	if _note != "":
		PixelArt.text(self, o, _note, PAGE.end.x - 5 - PixelArt.text_width(_note), PAGE.position.y + 4, FADED)
	for s in _body_lines:
		PixelArt.text(self, o, s, floori((AW - PixelArt.text_width(s)) / 2.0), y, INK)
		y += LINE
	if _field:
		_draw_field(o)
	for sl in _sliders:
		_draw_slider(o, sl)
	for i in _plates.size():
		_draw_plate(o, i)


func _art_h() -> int:
	match _art:
		"banners":
			return BANNERS_H
		"tiles":
			return TILES_H
	return 0


func _demo_h() -> int:
	var h := -DEMO_GAP
	for s in _demo_view:
		h += int(s[1]) - int(s[0]) + DEMO_GAP
	return h


## The demo's strips, each in an ink frame with a shadow like the plates'.
func _draw_demo(o: Vector2) -> void:
	var tex := _demo_vp.get_texture()
	var y := _demo_y
	for s in _demo_view:
		var h: int = int(s[1]) - int(s[0])
		PixelArt.rect(self, o, DEMO_X + 1, y + 1, DEMO_W + 1, h + 1, INK)
		draw_texture_rect_region(tex, Rect2(o + Vector2(DEMO_X, y) * PX, Vector2(DEMO_W, h) * PX),
			Rect2(Vector2(DEMO_X, int(s[0])) * PX, Vector2(DEMO_W, h) * PX))
		PixelArt.frame(self, o, DEMO_X - 1, y - 1, DEMO_W + 2, h + 2, INK)
		y += h + DEMO_GAP


## The label (red initial) and its value, then the bar: a plate with a notch per step, filled in ink up to
## the value, the last one red. A slider that is off is all in faded ink, with why in place of the value.
func _draw_slider(o: Vector2, sl: Dictionary) -> void:
	var y: int = sl["y"]
	var off: bool = sl["off"] != ""
	PixelArt.text(self, o, sl["label"], PLATE_X + 1, y + 2, FADED if off else INK,
		{} if off else {"first": PixelArt.RUBRIC})
	var shown: String = sl["off"] if off else _slider_text(sl)
	PixelArt.text(self, o, shown, PLATE_X + PLATE_W - 1 - PixelArt.text_width(shown), y + 2, FADED)
	var by := y + SLIDER_H - BAR_H
	PixelArt.rect(self, o, PLATE_X + 1, by + 1, PLATE_W, BAR_H, INK)
	PixelArt.rect(self, o, PLATE_X, by, PLATE_W, BAR_H, PixelArt.PANEL)
	PixelArt.frame(self, o, PLATE_X, by, PLATE_W, BAR_H, INK)
	var nt := _notches(sl)
	var v: int = sl["value"]
	for k in int(sl["max"]):
		var col := PixelArt.PANEL.lerp(INK, 0.14)
		if k < v:
			col = PixelArt.RUBRIC if k == v - 1 else INK
			if off:
				col = PixelArt.BTN_OFF
		PixelArt.rect(self, o, nt.y + k * nt.x, by + 3, nt.x - 1, BAR_H - 6, col)


## A strip of fresh paper sunk into the page: the text in large capitals with a blinking caret, or the
## hint in faded ink while it is empty.
func _draw_field(o: Vector2) -> void:
	var x := PLATE_X
	var y := _field_y
	PixelArt.rect(self, o, x, y, PLATE_W, FIELD_H, PixelArt.PAPER)
	PixelArt.rect(self, o, x + 1, y + 1, PLATE_W - 2, 1, PixelArt.BG) # the sunken top edge
	PixelArt.frame(self, o, x, y, PLATE_W, FIELD_H, INK)
	var focused := _field_tap is LineEdit and _field_tap.has_focus()
	var blink_on := focused and fmod(_blink, 1.0) < 0.5
	if field_text == "":
		var hx := x + floori((PLATE_W - PixelArt.text_width(_field_hint)) / 2.0)
		PixelArt.text(self, o, _field_hint, hx, y + (FIELD_H - 5) / 2 + 1, FADED)
		if blink_on:
			PixelArt.rect(self, o, hx - 3, y + 6, 1, 10, PixelArt.RUBRIC)
		return
	var w := PixelArt.text_width(field_text) * 2
	var tx := x + floori((PLATE_W - w) / 2.0)
	PixelArt.text(self, o, field_text, tx, y + 6, INK, {"scale": 2})
	if blink_on:
		var col: int = (_field_tap as LineEdit).caret_column
		var cx := tx + col * 8 - (1 if col > 0 else 0)
		PixelArt.rect(self, o, cx, y + 4, 1, 14, PixelArt.RUBRIC)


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


## A strip of the player's board with six troops, each colour twice, in the current colours.
func _draw_tiles(o: Vector2, y: int) -> void:
	var w := TILES.size() * PixelArt.CELL + 3
	var x0 := floori((AW - w) / 2.0)
	PixelArt.rect(self, o, x0 + 1, y + 1, w, PixelArt.TILE + 4, INK)
	PixelArt.rect(self, o, x0, y, w, PixelArt.TILE + 4, PixelArt.BOARD[0])
	PixelArt.frame(self, o, x0, y, w, PixelArt.TILE + 4, INK)
	for k in TILES.size():
		PixelArt.tex(self, o, PixelArt.unit_tex(TILES[k][0], TILES[k][1]), x0 + 2 + k * PixelArt.CELL, y + 2)
