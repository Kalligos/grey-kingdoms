extends Node2D
## Battle view + turn flow. Rules live in BattleSide; this script draws and sequences.
## Controls: LMB on a column picks up its back unit, LMB on another column drops it there.
##           RMB on an idle unit dismisses it (back to reserve).

signal finished(won: bool, hp_left: int)

const CELL := 54
const BX := 424
const ENEMY_FRONT_Y := 352
const PLAYER_FRONT_Y := 384
const PLAYER := 0
const ENEMY := 1

var sides: Array = []
var label := "Battle"
var turn := PLAYER
var actions := 0
var busy := true
var over := false
var held_col := -1
var effects: Array = []
var banner := ""
var banner_t := 0.0
var font: Font

var btn_reinforce: Button
var btn_ability: Button
var btn_end: Button


func setup(player: BattleSide, enemy: BattleSide, label_: String = "Battle") -> void:
	sides = [player, enemy]
	label = label_


func _ready() -> void:
	font = ThemeDB.fallback_font
	btn_reinforce = _button("Reinforce", Vector2(1010, 470), _on_reinforce)
	btn_ability = _button("Ability", Vector2(1010, 528), _on_ability)
	btn_end = _button("End Turn", Vector2(1010, 586), _on_end)
	for s in sides:
		s.reinforce()
	_update_ui()
	await get_tree().create_timer(0.3).timeout
	_start_turn(PLAYER)


func _button(text: String, pos: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(230, 48)
	b.pressed.connect(cb)
	add_child(b)
	return b


# ---------------------------------------------------------------- turn flow

func _start_turn(who: int) -> void:
	busy = true
	turn = who
	held_col = -1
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

func _on_reinforce() -> void:
	var me: BattleSide = sides[PLAYER]
	if busy or turn != PLAYER or not me.can_reinforce():
		return
	held_col = -1
	me.reinforce()
	_after_action({}, me.reinforce_cost())


func _on_ability() -> void:
	if busy or turn != PLAYER or not sides[PLAYER].can_use_ability():
		return
	held_col = -1
	await _use_ability(PLAYER)


func _on_end() -> void:
	if busy or turn != PLAYER:
		return
	_end_turn()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		queue_redraw()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	if over or busy or turn != PLAYER:
		return
	var me: BattleSide = sides[PLAYER]
	var cell := _player_cell(get_global_mouse_position())
	if event.button_index == MOUSE_BUTTON_LEFT:
		if cell.x < 0:
			held_col = -1
		elif held_col == -1:
			if me.can_pick(cell.x):
				held_col = cell.x
		elif held_col == cell.x:
			held_col = -1
		elif me.can_move(held_col, cell.x):
			var a := held_col
			held_col = -1
			_after_action(me.move(a, cell.x))
		else:
			_flash("No room there")
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		held_col = -1
		if cell.x >= 0:
			var i := me.piece_index_at(cell.x, cell.y)
			if me.can_delete(cell.x, i):
				_after_action(me.delete(cell.x, i))
	queue_redraw()


func _player_cell(pos: Vector2) -> Vector2i:
	var c := int(floor((pos.x - BX) / CELL))
	var r := int(floor((pos.y - PLAYER_FRONT_Y) / CELL))
	if c < 0 or c >= BattleSide.COLS or r < 0 or r >= BattleSide.ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)


# ---------------------------------------------------------------- feedback

func _flash(text: String) -> void:
	if over:
		return
	banner = text
	banner_t = 1.2


func _strike_effect(who: int, log: Dictionary) -> void:
	var x: float = BX + log["col"] * CELL + CELL / 2.0
	var a: Vector2
	var b: Vector2
	var reach: int = BattleSide.ROWS if log["hero_dmg"] > 0 else log["depth"] + 1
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
	var mine := turn == PLAYER and not busy and not over
	var cost := me.reinforce_cost()
	btn_reinforce.text = "Reinforce (%d)  %s" % [me.reserve.size(), "free" if cost == 0 else "1 action"]
	btn_reinforce.disabled = not (mine and me.can_reinforce())
	var ab: Dictionary = GameData.ABILITIES[me.ability] if me.ability != "" else {"name": "-", "desc": ""}
	btn_ability.text = "%s  (%d/%d)" % [ab["name"], me.meter, BattleSide.METER_MAX]
	btn_ability.tooltip_text = ab["desc"]
	btn_ability.disabled = not (mine and me.can_use_ability())
	btn_end.disabled = not mine
	queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.09, 0.08, 0.1))
	var bw := BattleSide.COLS * CELL
	var bh := BattleSide.ROWS * CELL
	draw_rect(Rect2(BX, ENEMY_FRONT_Y - bh, bw, bh), Color(0.16, 0.12, 0.13))
	draw_rect(Rect2(BX, PLAYER_FRONT_Y, bw, bh), Color(0.12, 0.14, 0.17))
	for c in BattleSide.COLS + 1:
		var x := BX + c * CELL
		draw_line(Vector2(x, ENEMY_FRONT_Y - bh), Vector2(x, ENEMY_FRONT_Y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(x, PLAYER_FRONT_Y), Vector2(x, PLAYER_FRONT_Y + bh), Color(1, 1, 1, 0.05))

	var mouse := get_global_mouse_position()
	var hover := _player_cell(mouse)
	if turn == PLAYER and not busy and hover.x >= 0:
		var ok: bool = held_col == -1 or sides[PLAYER].can_move(held_col, hover.x)
		draw_rect(Rect2(BX + hover.x * CELL, PLAYER_FRONT_Y, CELL, bh),
			Color(1, 1, 1, 0.07) if ok else Color(1, 0.2, 0.2, 0.08))

	for who in 2:
		var s: BattleSide = sides[who]
		for c in BattleSide.COLS:
			var row := 0
			for p in s.columns[c]:
				var rect := _piece_rect(who, c, row, p["height"])
				var lifted: bool = who == PLAYER and c == held_col and p == s.columns[c].back()
				_draw_piece(rect, p, lifted)
				row += p["height"]

	if held_col >= 0:
		var p: Dictionary = sides[PLAYER].columns[held_col].back()
		_draw_piece(Rect2(mouse - Vector2(CELL, CELL) * 0.42, Vector2(CELL, CELL) * 0.84), p, false, 0.6)

	_draw_hero_panel(sides[ENEMY], Vector2(40, 40), turn == ENEMY)
	_draw_hero_panel(sides[PLAYER], Vector2(40, 470), turn == PLAYER)

	draw_string(font, Vector2(1010, 60), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 0.85, 0.7))
	var tname := "Your turn" if turn == PLAYER else "Enemy turn"
	draw_string(font, Vector2(1010, 400), tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	for i in maxi(actions, 0):
		draw_circle(Vector2(1022 + i * 26, 432), 9, Color(0.95, 0.8, 0.3) if turn == PLAYER else Color(0.8, 0.4, 0.4))
	var help := "LMB: pick up back unit / drop on column\nRMB: dismiss a unit\n3 vertical same colour = attack\n3 horizontal same colour = walls"
	var y := 656
	for line in help.split("\n"):
		draw_string(font, Vector2(1010, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.45))
		y += 17

	for e in effects:
		var a: float = clampf(e["t"] / 0.7, 0.0, 1.0)
		var col: Color = e["color"]
		col.a = a
		draw_line(e["a"], e["b"], col, 8.0 * a + 2.0)
		draw_string(font, e["b"] + Vector2(12, 0), e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, a))

	if banner_t > 0.0 and banner != "":
		var a := clampf(banner_t, 0.0, 1.0)
		if over:
			draw_rect(Rect2(BX, 320, bw, 96), Color(0, 0, 0, 0.75))
			draw_string(font, Vector2(BX, 384), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, 48, Color(1, 0.95, 0.8))
		else:
			draw_rect(Rect2(BX, ENEMY_FRONT_Y, bw, PLAYER_FRONT_Y - ENEMY_FRONT_Y), Color(0, 0, 0, 0.7 * a))
			draw_string(font, Vector2(BX, ENEMY_FRONT_Y + 23), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, 20, Color(1, 0.95, 0.8, a))


func _piece_rect(who: int, c: int, start_row: int, h: int) -> Rect2:
	var x := BX + c * CELL
	if who == PLAYER:
		return Rect2(x + 3, PLAYER_FRONT_Y + start_row * CELL + 3, CELL - 6, h * CELL - 6)
	return Rect2(x + 3, ENEMY_FRONT_Y - (start_row + h) * CELL + 3, CELL - 6, h * CELL - 6)


func _draw_piece(r: Rect2, p: Dictionary, lifted: bool, alpha: float = 1.0) -> void:
	var white := Color(1, 1, 1, alpha)
	match p["kind"]:
		"unit":
			var col: Color = GameData.COLORS[p["color"]]
			col.a = alpha
			draw_rect(r, col.darkened(0.15))
			draw_rect(r, col.lightened(0.3), false, 2.0)
			var d: Dictionary = GameData.UNITS[p["unit"]]
			draw_string(font, Vector2(r.position.x, r.get_center().y + 8), d["glyph"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, white)
			if p["hp"] < d["hp"]:
				draw_string(font, r.position + Vector2(3, 12), str(p["hp"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, white)
		"formation":
			var col: Color = GameData.COLORS[p["color"]]
			col.a = alpha
			draw_rect(r, col.darkened(0.35))
			draw_rect(r.grow(-4), col, false, 3.0)
			draw_string(font, Vector2(r.position.x, r.get_center().y + 10), str(p["power"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, white)
			draw_string(font, Vector2(r.position.x, r.position.y + 20), "T%d" % p["turns"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Color(1, 0.9, 0.5, alpha))
			draw_string(font, Vector2(r.position.x, r.end.y - 8), p["glyphs"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, white)
		"wall":
			draw_rect(r, Color(0.55, 0.52, 0.48, alpha))
			for i in 3:
				draw_line(Vector2(r.position.x, r.position.y + r.size.y * (i + 1) / 4.0),
					Vector2(r.end.x, r.position.y + r.size.y * (i + 1) / 4.0), Color(0.35, 0.33, 0.3, alpha), 1.0)
			draw_string(font, Vector2(r.position.x, r.get_center().y + 8), str(p["hp"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(0.1, 0.1, 0.1, alpha))
	if lifted:
		draw_rect(r.grow(2), Color(1, 1, 0.6), false, 3.0)


func _draw_hero_panel(s: BattleSide, pos: Vector2, active: bool) -> void:
	draw_rect(Rect2(pos, Vector2(340, 210)), Color(1, 1, 1, 0.06 if active else 0.03))
	if active:
		draw_rect(Rect2(pos, Vector2(340, 210)), Color(0.95, 0.8, 0.3, 0.6), false, 2.0)
	draw_string(font, pos + Vector2(16, 34), s.name, HORIZONTAL_ALIGNMENT_LEFT, 310, 24)
	_bar(pos + Vector2(16, 52), Vector2(308, 22), float(s.hp) / maxf(1.0, s.max_hp), Color(0.8, 0.25, 0.25), "HP %d / %d" % [s.hp, s.max_hp])
	_bar(pos + Vector2(16, 84), Vector2(308, 14), float(s.meter) / BattleSide.METER_MAX, Color(0.45, 0.4, 0.9), "")
	var ab := ""
	if s.ability != "":
		ab = GameData.ABILITIES[s.ability]["name"] + (" READY" if s.can_use_ability() else "")
	draw_string(font, pos + Vector2(16, 126), "Ability: " + ab, HORIZONTAL_ALIGNMENT_LEFT, 310, 15, Color(0.8, 0.8, 1))
	draw_string(font, pos + Vector2(16, 150), "On field: %d   Reserve: %d" % [s.units_on_board(), s.reserve.size()], HORIZONTAL_ALIGNMENT_LEFT, 310, 15, Color(1, 1, 1, 0.7))


func _bar(pos: Vector2, size: Vector2, frac: float, col: Color, text: String) -> void:
	draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(pos, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), col)
	if text != "":
		draw_string(font, pos + Vector2(6, size.y - 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
