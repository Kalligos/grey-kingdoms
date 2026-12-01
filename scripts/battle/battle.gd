extends Node2D
## Battle view + turn flow, laid out for a portrait phone screen (720x1280 design size).
## Rules live in BattleSide; this script only draws, handles touch and sequences turns.
##
## Touch controls:
##   Tap an idle unit to select it. If it is the back unit of its column, tap (or drag to)
##   another column to move it there. With a unit selected, the left button becomes "Dismiss".

signal finished(won: bool, hp_left: int)

const W := 720
const H := 1280
const CELL := 80
const BX := 40
const BOARD_H := CELL * BattleSide.ROWS
const ENEMY_FRONT_Y := 104 + BOARD_H
const PLAYER_FRONT_Y := ENEMY_FRONT_Y + 32
const PLAYER := 0
const ENEMY := 1
const NONE := Vector2i(-1, -1)

var sides: Array = []
var label := "Battle"
var turn := PLAYER
var actions := 0
var busy := true
var over := false
var selected := NONE ## (column, piece index) on the player's board
var dragging := false
var pressing_selected := false
var effects: Array = []
var banner := ""
var banner_t := 0.0
var font: Font

var btn_left: Button
var btn_ability: Button
var btn_end: Button


func setup(player: BattleSide, enemy: BattleSide, label_: String = "Battle") -> void:
	sides = [player, enemy]
	label = label_


func _ready() -> void:
	font = ThemeDB.fallback_font
	get_viewport().size_changed.connect(_center)
	_center()
	var y := PLAYER_FRONT_Y + BOARD_H + 92
	btn_left = _button(Vector2(BX, y), _on_left_button)
	btn_ability = _button(Vector2(BX + 218, y), _on_ability)
	btn_end = _button(Vector2(BX + 436, y), _on_end)
	for s in sides:
		s.reinforce()
	_update_ui()
	await get_tree().create_timer(0.3).timeout
	_start_turn(PLAYER)


## Keep the 720x1280 layout centred when the phone is taller/wider than 9:16.
func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - W) / 2.0), maxf(0.0, (vp.y - H) / 2.0))
	queue_redraw()


func _button(pos: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(204, 76)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	add_child(b)
	return b


# ---------------------------------------------------------------- turn flow

func _start_turn(who: int) -> void:
	busy = true
	turn = who
	_clear_selection()
	_update_ui()
	_flash("Your turn" if who == PLAYER else "%s's turn" % sides[ENEMY].name)
	await _do_strikes(who, sides[who].tick_formations(1))
	if _check_over():
		return
	actions = sides[who].actions_per_turn()
	busy = false
	_update_ui()
	if who == ENEMY:
		_run_ai()


func _end_turn() -> void:
	if over:
		return
	_start_turn(1 - turn)


func _after_action(r: Dictionary, cost: int = 1) -> void:
	_clear_selection()
	actions -= cost
	var bonus: int = r.get("bonus", 0)
	if bonus > 0:
		actions += bonus
		_flash("Combo! +%d action%s" % [bonus, "s" if bonus > 1 else ""])
	_update_ui()
	if _check_over():
		return
	if actions <= 0:
		_end_turn()


func _do_strikes(who: int, ready: Array) -> void:
	for rd in ready:
		var log: Dictionary = sides[who].strike(rd[0], rd[1], sides[1 - who])
		if log.is_empty():
			continue
		_strike_effect(who, log)
		queue_redraw()
		await get_tree().create_timer(0.45).timeout
		if sides[1 - who].hp <= 0:
			break


func _run_ai() -> void:
	while not over and turn == ENEMY and actions > 0:
		await get_tree().create_timer(0.45).timeout
		if over:
			return
		var me: BattleSide = sides[ENEMY]
		var act := BattleAI.choose(me, sides[PLAYER])
		match act["type"]:
			"move":
				_after_action(me.move(act["a"], act["b"]))
			"delete":
				_after_action(me.delete(act["c"], act["i"]))
			"reinforce":
				me.reinforce()
				_after_action({}, me.reinforce_cost())
			"ability":
				await _use_ability(ENEMY)
			_:
				_end_turn()
				return


func _use_ability(who: int) -> void:
	busy = true
	var s: BattleSide = sides[who]
	_flash("%s: %s!" % [s.name, GameData.ABILITIES[s.ability]["name"]])
	var res := s.use_ability(sides[1 - who])
	actions += int(res.get("actions", 0))
	await _do_strikes(who, res.get("ready", []))
	_check_over()
	busy = over
	_update_ui()


func _check_over() -> bool:
	if over:
		return true
	if sides[ENEMY].hp > 0 and sides[PLAYER].hp > 0:
		return false
	over = true
	busy = true
	_update_ui()
	_finish(sides[ENEMY].hp <= 0)
	return true


func _finish(won: bool) -> void:
	banner = "VICTORY" if won else "DEFEAT"
	banner_t = 99.0
	queue_redraw()
	await get_tree().create_timer(1.8).timeout
	finished.emit(won, sides[PLAYER].hp)


# ---------------------------------------------------------------- input

func _my_turn() -> bool:
	return turn == PLAYER and not busy and not over


func _on_left_button() -> void:
	if not _my_turn():
		return
	var me: BattleSide = sides[PLAYER]
	if selected != NONE:
		if me.can_delete(selected.x, selected.y):
			_after_action(me.delete(selected.x, selected.y))
		return
	if me.can_reinforce():
		me.reinforce()
		_after_action({}, me.reinforce_cost())


func _on_ability() -> void:
	if not _my_turn() or not sides[PLAYER].can_use_ability():
		return
	_clear_selection()
	await _use_ability(PLAYER)


func _on_end() -> void:
	if _my_turn():
		_end_turn()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if dragging:
			queue_redraw()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not _my_turn():
		return
	var cell := _player_cell(get_local_mouse_position())
	if event.pressed:
		_on_press(cell)
	else:
		_on_release(cell)
	_update_ui()


func _sel_is_back() -> bool:
	var me: BattleSide = sides[PLAYER]
	return selected != NONE and selected.y == me.columns[selected.x].size() - 1 and me.can_pick(selected.x)


func _on_press(cell: Vector2i) -> void:
	var me: BattleSide = sides[PLAYER]
	dragging = false
	pressing_selected = false
	if cell.x < 0:
		_clear_selection()
		return
	var i := me.piece_index_at(cell.x, cell.y)
	if selected != NONE:
		if cell.x == selected.x and i == selected.y:
			pressing_selected = true
			dragging = _sel_is_back()
			return
		if cell.x != selected.x and _sel_is_back() and me.can_move(selected.x, cell.x):
			_after_action(me.move(selected.x, cell.x))
			return
	if me.can_delete(cell.x, i):
		selected = Vector2i(cell.x, i)
		dragging = _sel_is_back()
	elif selected != NONE and _sel_is_back() and cell.x != selected.x:
		_flash("No room in that column")
	else:
		_clear_selection()


func _on_release(cell: Vector2i) -> void:
	var me: BattleSide = sides[PLAYER]
	if dragging and selected != NONE and cell.x >= 0 and cell.x != selected.x:
		if me.can_move(selected.x, cell.x):
			_after_action(me.move(selected.x, cell.x))
		else:
			_flash("No room in that column")
	elif pressing_selected and cell.x == selected.x:
		_clear_selection()
	dragging = false
	pressing_selected = false


func _clear_selection() -> void:
	selected = NONE
	dragging = false
	pressing_selected = false
	queue_redraw()


func _player_cell(pos: Vector2) -> Vector2i:
	var c := int(floor((pos.x - BX) / CELL))
	var r := int(floor((pos.y - PLAYER_FRONT_Y) / CELL))
	if c < 0 or c >= BattleSide.COLS or r < 0 or r >= BattleSide.ROWS:
		return NONE
	return Vector2i(c, r)


# ---------------------------------------------------------------- feedback

func _flash(text: String) -> void:
	if over:
		return
	banner = text
	banner_t = 1.2


func _strike_effect(who: int, log: Dictionary) -> void:
	var x: float = BX + log["col"] * CELL + CELL / 2.0
	var reach: int = BattleSide.ROWS if log["hero_dmg"] > 0 else log["depth"] + 1
	var a: Vector2
	var b: Vector2
	if who == PLAYER:
		a = Vector2(x, PLAYER_FRONT_Y)
		b = Vector2(x, ENEMY_FRONT_Y - reach * CELL)
	else:
		a = Vector2(x, ENEMY_FRONT_Y)
		b = Vector2(x, PLAYER_FRONT_Y + reach * CELL)
	var text := ("-%d HERO" % log["hero_dmg"]) if log["hero_dmg"] > 0 else str(log["dealt"])
	effects.append({"a": a, "b": b, "t": 0.7, "color": GameData.COLORS[log["color"]], "text": text})


func _process(delta: float) -> void:
	if banner_t > 0.0:
		banner_t -= delta
		queue_redraw()
	for e in effects:
		e["t"] -= delta
	if not effects.is_empty():
		effects = effects.filter(func(e): return e["t"] > 0.0)
		queue_redraw()


func _update_ui() -> void:
	if btn_end == null:
		return
	var me: BattleSide = sides[PLAYER]
	var mine := _my_turn()
	if selected != NONE:
		btn_left.text = "Dismiss\nunit"
		btn_left.disabled = not mine
	else:
		btn_left.text = "Reinforce %d\n%s" % [me.reserve.size(), "free" if me.reinforce_cost() == 0 else "1 action"]
		btn_left.disabled = not (mine and me.can_reinforce())
	var ab: Dictionary = GameData.ABILITIES[me.ability] if me.ability != "" else {"name": "-", "desc": ""}
	btn_ability.text = "%s\n%d/%d" % [ab["name"], me.meter, BattleSide.METER_MAX]
	btn_ability.disabled = not (mine and me.can_use_ability())
	btn_end.text = "End turn"
	btn_end.disabled = not mine
	queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(-position, vp), Color(0.09, 0.09, 0.1))
	var bw := BattleSide.COLS * CELL
	draw_rect(Rect2(BX, ENEMY_FRONT_Y - BOARD_H, bw, BOARD_H), Color(0.15, 0.13, 0.14))
	draw_rect(Rect2(BX, PLAYER_FRONT_Y, bw, BOARD_H), Color(0.12, 0.14, 0.16))
	for c in BattleSide.COLS + 1:
		var x := BX + c * CELL
		draw_line(Vector2(x, ENEMY_FRONT_Y - BOARD_H), Vector2(x, ENEMY_FRONT_Y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(x, PLAYER_FRONT_Y), Vector2(x, PLAYER_FRONT_Y + BOARD_H), Color(1, 1, 1, 0.05))

	var me: BattleSide = sides[PLAYER]
	if _my_turn() and _sel_is_back():
		for c in BattleSide.COLS:
			if me.can_move(selected.x, c):
				draw_rect(Rect2(BX + c * CELL, PLAYER_FRONT_Y, CELL, BOARD_H), Color(1, 1, 0.6, 0.06))

	for who in 2:
		var s: BattleSide = sides[who]
		for c in BattleSide.COLS:
			var row := 0
			for i in s.columns[c].size():
				var p: Dictionary = s.columns[c][i]
				var is_sel := who == PLAYER and selected == Vector2i(c, i)
				_draw_piece(_piece_rect(who, c, row, p["height"]), p, is_sel)
				row += p["height"]

	if dragging and selected != NONE and selected.y < me.columns[selected.x].size():
		var m := get_local_mouse_position()
		_draw_piece(Rect2(m - Vector2(CELL, CELL) * 0.45, Vector2(CELL, CELL) * 0.9), me.columns[selected.x][selected.y], false, 0.6)

	_draw_hero_panel(sides[ENEMY], Vector2(BX, 12), turn == ENEMY)
	_draw_hero_panel(sides[PLAYER], Vector2(BX, PLAYER_FRONT_Y + BOARD_H + 8), turn == PLAYER)

	for e in effects:
		var a: float = clampf(e["t"] / 0.7, 0.0, 1.0)
		var col: Color = e["color"]
		col.a = a
		draw_line(e["a"], e["b"], col, 10.0 * a + 3.0)
		draw_string(font, e["b"] + Vector2(-60, 0), e["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 28, Color(1, 1, 1, a))

	if over:
		draw_rect(Rect2(BX, ENEMY_FRONT_Y - 50, bw, 132), Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(BX, ENEMY_FRONT_Y + 34), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, 60, Color(1, 0.95, 0.8))
	else:
		var text := banner if banner_t > 0.0 else "%s  |  %s  |  actions: %d" % [label, "Your turn" if turn == PLAYER else "Enemy turn", maxi(actions, 0)]
		var a := clampf(banner_t, 0.0, 1.0) if banner_t > 0.0 else 0.6
		draw_string(font, Vector2(BX, ENEMY_FRONT_Y + 23), text, HORIZONTAL_ALIGNMENT_CENTER, bw, 20, Color(1, 0.95, 0.8, a))


func _piece_rect(who: int, c: int, start_row: int, h: int) -> Rect2:
	var x := BX + c * CELL
	if who == PLAYER:
		return Rect2(x + 3, PLAYER_FRONT_Y + start_row * CELL + 3, CELL - 6, h * CELL - 6)
	return Rect2(x + 3, ENEMY_FRONT_Y - (start_row + h) * CELL + 3, CELL - 6, h * CELL - 6)


func _draw_piece(r: Rect2, p: Dictionary, is_selected: bool, alpha: float = 1.0) -> void:
	var white := Color(1, 1, 1, alpha)
	match p["kind"]:
		"unit":
			var col: Color = GameData.COLORS[p["color"]]
			col.a = alpha
			draw_rect(r, col.darkened(0.15))
			draw_rect(r, col.lightened(0.3), false, 2.0)
			var d: Dictionary = GameData.UNITS[p["unit"]]
			draw_string(font, Vector2(r.position.x, r.get_center().y + 12), d["glyph"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 34, white)
			if p["hp"] < d["hp"]:
				draw_string(font, r.position + Vector2(5, 18), str(p["hp"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		"formation":
			var col: Color = GameData.COLORS[p["color"]]
			col.a = alpha
			draw_rect(r, col.darkened(0.35))
			draw_rect(r.grow(-4), col, false, 3.0)
			draw_string(font, Vector2(r.position.x, r.get_center().y + 15), str(p["power"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 44, white)
			draw_string(font, Vector2(r.position.x, r.position.y + 28), "T%d" % p["turns"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(1, 0.9, 0.5, alpha))
			draw_string(font, Vector2(r.position.x, r.end.y - 12), p["glyphs"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, white)
		"wall":
			draw_rect(r, Color(0.55, 0.52, 0.48, alpha))
			for i in 3:
				var ly := r.position.y + r.size.y * (i + 1) / 4.0
				draw_line(Vector2(r.position.x, ly), Vector2(r.end.x, ly), Color(0.35, 0.33, 0.3, alpha), 1.0)
			draw_string(font, Vector2(r.position.x, r.get_center().y + 12), str(p["hp"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color(0.1, 0.1, 0.1, alpha))
	if is_selected:
		draw_rect(r.grow(3), Color(1, 1, 0.6), false, 4.0)


## Compact one-row-plus-bars panel: name + HP on top, meter + counts below.
func _draw_hero_panel(s: BattleSide, pos: Vector2, active: bool) -> void:
	var size := Vector2(BattleSide.COLS * CELL, 80)
	draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.06 if active else 0.03))
	if active:
		draw_rect(Rect2(pos, size), Color(0.95, 0.8, 0.3, 0.6), false, 2.0)
	draw_string(font, pos + Vector2(12, 30), s.name, HORIZONTAL_ALIGNMENT_LEFT, 300, 22)
	_bar(pos + Vector2(320, 10), Vector2(308, 26), float(s.hp) / maxf(1.0, s.max_hp), Color(0.8, 0.25, 0.25), "HP %d / %d" % [s.hp, s.max_hp])
	_bar(pos + Vector2(320, 44), Vector2(308, 12), float(s.meter) / BattleSide.METER_MAX, Color(0.45, 0.4, 0.9), "")
	var ab := ""
	if s.ability != "":
		ab = GameData.ABILITIES[s.ability]["name"] + (" READY" if s.can_use_ability() else "")
	draw_string(font, pos + Vector2(12, 62), ab, HORIZONTAL_ALIGNMENT_LEFT, 300, 16, Color(0.8, 0.8, 1))
	draw_string(font, pos + Vector2(320, 74), "Field %d  Reserve %d" % [s.units_on_board(), s.reserve.size()], HORIZONTAL_ALIGNMENT_LEFT, 308, 15, Color(1, 1, 1, 0.65))


func _bar(pos: Vector2, size: Vector2, frac: float, col: Color, text: String) -> void:
	draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(pos, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), col)
	if text != "":
		draw_string(font, pos + Vector2(8, size.y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
