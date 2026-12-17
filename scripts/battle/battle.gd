extends Node2D
## Battle view + turn flow for a portrait phone. Rules live in BattleSide; this script only draws,
## animates, handles touch and sequences turns.
##
## The screen is woodcut pixel art on a 180x320 art-pixel grid, scaled 4x to the 720x1280 design
## size (art and palette live in PixelArt). The view keeps its own copy of every piece in `vis`,
## keyed by side and piece id. After each rules change it animates those copies toward what the
## rules now say, then snaps to the rules, so the board always ends up exactly right.
##
## Touch controls:
##   Tap an idle unit to select it. If it is the back unit of its column, tap (or drag to)
##   another column to move it there. With a unit selected, the left button becomes "Dismiss".
##   While dragged, a copy floats above the thumb (where it drops goes by the copy), and a dotted square
##   shows where it will land. Dropped on the enemy's side, it is dismissed.
##   The enemy shows each move first: the piece lifts in a frame and where it will land lights up.
##   Tapping while something animates finishes it at once; on your turn the tap then still counts.
##   Tapping your hero panel opens the pause menu (menu_requested), at any moment.
##
## Saving: at the start of every turn and whenever the player may act, the battle sends a checkpoint
## (both sides' rules state, whose turn, the actions left) for main.gd to save. A battle set up with
## `resume` = a checkpoint picks up from it (see _ready).

signal finished(won: bool, hp_left: int)
signal checkpoint(snap: Dictionary)
signal menu_requested
## The player may act (after the checkpoint), with the number of the player's turn: the campaign cuts its
## scenes in here (main.gd pauses the battle while one plays).
signal player_ready(turn_no: int)

const PX := PixelArt.SCALE ## design units per art pixel
const AW := 180 ## art pixels across
const AH := 320
const W := AW * PX
const H := AH * PX
const CELL := PixelArt.CELL
const TILE := PixelArt.TILE ## a one-cell piece
const BX := 10 ## left edge of both boards
const EF := 145 ## enemy board's front edge (its bottom)
const PF := 155 ## player board's front edge (its top)
const BOARD_W := CELL * BattleSide.COLS
const BOARD_H := CELL * BattleSide.ROWS
const PANEL_Y := [277, 2] ## hero panels: player, enemy
const PANEL_H := 20
const HERO_NUM_Y := [266.0, 36.0] ## where damage to each hero shows: player, enemy
const BTN_Y := 299
const BTN_H := 20 ## 80 design units, a comfortable tap target
const BUTTONS := [[9, 38], [50, 38], [91, 38], [132, 38]] ## x, width: Reinforce, ability, Satchel, End turn
const B_LEFT := 0
const B_ABILITY := 1
const B_SATCHEL := 2
const B_END := 3
const TRAY_W := 80 ## a satchel cell, art pixels (two to a row, 76+ design units tall)
const TRAY_H := 19
## What to tap for an item, by ItemDef.target.
const AIM_TEXT := {"foe_col": "Tap an enemy column", "my_col": "Tap one of your columns",
	"my_banner": "Tap one of your banners", "my_unit": "Tap the unit to move"}
const PLAYER := 0
const ENEMY := 1
const NONE := Vector2i(-1, -1)
const INK := PixelArt.INK

## Animation timings in ms ("Balanced"). anim_speed scales them all.
## "aim": how long the enemy shows its next action (the piece and where it goes) before doing it.
const T := {"select": 80, "move": 150, "land": 70, "flash": 140, "unfurl": 200, "slide": 140,
	"think": 250, "aim": 320, "fuse": 260, "banner": 600, "tick": 110, "windup": 100, "travel": 230,
	"hitstop": 60, "shake": 160, "number": 700, "drain": 360, "dissolve": 150}
## Art pixels between the touch point and the bottom of a dragged piece, so the thumb doesn't hide it.
const HOLD_GAP := 15

## 1 = Balanced, 2 = twice as fast: the settings page's Animation speed.
var anim_speed: float = Profile.anim_speed()

var sides: Array = []
var label := "Battle"
## Sides drawn in the dark colours (PixelArt.DARK): an army that flies no banner. Set before it enters the tree.
var dark := [false, false]
var turn := PLAYER
var actions := 0
var busy := true
var over := false
var won := false
var selected := NONE ## (column, piece index) on the player's board
var dragging := false
var pressing_selected := false
var pressed_btn := -1
var pointer := Vector2(-1, -1) ## last touch position, art pixels
var press_pos := Vector2(-1, -1) ## where the current touch went down
var aim := {} ## the enemy's next action while it is shown: {key, col, to (column, or -1 = dismiss), k}
var banner := "" ## short message shown in the status line
var banner_t := 0.0

## Piece views: key -> {id, side, col, p (copy of the piece), x, y, lift, flash, alpha, unfurl, over, under}
var vis := {}
var loose: Array = [] ## views that already left the board but are still fading out
var disp: Array = [Vector2.ZERO, Vector2.ZERO] ## shown (hp, meter) per side, drained toward the rules
var tweens: Array = []
var skipping := false
var queued: Array = [] ## [pressed, art position] touches that came in while an animation was skipped
var sel_lift := 0.0
var parts: Array = []
var nums: Array = []
var shake_t := 0.0
var shake_dur := 1.0
var shake_mag := 0.0
var shake_off := Vector2i.ZERO
var fx_rng := RandomNumberGenerator.new() ## effects only, so the game's own RNG is untouched
var resume: Dictionary = {} ## a checkpoint to pick up from (set before the battle enters the tree)
var paused := false ## the pause menu is open: animations and input wait
var menu_press := false ## a touch went down on the player's hero panel
var tray := false ## the satchel is open: potions and relic powers (BattleSide.items)
var item_aim := -1 ## the item waiting for its target to be tapped, or -1
var item_pick := NONE ## the Lodestone's unit, once tapped
## The state before the player's last move, dismiss or reinforce this turn, for the Hourglass; using the
## ability or an item clears it.
var undo: Dictionary = {}


func setup(player: BattleSide, enemy: BattleSide, label_: String = "Battle") -> void:
	sides = [player, enemy]
	label = label_


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_center)
	_center()
	for s in 2:
		disp[s] = Vector2(sides[s].hp, sides[s].meter)
	if not resume.is_empty():
		_sync()
		if resume["phase"] == "ready":
			turn = PLAYER
			actions = resume["actions"]
			_set_ready()
		else:
			_start_turn(resume["turn"], resume["turn_seed"])
		return
	for s in sides:
		s.reinforce()
	_flash(label if label == "Battle" else label + " battle")
	await _play_changes() # both armies march onto the field
	_start_turn(PLAYER)


## Keep the 720x1280 layout centred when the phone is taller/wider than 9:16.
func _center() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(maxf(0.0, (vp.x - W) / 2.0), maxf(0.0, (vp.y - H) / 2.0))
	queue_redraw()


# ---------------------------------------------------------------- turn flow

## turn_seed: from a resumed checkpoint; otherwise a new one is drawn from the run's RNG.
func _start_turn(who: int, turn_seed: int = -1) -> void:
	busy = true
	turn = who
	actions = 0
	skipping = false
	queued = []
	undo = {}
	_close_tray()
	_clear_selection()
	_seed_turn(who, turn_seed)
	var ready: Array = sides[who].start_turn()
	await _play_changes() # timers tick (linked formations gain their bonus here)
	var cascades: int = await _settle(who)
	if not ready.is_empty():
		await _announce_links(who, ready)
		await _wait(T["banner"])
	cascades += await _do_strikes(who, ready)
	if _check_over():
		return
	actions = sides[who].actions_per_turn() + cascades
	if who == ENEMY:
		_run_ai()
	else:
		_set_ready()


## Checkpoint before anything moves. The AI breaks ties with the global RNG, so it is seeded here from
## the run's RNG and the seed is saved too: a resumed turn plays out the same way. (A demo skips this.)
func _seed_turn(who: int, turn_seed: int) -> void:
	if turn_seed < 0:
		turn_seed = sides[who].rng.randi()
	seed(turn_seed)
	checkpoint.emit(_snapshot({"turn": who, "phase": "start", "turn_seed": turn_seed}))


func _end_turn() -> void:
	if over:
		return
	_start_turn(1 - turn)


## Call right after a rules action. Animates it, then hands control back (or ends the turn).
## hint: see _play_changes. "move" makes the moved unit hop instead of slide.
func _after_action(r: Dictionary, cost: int = 1, hint: Dictionary = {}) -> void:
	busy = true
	_clear_selection()
	actions -= cost
	var bonus: int = r.get("bonus", 0)
	if bonus > 0:
		actions += bonus
		_flash("%s +%d action%s" % ["Cascade!" if r.get("cascades", 0) > 0 else "Combo!", bonus,
			"s" if bonus > 1 else ""])
	var h := hint.duplicate()
	var side: int = h.get("side", turn)
	h["side"] = side
	var evs: Array = []
	for e in r.get("events", []):
		evs.append([side, e])
	h["events"] = evs
	await _play_changes(h)
	var burns: Array = r.get("burns", [])
	if not burns.is_empty(): # Burning Ranks: the dismissed unit explodes on the foe's board
		var bolts: Array = sides[1 - side].burn_columns(burns)
		if not bolts.is_empty():
			Sound.play("ability")
			await _play_bolts(side, bolts)
			await _play_changes({"side": side, "burst": true})
	if _check_over():
		return
	if actions <= 0:
		_end_turn()
	elif turn == PLAYER:
		_set_ready()


## The player may act again. Touches that came in during a skipped animation are replayed now.
func _set_ready() -> void:
	skipping = false
	busy = false
	if turn == PLAYER and not over:
		checkpoint.emit(_snapshot({"turn": PLAYER, "phase": "ready", "actions": actions}))
		player_ready.emit(sides[PLAYER].side_turns)
	_drain(PLAYER)
	_drain(ENEMY)
	queue_redraw()
	var q := queued
	queued = []
	for e in q:
		if _my_turn() and not paused:
			_touch(e[0], e[1])


## Start of a turn: the holes the enemy's strikes left close (the pieces behind move up), then any matches
## that sets off form. Returns the bonus actions: +1 per match, like any cascade.
func _settle(who: int) -> int:
	var s: BattleSide = sides[who]
	if not s.close_gaps():
		s.settle()
		return 0
	await _play_changes({"side": who})
	Sound.play("drop", 0.8)
	var r := s.settle()
	if r["groups"] == 0:
		return 0
	_flash("Cascade! +%d action%s" % [r["bonus"], "s" if r["bonus"] > 1 else ""])
	var evs: Array = []
	for e in r["events"]:
		evs.append([who, e])
	await _play_changes({"side": who, "events": evs})
	return r["bonus"]


## Linked banners pulse and the status line names the bonus before they charge.
func _announce_links(who: int, ready: Array) -> void:
	var keys: Array = []
	var size := 0
	for rd in ready:
		for p in sides[who].columns[rd[0]]:
			if p["id"] == rd[1] and int(p.get("link", 0)) >= 2:
				keys.append(_key(who, p["id"]))
				size = maxi(size, p["link"])
	if keys.is_empty():
		return
	_flash("Linked charge! +%d%%" % roundi(100.0 * sides[who].link_bonus(size)))
	Sound.play("link")
	var pulse_fn := func(k: float) -> void:
		for key in keys:
			if vis.has(key):
				vis[key]["flash"] = 0.7 * sin(k * PI)
	await _anim(T["flash"] * 2.0, pulse_fn)


## Plays the ready formations' charges. Returns the bonus actions from cascades on the striker's side
## (the gaps the formations leave can set off matches).
func _do_strikes(who: int, ready: Array) -> int:
	var foe: BattleSide = sides[1 - who]
	var bonus := 0
	for rd in ready:
		if foe.hp <= 0 or sides[who].hp <= 0: # walls that hit back can fell the striker
			break
		var res: Dictionary = sides[who].strike(rd[0], rd[1], foe)
		if res.is_empty():
			continue
		await _play_strike(who, _key(who, rd[1]), res)
		bonus += int(res.get("bonus", 0))
	if bonus > 0 and foe.hp > 0:
		_flash("Cascade! +%d action%s" % [bonus, "s" if bonus > 1 else ""])
	return bonus


func _run_ai() -> void:
	while not over and turn == ENEMY and actions > 0:
		skipping = false
		await _wait(T["think"])
		if over or turn != ENEMY:
			return
		var me: BattleSide = sides[ENEMY]
		var act := BattleAI.choose(me, sides[PLAYER], actions)
		match act["type"]:
			"move":
				var pid: int = me.columns[act["a"]].back()["id"]
				await _aim(act["a"], me.columns[act["a"]].size() - 1, act["b"])
				await _after_action(me.move(act["a"], act["b"]), 1, {"move": [act["a"], act["b"], pid]})
			"delete":
				await _aim(act["c"], act["i"], -1)
				await _after_action(me.delete(act["c"], act["i"]))
			"reinforce":
				_flash("Enemy reinforcements")
				await _after_action({}, me.call_reinforcements())
			"ability":
				await _use_ability(ENEMY)
			_:
				_end_turn()
				return


## Shows the enemy's next action before it happens: the piece lifts in a frame, and where it will land
## lights up (or it is marked DISMISS).
func _aim(c: int, i: int, to: int) -> void:
	var p: Dictionary = sides[ENEMY].columns[c][i]
	aim = {"key": _key(ENEMY, p["id"]), "col": c, "to": to, "k": 0.0}
	Sound.play("tap", 0.85)
	await _anim(T["select"], func(k: float) -> void: aim["k"] = k, "out_quad")
	await _wait(T["aim"])
	aim = {}


func _use_ability(who: int) -> void:
	busy = true
	if who == PLAYER:
		undo = {}
	var s: BattleSide = sides[who]
	_flash("%s: %s!" % [s.name, GameData.ABILITIES[s.ability]["name"]])
	Sound.play("ability")
	var res := s.use_ability(sides[1 - who])
	actions += int(res.get("actions", 0))
	_drain(who)
	if res.has("bolts"):
		await _play_bolts(who, res["bolts"])
	await _play_changes({"side": who, "burst": true})
	await _announce_links(who, res.get("ready", []))
	var cascades: int = await _do_strikes(who, res.get("ready", []))
	actions += cascades
	if _check_over():
		return
	if who == PLAYER:
		_set_ready()


## Both sides' rules state plus where the turn stands (see checkpoint).
func _snapshot(at: Dictionary) -> Dictionary:
	var snap := at.duplicate()
	snap["sides"] = [sides[PLAYER].to_dict(), sides[ENEMY].to_dict()]
	return snap


func set_paused(p: bool) -> void:
	paused = p
	menu_press = false
	pressed_btn = -1
	queue_redraw()


func _check_over() -> bool:
	if over:
		return true
	if sides[ENEMY].hp > 0 and sides[PLAYER].hp > 0:
		return false
	over = true
	busy = true
	_finish(sides[ENEMY].hp <= 0)
	return true


func _finish(won_: bool) -> void:
	won = won_
	skipping = false
	queue_redraw()
	Sound.play("win" if won_ else "lose")
	await get_tree().create_timer(1.8).timeout
	finished.emit(won_, sides[PLAYER].hp)


# ---------------------------------------------------------------- input

func _my_turn() -> bool:
	return turn == PLAYER and not busy and not over


func _unhandled_input(event: InputEvent) -> void:
	if paused:
		return
	if event is InputEventMouseMotion:
		pointer = (make_input_local(event) as InputEventMouseMotion).position / PX
		if dragging or pressed_btn >= 0:
			queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or over:
		return
	var pos := (make_input_local(mb) as InputEventMouseButton).position / PX
	pointer = pos
	if _menu_tap(mb.pressed, pos):
		return
	if not _my_turn():
		# Busy: a tap finishes the running animation. On your own turn it still counts afterwards.
		if mb.pressed:
			if not tweens.is_empty():
				skipping = true
			queued = [[true, pos]] if turn == PLAYER else []
		elif not queued.is_empty():
			queued.append([false, pos])
		return
	_touch(mb.pressed, pos)


## A press and release on the player's hero panel opens the pause menu (also during the enemy's turn).
func _menu_tap(pressed: bool, pos: Vector2) -> bool:
	var on := Rect2(BX - 1, PANEL_Y[PLAYER], BOARD_W + 2, PANEL_H).has_point(pos)
	if pressed:
		menu_press = on and not dragging
		return menu_press
	if not menu_press:
		return false
	menu_press = false
	if on:
		Sound.play("tap", 0.8)
		menu_requested.emit()
	return true


func _touch(pressed: bool, pos: Vector2) -> void:
	if pressed:
		press_pos = pos
		pressed_btn = _button_at(pos)
		if pressed_btn < 0 and tray:
			var k := _tray_at(pos)
			if k >= 0:
				_pick_item(k)
			else:
				_close_tray()
		elif pressed_btn < 0 and item_aim >= 0:
			_aim_tap(pos)
		elif pressed_btn < 0:
			var foe_piece := _enemy_piece_at(pos)
			_on_press(_player_cell(pos))
			if not foe_piece.is_empty():
				_say_skill(foe_piece)
	elif pressed_btn >= 0:
		var b := pressed_btn
		pressed_btn = -1
		if _button_at(pos) == b:
			_on_button(b)
	else:
		_on_release(_player_cell(pos), pos)
	queue_redraw()


func _button_at(pos: Vector2) -> int:
	for i in BUTTONS.size():
		var b: Array = BUTTONS[i]
		if Rect2(b[0], BTN_Y, b[1] + 1, BTN_H + 1).has_point(pos):
			return i
	return -1


func _on_button(i: int) -> void:
	Sound.play("tap", 0.8)
	if i != B_SATCHEL:
		_close_tray()
	match i:
		B_LEFT: _on_left_button()
		B_ABILITY: _on_ability()
		B_SATCHEL: _on_satchel()
		B_END: _on_end()


func _on_left_button() -> void:
	if not _my_turn():
		return
	var me: BattleSide = sides[PLAYER]
	if selected != NONE:
		if me.can_delete(selected.x, selected.y):
			Sound.play("break", 1.3)
			_keep_undo()
			_after_action(me.delete(selected.x, selected.y))
		return
	if me.can_reinforce():
		_keep_undo()
		_after_action({}, me.call_reinforcements())


func _on_ability() -> void:
	if not _my_turn() or not sides[PLAYER].can_use_ability():
		return
	_clear_selection()
	await _use_ability(PLAYER)


func _on_end() -> void:
	if _my_turn():
		_end_turn()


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
		if _on_selected(cell):
			pressing_selected = true
			dragging = true
			return
		if cell.x != selected.x and _sel_is_back() and me.can_move(selected.x, cell.x):
			_move(selected.x, cell.x)
			return
	if me.can_delete(cell.x, i):
		_select(cell.x, i)
		_say_skill(me.columns[cell.x][i])
	elif selected != NONE and _sel_is_back() and cell.x != selected.x:
		_flash("No room in that column")
	else:
		_clear_selection()
		if i >= 0:
			_say_skill(me.columns[cell.x][i])


## Tapping a piece (yours or the enemy's) names its troop's special ability in the status line.
func _say_skill(p: Dictionary) -> void:
	var skill: String = p.get("skill", GameData.skill_of(p.get("unit", "")))
	if skill == "":
		return
	var d: Dictionary = GameData.SKILLS[skill]
	_flash("%s: %s" % [d["name"], d["short"]])


## The enemy's piece under an art-pixel position, or an empty Dictionary.
func _enemy_piece_at(pos: Vector2) -> Dictionary:
	var c := floori((pos.x - BX) / CELL)
	var r := floori((EF - pos.y) / CELL) # its rows count up from its front edge
	if c < 0 or c >= BattleSide.COLS or r < 0 or r >= BattleSide.ROWS:
		return {}
	var i: int = sides[ENEMY].piece_index_at(c, r)
	return sides[ENEMY].columns[c][i] if i >= 0 else {}


## Dropping a dragged unit: on another of your columns it moves there (back units only); on the enemy's
## side it is dismissed. Where it drops goes by where the piece floats (above the thumb), not the thumb.
func _on_release(cell: Vector2i, pos: Vector2) -> void:
	var me: BattleSide = sides[PLAYER]
	var live := _drag_live()
	var held := _held_point() if live else pos
	var drop := _drop_col(held) if live else cell.x
	if live and _over_enemy(held):
		if me.can_delete(selected.x, selected.y):
			_keep_undo()
			var r := me.delete(selected.x, selected.y)
			Sound.play("break", 1.3)
			_after_action(r)
	elif pressing_selected and not live and _on_selected(cell):
		_clear_selection() # a tap on the selected piece (either half of a champion) lets it go
	elif dragging and selected != NONE and drop >= 0 and drop != selected.x:
		if me.columns[selected.x][selected.y]["kind"] == "wall":
			_flash("Walls can't move, only be dismissed")
		elif not _sel_is_back():
			_flash("Only the back unit can move")
		elif me.can_move(selected.x, drop):
			_move(selected.x, drop)
		else:
			_flash("No room in that column")
	elif pressing_selected and drop == selected.x:
		_clear_selection()
	dragging = false
	pressing_selected = false


## A selected piece is being dragged, not just tapped: a copy of it floats above the thumb.
func _drag_live() -> bool:
	return _my_turn() and dragging and selected != NONE and pointer.x >= 0.0 \
		and vis.has(_selected_key()) and pointer.distance_to(press_pos) > 4.0


## Where the dragged copy floats: above the touch point, in the column under the thumb (a champion keeps
## the half you hold under it). Art pixels.
func _held_rect() -> Rect2:
	var p: Dictionary = vis[_selected_key()]["p"]
	var half: int = selected.x - int(p.get("col", selected.x))
	var h: float = p["height"] * CELL - 1
	return Rect2(roundf(pointer.x - floorf(TILE / 2.0) - half * CELL), roundf(pointer.y - HOLD_GAP - h), _pw(p), h)


## The point the dragged piece is held at: the middle of the half under the thumb.
func _held_point() -> Vector2:
	var r := _held_rect()
	return Vector2(pointer.x, r.position.y + r.size.y / 2.0)


## Your column a piece held at this point would drop on, or -1 (over the enemy's side, or off the board).
func _drop_col(pt: Vector2) -> int:
	var c := floori((pt.x - BX) / CELL)
	if c < 0 or c >= BattleSide.COLS or pt.y < EF or pt.y > PF + BOARD_H + CELL:
		return -1
	return c


## Is this board cell part of the selected piece?
func _on_selected(cell: Vector2i) -> bool:
	if selected == NONE or cell.x < 0:
		return false
	var me: BattleSide = sides[PLAYER]
	var i := me.piece_index_at(cell.x, cell.y)
	if i < 0 or selected.y >= me.columns[selected.x].size():
		return false
	return me.columns[cell.x][i]["id"] == me.columns[selected.x][selected.y]["id"]


## Is this art-pixel position over the enemy's half (its board or panel), the dismiss drop zone?
func _over_enemy(pos: Vector2) -> bool:
	return pos.y >= 0.0 and pos.y < EF and pos.x >= BX - 1 and pos.x <= BX + BOARD_W


func _move(a: int, b: int) -> void:
	var me: BattleSide = sides[PLAYER]
	var pid: int = me.columns[a].back()["id"]
	_keep_undo()
	_after_action(me.move(a, b), 1, {"move": [a, b, pid]})


# ---------------------------------------------------------------- the satchel

## The Hourglass can take back the action about to be made.
func _keep_undo() -> void:
	undo = _snapshot({"actions": actions})


func _on_satchel() -> void:
	if not _my_turn():
		return
	if tray or item_aim >= 0:
		_close_tray()
		return
	if sides[PLAYER].items.is_empty():
		_flash("Your satchel is empty")
		return
	_clear_selection()
	tray = true


func _close_tray() -> void:
	tray = false
	item_aim = -1
	item_pick = NONE
	queue_redraw()


## A tap on the satchel's item k: used at once, or waiting for its target.
func _pick_item(k: int) -> void:
	var me: BattleSide = sides[PLAYER]
	var d := GameData.item(me.items[k]["id"])
	if me.items[k]["used"]:
		_flash("%s: used this battle" % d.name)
	elif d.use == "undo" and undo.is_empty():
		_flash("Nothing to take back yet")
	elif not me.can_use_item(k, sides[ENEMY]):
		_flash("%s: nothing to do now" % d.name)
	elif d.target == "":
		_use_item(k)
	else:
		tray = false
		item_aim = k
		item_pick = NONE
		banner_t = 0.0 # the status line asks for the target
		Sound.play("tap")
	queue_redraw()


## Waiting for an item's target: a tap on one uses the item, anywhere else puts it back in the satchel.
func _aim_tap(pos: Vector2) -> void:
	var me: BattleSide = sides[PLAYER]
	var k := item_aim
	var targets := me.item_targets(k, sides[ENEMY])
	var cell := _player_cell(pos)
	match GameData.item(me.items[k]["id"]).target:
		"foe_col":
			var c := floori((pos.x - BX) / CELL)
			if pos.y >= EF - BOARD_H and pos.y < EF and targets.has(c):
				_use_item(k, c)
				return
		"my_col":
			if cell != NONE and targets.has(cell.x):
				_use_item(k, cell.x)
				return
		"my_banner":
			if cell != NONE:
				var i := me.piece_index_at(cell.x, cell.y)
				if i >= 0 and targets.has(me.columns[cell.x][i]["id"]):
					_use_item(k, me.columns[cell.x][i]["id"])
					return
		"my_unit": # the Lodestone: the unit, then where it goes
			if cell != NONE and item_pick == NONE:
				var i := me.piece_index_at(cell.x, cell.y)
				if targets.has([cell.x, i]):
					item_pick = Vector2i(cell.x, i)
					banner_t = 0.0
					Sound.play("tap")
					queue_redraw()
					return
			elif cell != NONE and me.lodestone_to(item_pick.x, item_pick.y).has(cell.x):
				_use_item(k, [item_pick.x, item_pick.y, cell.x])
				return
	_close_tray()
	_flash("Back in the satchel")


## Uses a potion or relic power (BattleSide.use_item). It costs no action. The Hourglass takes back the
## last move, dismiss or reinforce instead.
func _use_item(k: int, target: Variant = null) -> void:
	var me: BattleSide = sides[PLAYER]
	var d := GameData.item(me.items[k]["id"])
	var hint := {"burst": true}
	if d.use == "lodestone":
		hint = {"move": [target[0], target[2], me.columns[target[0]][target[1]]["id"]]}
	_close_tray()
	busy = true
	if d.use == "undo":
		await _undo(k)
		return
	undo = {}
	_flash("%s!" % d.name)
	Sound.play("ability")
	var res := me.use_item(k, sides[ENEMY], target)
	if res.has("heal"):
		_number(BX + BOARD_W / 2.0, HERO_NUM_Y[PLAYER], "+%d" % int(res["heal"]), true)
		_drain(PLAYER)
	if res.has("bolts"):
		await _play_bolts(PLAYER, res["bolts"])
	if res.has("actions"):
		actions += int(res["actions"])
		_flash("%s: +%d actions" % [d.name, int(res["actions"])])
	_drain(PLAYER)
	if res.has("ready"): # the War Bell: the banner charges now
		await _play_changes({"side": PLAYER})
		actions += await _do_strikes(PLAYER, res["ready"])
		if _check_over():
			return
		_set_ready()
		return
	await _after_action(res, 0, hint)


## A blow from outside the rules, for the campaign's story (Hadrik's stand, Chapters "do"): the enemy's
## charging elite or champion that strikes soonest (else any banner of theirs) is destroyed where it stands, as
## if burned, and the player goes on. Called while the player may act.
func stand(say: String) -> void:
	var foe: BattleSide = sides[ENEMY]
	var e: Array = []
	for k in [[1, false], [1, true], [99, false], [99, true]]:
		e = foe.charging_soon(k[0], k[1])
		if not e.is_empty():
			break
	if e.is_empty() or over:
		return
	busy = true
	undo = {}
	_clear_selection()
	_flash(say)
	Sound.play("ability")
	var p: Dictionary = e[1]
	var dmg := BattleSide.toughness(p)
	foe.knock_out(e[0], p)
	await _play_bolts(PLAYER, [{"col": e[0], "id": p["id"], "dmg": dmg}])
	await _play_changes({"side": PLAYER, "burst": true})
	if not _check_over():
		_set_ready()


## The Hourglass: both sides go back to how they stood before the last action, and its actions return.
func _undo(k: int) -> void:
	var snap := undo
	undo = {}
	sides[PLAYER] = BattleSide.from_dict(snap["sides"][0], sides[PLAYER].rng)
	sides[ENEMY] = BattleSide.from_dict(snap["sides"][1], sides[ENEMY].rng)
	sides[PLAYER].items[k]["used"] = true
	actions = int(snap["actions"])
	_flash("Hourglass: the last action is undone")
	Sound.play("ability")
	await _play_changes({"side": PLAYER})
	_drain(PLAYER)
	_drain(ENEMY)
	_set_ready()


## The satchel's cell under an art-pixel position (an index into the items), or -1.
func _tray_at(pos: Vector2) -> int:
	for k in sides[PLAYER].items.size():
		if _tray_cell(k).has_point(pos):
			return k
	return -1


## Where item k sits in the open satchel: two to a row, just above your hero's panel.
func _tray_cell(k: int) -> Rect2:
	var n: int = sides[PLAYER].items.size()
	var rows_ := ceili(n / 2.0)
	var top := PANEL_Y[PLAYER] - 3 - rows_ * (TRAY_H + 2)
	return Rect2(BX + (k % 2) * (TRAY_W + 2), top + (k / 2) * (TRAY_H + 2), TRAY_W, TRAY_H)


func _select(c: int, i: int) -> void:
	selected = Vector2i(c, i)
	dragging = true
	sel_lift = 0.0
	Sound.play("tap")
	_start_tween(T["select"], func(k: float) -> void: sel_lift = k, "out_quad")


func _clear_selection() -> void:
	selected = NONE
	dragging = false
	pressing_selected = false
	sel_lift = 0.0
	queue_redraw()


## Board cell under an art-pixel position, or NONE.
func _player_cell(pos: Vector2) -> Vector2i:
	var c := floori((pos.x - BX) / CELL)
	var r := floori((pos.y - PF) / CELL)
	if c < 0 or c >= BattleSide.COLS or r < 0 or r >= BattleSide.ROWS:
		return NONE
	return Vector2i(c, r)


func _flash(text: String) -> void:
	if over:
		return
	banner = text
	banner_t = 1.2
	queue_redraw()


# ---------------------------------------------------------------- animation runner

static func _ease(name: String, k: float) -> float:
	match name:
		"out_cubic":
			return 1.0 - pow(1.0 - k, 3.0)
		"in_quad":
			return k * k
		"out_quad":
			return 1.0 - (1.0 - k) * (1.0 - k)
		"in_out_quad":
			return 2.0 * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 2.0) / 2.0
	return k


## Runs fn(eased progress 0..1) over ms (scaled by anim_speed) without waiting for it.
func _start_tween(ms: float, fn: Callable, ease_name: String = "") -> Dictionary:
	var tw := {"t": 0.0, "dur": ms / 1000.0 / anim_speed, "fn": fn, "ease": ease_name, "done": false}
	if skipping or tw["dur"] <= 0.0:
		fn.call(1.0)
		tw["done"] = true
		return tw
	fn.call(0.0)
	tweens.append(tw)
	return tw


## Same, and waits until it has finished. While skipping, returns at once.
func _anim(ms: float, fn: Callable, ease_name: String = "") -> void:
	var tw := _start_tween(ms, fn, ease_name)
	while not tw["done"]:
		await get_tree().process_frame


func _wait(ms: float) -> void:
	await _anim(ms, func(_k: float) -> void: pass)


func _process(delta: float) -> void:
	if paused:
		return
	var live := dragging or pressed_btn >= 0 or banner_t > 0.0 or shake_t > 0.0 \
		or not tweens.is_empty() or not parts.is_empty() or not nums.is_empty()
	if not tweens.is_empty():
		for tw in tweens.duplicate():
			tw["t"] += delta
			var k := 1.0 if skipping else minf(1.0, tw["t"] / tw["dur"])
			tw["fn"].call(_ease(tw["ease"], k))
			if k >= 1.0:
				tw["done"] = true
		tweens = tweens.filter(func(tw): return not tw["done"])
	banner_t -= delta
	var dt := delta * anim_speed
	for q in parts:
		q["life"] -= dt
		q["x"] += q["vx"] * dt
		q["y"] += q["vy"] * dt
		q["vy"] += 325.0 * dt
	parts = parts.filter(func(q): return q["life"] > 0.0)
	for n in nums:
		n["life"] -= dt
		var k: float = 1.0 - n["life"] / n["max"]
		n["y"] = n["y0"] - (12.0 if n["big"] else 8.0) * _ease("out_cubic", minf(1.0, k * 1.6))
	nums = nums.filter(func(n): return n["life"] > 0.0)
	if shake_t > 0.0:
		shake_t -= dt
		var m := maxf(0.0, shake_t / shake_dur) * shake_mag
		shake_off = Vector2i(roundi(fx_rng.randf_range(-m, m)), roundi(fx_rng.randf_range(-m, m)))
	else:
		shake_off = Vector2i.ZERO
	if live:
		queue_redraw()


func _shake(ms: float, mag: float) -> void:
	shake_t = ms / 1000.0
	shake_dur = shake_t
	shake_mag = mag


func _number(x: float, y: float, text: String, big: bool) -> void:
	var life: float = T["number"] * (1.0 if big else 0.7) / 1000.0
	nums.append({"x": x, "y0": y, "y": y, "text": text, "big": big, "life": life, "max": life})


func _burst(v: Dictionary, n: int) -> void:
	var p: Dictionary = v["p"]
	var c: Color = INK if p["kind"] == "wall" else PixelArt.team(_hue(v["side"], p["color"]))
	var w := _pw(p)
	_burst_at(v["x"], v["y"], p["height"] * CELL, n * w / TILE, c, w)


func _burst_at(x: float, y: float, h: float, n: int, c: Color, w: float = TILE) -> void:
	for i in n:
		parts.append({"x": x + 2.0 + fx_rng.randf() * (w - 4.0), "y": y + 2.0 + fx_rng.randf() * maxf(1.0, h - 4.0),
			"vx": fx_rng.randf_range(-75.0, 75.0), "vy": -38.0 - fx_rng.randf() * 88.0,
			"life": 0.32 + fx_rng.randf() * 0.2, "max": 0.52, "c": c})


## Ease the shown HP and meter of a side toward the rules (doesn't block).
func _drain(s: int) -> void:
	var from: Vector2 = disp[s]
	var to := Vector2(sides[s].hp, sides[s].meter)
	if from == to:
		return
	_start_tween(T["drain"], func(k: float) -> void: disp[s] = from.lerp(to, k), "out_quad")


# ---------------------------------------------------------------- view model

static func _key(side: int, id: int) -> int:
	return id * 2 + side


## A piece's width in art pixels (TILE, or CELL + TILE for a champion).
static func _pw(p: Dictionary) -> int:
	return CELL * int(p.get("width", 1)) - 1


func _slot(side: int, col: int, row: int, h: int) -> Vector2:
	var x := BX + col * CELL
	if side == PLAYER:
		return Vector2(x, PF + row * CELL)
	return Vector2(x, EF - (row + h) * CELL)


## key -> [side, col, row, piece] for everything on both boards right now (a champion at its left
## column; holes are just empty board).
func _layout() -> Dictionary:
	var out := {}
	for s in 2:
		var side: BattleSide = sides[s]
		var rw := side.rows()
		for c in BattleSide.COLS:
			for i in side.columns[c].size():
				var p: Dictionary = side.columns[c][i]
				if p["kind"] == "hole" or (BattleSide.is_wide(p) and p["col"] != c):
					continue
				out[_key(s, p["id"])] = [s, c, rw[c][i], p]
	return out


func _new_view(e: Array) -> Dictionary:
	var p: Dictionary = e[3]
	var at := _slot(e[0], e[1], e[2], p["height"])
	return {"id": p["id"], "side": e[0], "col": e[1], "p": p.duplicate(), "x": at.x, "y": at.y,
		"lift": 0.0, "flash": 0.0, "alpha": 1.0, "unfurl": 1.0, "over": false, "under": false}


## Snap the view to the rules: every piece at its slot with fresh numbers, nothing fading.
func _sync() -> void:
	var lay := _layout()
	var next := {}
	for k in lay:
		var e: Array = lay[k]
		var v: Dictionary = vis[k] if vis.has(k) else _new_view(e)
		var at := _slot(e[0], e[1], e[2], e[3]["height"])
		v["col"] = e[1]
		v["p"] = (e[3] as Dictionary).duplicate()
		v["x"] = at.x
		v["y"] = at.y
		v["lift"] = 0.0
		v["flash"] = 0.0
		v["alpha"] = 1.0
		v["unfurl"] = 1.0
		v["over"] = false
		v["under"] = false
		next[k] = v
	vis = next
	loose.clear()
	queue_redraw()


## Animates the board from what the view shows to what the rules now say, then snaps to the rules.
## hint: "side" (who acted), "move" [from col, to col, piece id], "events" [[side, event], ...] from
## BattleSide.resolve, "burst" (pieces that left were destroyed, not dismissed).
func _play_changes(hint: Dictionary = {}) -> void:
	var lay := _layout()
	var mv: Array = hint.get("move", [])
	if not mv.is_empty():
		var mk := _key(hint.get("side", turn), mv[2])
		if vis.has(mk):
			await _hop(vis[mk], mv[1], lay.get(mk, []))

	# Matches: the units flash, then a banner unfurls (or a wall sets) over them.
	var members: Array = []
	var born: Array = []
	var fusers: Array = [] ## [unit view, key of the banner it fuses into]
	var fused: Array = [] ## [banner key, power it gained]
	for se in hint.get("events", []):
		var side: int = se[0]
		var e: Dictionary = se[1]
		if e["type"] == "fusion":
			for id in e["from"]:
				if vis.has(_key(side, id)):
					fusers.append([vis[_key(side, id)], _key(side, e["into"])])
			fused.append([_key(side, e["into"]), int(e["gain"])])
			continue
		var nk := _key(side, e["id"])
		if not lay.has(nk) or vis.has(nk):
			continue
		var v := _new_view(lay[nk])
		var top := INF
		var lx := INF
		for id in e["from"]:
			var fk := _key(side, id)
			if vis.has(fk):
				var m: Dictionary = vis[fk]
				members.append(m)
				lx = minf(lx, m["x"])
				top = minf(top, m["y"])
		if top < INF:
			v["x"] = lx
			v["y"] = top
		if e["type"] == "formation":
			v["unfurl"] = 0.0
		else:
			v["alpha"] = 0.0
		born.append(v)
	for v in born:
		if v["p"]["kind"] == "formation":
			Sound.play("form", 0.8 if v["p"].get("elite", false) else 1.0)
		else:
			Sound.play("wall")
	var flashing: Array = members.duplicate()
	for fu in fusers:
		flashing.append(fu[0])
	if not flashing.is_empty():
		var flash_fn := func(k: float) -> void:
			for m in flashing:
				m["flash"] = 0.85 * sin(k * PI / 2.0)
		await _anim(T["flash"], flash_fn, "out_quad")
	if not born.is_empty():
		for m in members:
			vis.erase(_key(m["side"], m["id"]))
			m["under"] = true
			loose.append(m)
		for v in born:
			vis[_key(v["side"], v["id"])] = v
		var unfurl_fn := func(k: float) -> void:
			for m in members:
				m["alpha"] = 1.0 - k
				m["flash"] = 0.85 * (1.0 - k)
			for v in born:
				if v["p"]["kind"] == "formation":
					v["unfurl"] = k
				else:
					v["alpha"] = k
					v["flash"] = 0.85 * (1.0 - k)
		await _anim(T["unfurl"], unfurl_fn, "out_quad")
		loose.clear()

	# Fusion: the new banner's units fly into the banner they join, which flashes with what it gained.
	if not fusers.is_empty():
		var flights: Array = [] ## [view, from, to]
		for fu in fusers:
			var m: Dictionary = fu[0]
			vis.erase(_key(m["side"], m["id"]))
			loose.append(m)
			if vis.has(fu[1]):
				var to: Dictionary = vis[fu[1]]
				flights.append([m, Vector2(m["x"], m["y"]), Vector2(to["x"], to["y"] + CELL)])
		Sound.play("link", 0.8)
		var fly_fn := func(k: float) -> void:
			for fl in flights:
				var pos: Vector2 = (fl[1] as Vector2).lerp(fl[2], k)
				fl[0]["x"] = pos.x
				fl[0]["y"] = pos.y
				fl[0]["alpha"] = 1.0 - k * k
		await _anim(T["fuse"], fly_fn, "in_quad")
		loose.clear()
		var fronts: Array = []
		var total := 0
		for fz in fused:
			if not vis.has(fz[0]):
				continue
			var v: Dictionary = vis[fz[0]]
			if lay.has(fz[0]):
				v["p"] = (lay[fz[0]][3] as Dictionary).duplicate()
			_number(v["x"] + _pw(v["p"]) / 2.0, v["y"] + 18.0, "+%d" % fz[1], true)
			fronts.append(v)
			total += fz[1]
		_flash("Fusion! +%d power" % total)
		Sound.play("form", 1.3)
		var glow_fn := func(k: float) -> void:
			for v in fronts:
				v["flash"] = 0.8 * sin(k * PI)
		await _anim(T["flash"] * 2.0, glow_fn)

	# Pieces that left the board fade out; changed strengths and timers flash.
	var gone: Array = []
	var bumped: Array = []
	var ticked: Array = []
	for k in vis.keys():
		var v: Dictionary = vis[k]
		if not lay.has(k):
			gone.append(v)
			continue
		var now: Dictionary = lay[k][3]
		var was: Dictionary = v["p"]
		var dv := BattleSide.toughness(now) - BattleSide.toughness(was)
		if dv != 0:
			_number(v["x"] + _pw(now) / 2.0, v["y"] + 5.0, ("+%d" if dv > 0 else "%d") % dv, false)
			bumped.append(v)
			if dv > 0 and now["kind"] == "wall":
				Sound.play("wall", 0.85) # a wall merged into this one
		elif now.get("turns", 0) != was.get("turns", 0):
			ticked.append(v)
		v["p"] = now.duplicate()
	if not (gone.is_empty() and bumped.is_empty() and ticked.is_empty()):
		for v in gone:
			vis.erase(_key(v["side"], v["id"]))
			loose.append(v)
			if hint.get("burst", false):
				_burst(v, 10)
		var pulse: Array = bumped + ticked
		var fade_fn := func(k: float) -> void:
			for v in gone:
				v["alpha"] = 1.0 - k
				v["flash"] = 0.5 * (1.0 - k)
			for v in pulse:
				v["flash"] = 0.6 * sin(k * PI)
		var quick := gone.is_empty() and bumped.is_empty()
		await _anim(T["tick"] if quick else T["dissolve"], fade_fn)
		loose.clear()

	# Everything slides to its sorted place; new arrivals march in from the back.
	var moves: Array = [] ## [view, from, to, is new]
	var any_new := false
	for k in lay:
		var e: Array = lay[k]
		var to := _slot(e[0], e[1], e[2], e[3]["height"])
		if vis.has(k):
			var v: Dictionary = vis[k]
			if not is_equal_approx(v["x"], to.x) or not is_equal_approx(v["y"], to.y):
				moves.append([v, Vector2(v["x"], v["y"]), to, false])
		else:
			var v := _new_view(e)
			v["alpha"] = 0.0
			vis[k] = v
			moves.append([v, to + Vector2(0, CELL if e[0] == PLAYER else -CELL), to, true])
			any_new = true
	if not moves.is_empty():
		var slide_fn := func(k: float) -> void:
			for m in moves:
				var v: Dictionary = m[0]
				var t := _ease("out_cubic" if m[3] else "in_out_quad", k)
				var p: Vector2 = (m[1] as Vector2).lerp(m[2], t)
				v["x"] = p.x
				v["y"] = p.y
				if m[3]:
					v["alpha"] = t
		await _anim(T["move"] if any_new else T["slide"], slide_fn)
	_sync()


## A moved unit hops to the back of its new column. `at` is its layout entry once it has moved (empty
## if it merged into a match on landing).
func _hop(v: Dictionary, to_col: int, at: Array = []) -> void:
	var to: Vector2
	if at.is_empty():
		var row := 0
		for k in vis:
			var o: Dictionary = vis[k]
			if o["side"] == v["side"] and o["col"] == to_col and o["id"] != v["id"]:
				row += o["p"]["height"]
		to = _slot(v["side"], to_col, row, v["p"]["height"])
	else:
		to_col = at[1]
		to = _slot(at[0], at[1], at[2], at[3]["height"])
	var from := Vector2(v["x"], v["y"])
	v["col"] = to_col
	v["over"] = true
	var hop_fn := func(k: float) -> void:
		var p := from.lerp(to, k)
		v["x"] = p.x
		v["y"] = p.y
		v["lift"] = roundf(sin(k * PI) * 5.0)
	await _anim(T["move"], hop_fn, "out_cubic")
	Sound.play("drop")
	var land_fn := func(k: float) -> void:
		v["lift"] = -roundf(sin(k * PI))
	await _anim(T["land"], land_fn)
	v["lift"] = 0.0
	v["over"] = false


## One formation charges: wind-up, then along its column (a champion along both of its columns) through
## whatever stands there (a hit-stop at each impact) and into the hero if power is left. The rules have
## already resolved the strike: `res` is its log, and res.hits the pieces it met, nearest first.
func _play_strike(who: int, fkey: int, res: Dictionary) -> void:
	var evs: Array = []
	for e in res.get("events", []):
		evs.append([who, e])
	if not vis.has(fkey):
		await _play_changes({"events": evs})
		return
	var f: Dictionary = vis[fkey]
	var up := who == PLAYER
	f["over"] = true
	var y0: float = f["y"]
	var lean := 4.0 if up else -4.0
	Sound.play("charge")
	var wind_fn := func(k: float) -> void:
		f["y"] = y0 + lean * k
		f["flash"] = 0.35 * k
	await _anim(T["windup"], wind_fn, "out_quad")
	f["flash"] = 0.0

	var fh: float = f["p"]["height"] * CELL ## the banner's length (3 cells, or 2 for an elite or champion)
	var fw := _pw(f["p"])
	var hero_y := float(PANEL_Y[ENEMY] + PANEL_H) if up else PANEL_Y[PLAYER] + 1.0 - fh ## where it meets the hero panel
	var speed := absf(float(f["y"]) - hero_y) / float(T["travel"])
	var left: int = f["p"]["power"]
	var first := true
	for h in res.get("hits", []):
		var tk := _key(1 - who, h["id"])
		if not vis.has(tk):
			continue
		var t: Dictionary = vis[tk]
		var stop: float = t["y"] + t["p"]["height"] * CELL if up else t["y"] - fh
		await _glide(f, stop, speed, first)
		first = false
		var hit: int = h["dmg"]
		left -= int(h.get("cost", hit)) # skills can make a hit cost less (or more) power than it deals
		f["p"]["power"] = left
		_number(t["x"] + _pw(t["p"]) / 2.0, t["y"] + 5.0, "-%d" % hit, false)
		if h["kill"]:
			vis.erase(tk)
			_burst(t, 14 if t["p"]["kind"] == "wall" else 10)
			Sound.play("break", 0.8 if t["p"]["kind"] == "wall" else 1.0)
		else:
			BattleSide.damage(t["p"], hit)
			t["flash"] = 0.6
			Sound.play("hit")
		_shake(T["shake"] * 0.5, 1.0)
		f["flash"] = 0.6
		await _wait(T["hitstop"])
		f["flash"] = 0.0
		t["flash"] = 0.0
	if left > 0:
		await _glide(f, hero_y, speed, first)
		_number(f["x"] + fw / 2.0, HERO_NUM_Y[ENEMY] if up else HERO_NUM_Y[PLAYER], "-%d" % int(res.get("hero_main", left)), true)
		_shake(T["shake"], 2.0 if fw <= TILE else 3.0)
		Sound.play("hero")
		_burst_at(f["x"], hero_y - 6.0 if up else PANEL_Y[PLAYER] - 9.0, 12.0, 12 if fw <= TILE else 20,
			PixelArt.team(_hue(who, f["p"]["color"])), fw)
		_drain(1 - who)
		f["flash"] = 0.8
		await _wait(T["hitstop"] * 2)
	for sd in res.get("sides", []):
		await _play_side(who, sd, _hue(who, f["p"]["color"]))
	if int(res.get("thorns", 0)) > 0: # the walls it struck hit back at its hero (Ilsa's passive)
		_flash("The walls strike back!")
		_number(f["x"] + fw / 2.0, HERO_NUM_Y[PLAYER] if up else HERO_NUM_Y[ENEMY], "-%d" % int(res["thorns"]), true)
		Sound.play("hit", 0.8)
		_shake(T["shake"] * 0.5, 1.0)
		await _wait(T["hitstop"] * 2)
	_drain(who)
	var fl0: float = f["flash"]
	var fade_fn := func(k: float) -> void:
		f["alpha"] = 1.0 - k
		f["flash"] = fl0 * (1.0 - k)
	await _anim(T["dissolve"], fade_fn)
	vis.erase(fkey)
	await _play_changes({"events": evs})


## Firestorm and Shield Bash: fire falls (or a wall strikes) on each column in turn, onto the first piece
## in it or onto the hero. The rules have done it already; _play_changes then shows what each lost and
## what was destroyed.
func _play_bolts(who: int, bolts: Array) -> void:
	var up := who == PLAYER
	for b in bolts:
		var x := float(BX + int(b["col"]) * CELL)
		var fk := _key(who, int(b.get("from", 0)))
		var bash: bool = b.has("from") and vis.has(fk)
		if bash: # the wall lunges at the enemy and flashes
			var w: Dictionary = vis[fk]
			var wy: float = w["y"]
			var lunge := func(k: float) -> void:
				w["y"] = wy + (-3.0 if up else 3.0) * sin(k * PI)
				w["flash"] = 0.6 * sin(k * PI)
			Sound.play("charge", 1.2)
			await _anim(T["windup"], lunge)
		var tk := _key(1 - who, int(b["id"]))
		var y := 12.0 if up else PANEL_Y[PLAYER] - 9.0
		if int(b["id"]) != 0 and vis.has(tk):
			var t: Dictionary = vis[tk]
			y = t["y"]
			t["flash"] = 0.8
			Sound.play("hit", 1.2)
		else:
			_number(x + TILE / 2.0, HERO_NUM_Y[1 - who], "-%d" % int(b["dmg"]), true)
			Sound.play("hero", 1.2)
		_burst_at(x, y, 12.0, 14, PixelArt.STONE if bash else PixelArt.GOLD)
		_burst_at(x, y, 12.0, 8, INK if bash else PixelArt.RUBRIC)
		_shake(T["shake"] * 0.5, 1.5)
		await _wait(T["hitstop"] * 2)
	_drain(1 - who)


## Two heads: the champion's blow also lands down a column beside it. A shock runs from the front of that
## column through what it hits and into the hero if any power is left.
func _play_side(who: int, sd: Dictionary, color: int) -> void:
	var up := who == PLAYER
	var x := float(BX + int(sd["col"]) * CELL)
	_burst_at(x, EF - 8.0 if up else PF + 2.0, 6.0, 10, PixelArt.team(color))
	Sound.play("charge", 1.3)
	await _wait(T["hitstop"])
	for h in sd["hits"]:
		var tk := _key(1 - who, h["id"])
		if not vis.has(tk):
			continue
		var t: Dictionary = vis[tk]
		_number(t["x"] + _pw(t["p"]) / 2.0, t["y"] + 5.0, "-%d" % h["dmg"], false)
		if h["kill"]:
			vis.erase(tk)
			_burst(t, 10)
			Sound.play("break", 1.1)
		else:
			BattleSide.damage(t["p"], h["dmg"])
			t["flash"] = 0.6
			Sound.play("hit", 1.1)
		_shake(T["shake"] * 0.5, 1.0)
		await _wait(T["hitstop"])
		t["flash"] = 0.0
	if int(sd["hero_dmg"]) > 0:
		_number(x + TILE / 2.0, HERO_NUM_Y[ENEMY] if up else HERO_NUM_Y[PLAYER], "-%d" % sd["hero_dmg"], true)
		_burst_at(x, 12.0 if up else PANEL_Y[PLAYER] - 9.0, 12.0, 10, PixelArt.team(color))
		Sound.play("hero", 1.1)
		_shake(T["shake"], 2.0)
		_drain(1 - who)
		await _wait(T["hitstop"] * 2)


func _glide(f: Dictionary, to_y: float, speed: float, first: bool) -> void:
	var from: float = f["y"]
	var glide_fn := func(k: float) -> void:
		f["y"] = lerpf(from, to_y, k)
	await _anim(absf(from - to_y) / maxf(speed, 0.001), glide_fn, "in_quad" if first else "")


# ---------------------------------------------------------------- drawing (art-pixel coordinates)

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)


func _frame(x: float, y: float, w: float, h: float, c: Color) -> void:
	_rect(x, y, w, 1, c)
	_rect(x, y + h - 1, w, 1, c)
	_rect(x, y + 1, 1, h - 2, c)
	_rect(x + w - 1, y + 1, 1, h - 2, c)


func _tex(t: Texture2D, x: float, y: float, mod: Color = Color.WHITE, sc: int = 1) -> void:
	draw_texture_rect(t, Rect2(x * PX, y * PX, t.get_width() * PX * sc, t.get_height() * PX * sc), false, mod)


static func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


## Pixel text; returns its width. opts: big, outline (Color), first (Color of the first letter),
## alpha, scale, split_x + split_col (pixels from split_x rightward use split_col).
func _text(s: String, x: float, y: float, col: Color, opts: Dictionary = {}) -> int:
	s = s.to_upper()
	var big: bool = opts.get("big", false)
	var sc: int = opts.get("scale", 1)
	var a: float = opts.get("alpha", 1.0)
	var adv := (6 if big else 4) * sc
	if opts.has("outline"):
		var oc := _a(opts["outline"], a)
		for k in s.length():
			var g := PixelArt.glyph(s[k], big, true)
			if g != null:
				_tex(g, x + k * adv - sc, y - sc, oc, sc)
	var split: float = opts.get("split_x", INF)
	for k in s.length():
		var g := PixelArt.glyph(s[k], big)
		if g == null:
			continue
		var c: Color = opts["first"] if k == 0 and opts.has("first") else col
		var gx := x + k * adv
		var gw := g.get_width() * sc
		var gh := g.get_height() * sc
		if gx >= split:
			c = opts["split_col"]
		elif gx + gw > split:
			var cut := split - gx
			draw_texture_rect_region(g, Rect2(gx * PX, y * PX, cut * PX, gh * PX),
				Rect2(0, 0, cut / sc, g.get_height()), _a(c, a))
			draw_texture_rect_region(g, Rect2((gx + cut) * PX, y * PX, (gw - cut) * PX, gh * PX),
				Rect2(cut / sc, 0, (gw - cut) / sc, g.get_height()), _a(opts["split_col"], a))
			continue
		_tex(g, gx, y, _a(c, a), sc)
	return PixelArt.text_width(s, big) * sc


func _draw() -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), PixelArt.BG)
	draw_set_transform(Vector2(shake_off) * PX)
	_draw_board(ENEMY)
	_draw_board(PLAYER)
	var me: BattleSide = sides[PLAYER]
	var live := _drag_live()
	var held := _held_point() if live else Vector2(-1, -1)
	if _my_turn() and _sel_is_back():
		for c in BattleSide.COLS:
			if me.can_move(selected.x, c):
				_rect(BX + c * CELL, PF, TILE, BOARD_H, _a(PixelArt.SELECT, 0.12))
	if item_aim >= 0 and _my_turn():
		_draw_item_aim()
	if live: # the enemy's side is the dismiss drop zone; on a column it can move to, where it will land
		_rect(BX, EF - BOARD_H, BOARD_W, BOARD_H, _a(PixelArt.RUBRIC, 0.18 if _over_enemy(held) else 0.07))
		var drop := _drop_col(held)
		if drop >= 0 and drop != selected.x and _sel_is_back() and me.can_move(selected.x, drop):
			_draw_drop(PLAYER, selected.x, drop)
	if not aim.is_empty() and aim["to"] >= 0:
		_rect(BX + aim["to"] * CELL, EF - BOARD_H, TILE, BOARD_H, _a(PixelArt.SELECT, 0.12 * aim["k"]))
		_draw_drop(ENEMY, aim["col"], aim["to"], aim["k"])
	var sk := _selected_key()
	for v in loose:
		if v["under"]:
			_draw_view(v, sk)
	for k in vis:
		if not vis[k]["over"]:
			_draw_view(vis[k], sk)
	_draw_panel(ENEMY)
	_draw_panel(PLAYER)
	_draw_buttons()
	if tray and not over:
		_draw_tray()
	if not over:
		_draw_status()
	for k in vis:
		if vis[k]["over"]:
			_draw_view(vis[k], sk)
	for v in loose:
		if not v["under"]:
			_draw_view(v, sk)
	if live: # the held copy floats above the thumb
		var r := _held_rect()
		var hp: Dictionary = vis[sk]["p"]
		if hp["kind"] == "wall":
			_draw_wall(hp, r.position.x, r.position.y, 0.9, 0.0)
		else:
			_draw_unit(hp, r.position.x, r.position.y, 0.9, 0.0, PLAYER)
		_frame(r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2, PixelArt.SELECT)
		if _over_enemy(held):
			_text("DISMISS", roundf(r.get_center().x - PixelArt.text_width("DISMISS") / 2.0),
				r.position.y - 7.0, PixelArt.PAPER, {"outline": PixelArt.RUBRIC})
	if not aim.is_empty() and aim["to"] < 0 and vis.has(aim["key"]):
		var v: Dictionary = vis[aim["key"]]
		_text("DISMISS", roundf(v["x"] + _pw(v["p"]) / 2.0 - PixelArt.text_width("DISMISS") / 2.0),
			roundf(v["y"] + v["p"]["height"] * CELL / 2.0 - 3.0), PixelArt.PAPER,
			{"outline": PixelArt.RUBRIC, "alpha": aim["k"]})
	for q in parts:
		_rect(roundf(q["x"]), roundf(q["y"]), 1, 1, _a(q["c"], minf(1.0, q["life"] / q["max"] * 2.0)))
	for n in nums:
		var s: String = n["text"]
		var big: bool = n["big"]
		var a := minf(1.0, n["life"] / n["max"] * 3.0)
		_text(s, roundf(n["x"] - PixelArt.text_width(s, big) / 2.0), roundf(n["y"]), PixelArt.NUM,
			{"big": big, "outline": INK, "alpha": a})
	if over:
		_draw_result()
	draw_set_transform(Vector2.ZERO)


func _selected_key() -> int:
	if selected == NONE:
		return -1
	var col: Array = sides[PLAYER].columns[selected.x]
	if selected.y >= col.size():
		return -1
	return _key(PLAYER, col[selected.y]["id"])


func _draw_board(side: int) -> void:
	var y0 := PF if side == PLAYER else EF - BOARD_H
	_tex(PixelArt.board_tex(side, BX, y0, BOARD_W, BOARD_H), BX, y0)
	_rect(BX - 1, y0 + BOARD_H if side == PLAYER else y0 - 1, BOARD_W + 2, 1, INK)
	_rect(BX - 1, y0, 1, BOARD_H, INK)
	_rect(BX + BOARD_W, y0, 1, BOARD_H, INK)


func _draw_view(v: Dictionary, sel_key: int) -> void:
	var a: float = v["alpha"]
	if a <= 0.0:
		return
	var p: Dictionary = v["p"]
	var x := roundf(v["x"])
	var y := roundf(v["y"] - v["lift"])
	var is_sel := sel_key >= 0 and _key(v["side"], v["id"]) == sel_key
	if is_sel:
		y -= roundf(sel_lift)
		if _drag_live():
			a *= 0.4 # it waits dimmed while a copy of it is held
	var aimed: bool = not aim.is_empty() and _key(v["side"], v["id"]) == aim["key"]
	if aimed:
		y -= roundf(2.0 * aim["k"])
	var fl: float = v["flash"]
	match p["kind"]:
		"unit", "elite", "champion":
			_draw_unit(p, x, y, a, fl, v["side"])
		"wall":
			_draw_wall(p, x, y, a, fl)
		_:
			_draw_banner(p, x, y, a, fl, v["unfurl"], _has_link(v), v["side"])
	if is_sel or aimed:
		_frame(x - 1, y - 1, _pw(p) + 2, p["height"] * CELL + 1,
			_a(PixelArt.SELECT, aim["k"] if aimed else 1.0))


## Where a piece moved from column a to column b lands, at the back of b: a dotted square with a faint
## copy of it.
func _draw_drop(side: int, a: int, b: int, alpha: float = 1.0) -> void:
	var s: BattleSide = sides[side]
	var p: Dictionary = s.columns[a].back()
	var col := b
	var row: int = s.heights()[b]
	if BattleSide.is_wide(p): # where both its columns end once it is lifted
		var lifted := s.clone()
		lifted._lift(lifted.columns[a].back())
		col = BattleSide.wide_target(p, a, b)
		var h := lifted.heights()
		row = maxi(h[col], h[col + 1])
	var at := _slot(side, col, row, p["height"])
	_draw_unit(p, at.x, at.y, 0.35 * alpha, 0.0, side)
	_dotted(at.x - 1, at.y - 1, _pw(p) + 2, p["height"] * CELL + 1, _a(PixelArt.SELECT, alpha))


## A frame of every other pixel.
func _dotted(x: float, y: float, w: int, h: int, c: Color) -> void:
	for i in range(0, w, 2):
		_rect(x + i, y, 1, 1, c)
		_rect(x + i, y + h - 1, 1, 1, c)
	for j in range(2, h - 1, 2):
		_rect(x, y + j, 1, 1, c)
		_rect(x + w - 1, y + j, 1, 1, c)


## A piece colour as side draws it: the dark ones (PixelArt.DARK) for a dark side.
func _hue(side: int, color: int) -> int:
	return color + PixelArt.DARK if dark[side] else color


## An idle unit, elite (2 cells tall) or champion (2x2).
func _draw_unit(p: Dictionary, x: float, y: float, a: float, fl: float, side: int) -> void:
	var h: float = p["height"] * CELL - 1
	_tex(PixelArt.unit_tex(p["unit"], _hue(side, p["color"])), x, y, Color(1, 1, 1, a))
	if p["hp"] < int(p.get("max_hp", p["hp"])): # wounded: show what is left
		_rect(x, y + h - 7, 5, 7, _a(INK, a))
		_text(str(p["hp"]), x + 1, y + h - 6, PixelArt.PAPER, {"alpha": a})
	if fl > 0.0:
		_rect(x, y, _pw(p), h, Color(1, 1, 1, fl * a))


func _draw_wall(p: Dictionary, x: float, y: float, a: float, fl: float) -> void:
	_tex(PixelArt.wall_tex(p.get("merged", false)), x, y, Color(1, 1, 1, a))
	var n := str(p["hp"])
	var w := PixelArt.text_width(n) + 6 ## a plaque over the middle course
	var lx := x + floorf((TILE - w) / 2.0)
	_rect(lx, y + 5, w, 9, _a(INK, a))
	_rect(lx + 1, y + 6, w - 2, 7, _a(PixelArt.PAPER, a))
	_text(n, lx + 3, y + 7, INK, {"alpha": a})
	if fl > 0.0:
		_rect(x, y, TILE, TILE, Color(1, 1, 1, fl * a))


## Will this banner strike linked? Another banner on its side with the same colour and timer.
func _has_link(v: Dictionary) -> bool:
	var p: Dictionary = v["p"]
	for k in vis:
		var o: Dictionary = vis[k]
		if o["side"] == v["side"] and o["id"] != v["id"] and o["p"]["kind"] == "formation" \
				and o["p"]["color"] == p["color"] and o["p"]["turns"] == p["turns"]:
			return true
	return false


## A formation is a banner: timer and power on the cloth, the charge of its troop below.
## Empowered formations (3 of a type) have a gold trim. Linked ones show a gold chain by the timer.
## An elite's banner is 2 cells tall, ends in a point and has gold pole ends. A champion's is 2x2, a
## gonfalon with three tails on an all-gold pole, with its power at the top right.
func _draw_banner(p: Dictionary, x: float, y: float, a: float, fl: float, unfurl: float,
		linked: bool, side: int) -> void:
	var hue := _hue(side, p["color"])
	var shape := "champion" if p.get("champion", false) else ("elite" if p.get("elite", false) else "")
	var size := PixelArt.banner_size(shape)
	var cw := size.x ## cloth width
	var cloth := size.y - 1
	var ty := 7 ## rows of the timer, the power and the emblem
	var py := 21
	var ey := 35
	if shape == "elite":
		ty = 4
		py = 12
		ey = 20
	elif shape == "champion":
		ty = 4
		py = 4
		ey = 16
	var rows := roundi(unfurl * cloth)
	var src := Rect2(0, 0, cw + 2, rows + 1)
	var dst := Rect2((x - 1) * PX, y * PX, (cw + 2) * PX, (rows + 1) * PX)
	var trim: bool = p.get("rank", "") == "empowered"
	draw_texture_rect_region(PixelArt.banner_tex(hue, false, trim, shape), dst, src, Color(1, 1, 1, a))
	if rows < cloth - PixelArt.TAIL.size():
		_rect(x, y + rows, cw, 1, _a(INK, a)) # the hem while it unrolls
	# A gold band across the top for each fusion (one on elites and champions: their timer sits higher).
	for k in mini(int(p.get("fused", 0)), 2 if shape == "" else 1):
		if rows >= 2 + 2 * k:
			_rect(x + 1, y + 1 + 2 * k, cw - 2, 1, _a(PixelArt.GOLD, a))
	if rows >= ty + 4:
		if linked:
			_tex(PixelArt.chain_tex(), x + 5, y + ty, _a(PixelArt.GOLD, a))
		else:
			_tex(PixelArt.hourglass_tex(), x + 5, y + ty, _a(PixelArt.PAPER, a))
		_text(str(maxi(0, p["turns"])), x + 11, y + ty, PixelArt.PAPER, {"alpha": a})
	if rows >= py + 7:
		var s := str(p["power"])
		var tw := PixelArt.text_width(s, true)
		var px := x + cw - 5 - tw if shape == "champion" else x + floorf((cw - tw) / 2.0)
		_text(s, px, y + py, PixelArt.PAPER, {"big": true, "outline": PixelArt.dark(hue), "alpha": a})
	if rows >= ey + 13:
		_tex(PixelArt.emblem_tex(p["troop"]), x + floorf((cw - 13) / 2.0), y + ey, Color(1, 1, 1, a))
	if fl > 0.0:
		draw_texture_rect_region(PixelArt.banner_tex(hue, true, false, shape), dst, src,
			Color(1, 1, 1, fl * a))


func _draw_panel(side: int) -> void:
	var s: BattleSide = sides[side]
	var x := BX - 1
	var y: int = PANEL_Y[side]
	var w := BOARD_W + 2
	_rect(x, y, w, PANEL_H, PixelArt.PANEL)
	_frame(x, y, w, PANEL_H, PixelArt.RUBRIC if turn == side and not over else INK)
	var tx := x + 4
	if side == PLAYER: # tap your panel for the pause menu
		PixelArt.menu_mark(self, Vector2.ZERO, tx, y)
		tx += PixelArt.MENU_MARK_W
	_text(s.name.left(17), tx, y + 4, INK, {"first": PixelArt.RUBRIC})
	if s.ability != "": # the hero's level and ability
		_text(("LV%d %s" % [s.level, GameData.ABILITIES[s.ability]["name"]]).left(17), tx, y + 11, PixelArt.RUBRIC)
	else: # an army with no leader: its level, and no meter
		_text("LV%d" % s.level, tx, y + 11, PixelArt.RUBRIC)
	var bw := 70
	var bx := x + w - 6 - bw
	var hp: float = disp[side].x
	var fill := roundi(bw * clampf(hp / maxf(1.0, s.max_hp), 0.0, 1.0))
	_rect(bx, y + 3, bw, 9, PixelArt.HP_BG)
	_rect(bx, y + 3, fill, 9, PixelArt.HP)
	_text("HP %d/%d" % [roundi(hp), s.max_hp], bx + 3, y + 5, PixelArt.HP_TEXT,
		{"split_x": bx + fill, "split_col": INK})
	if s.ability == "":
		return
	var meter: float = disp[side].y
	var mm := float(s.meter_max())
	var full := s.ability != "" and meter >= mm - 0.01
	_rect(bx, y + 14, bw, 4, PixelArt.HP_BG)
	_rect(bx, y + 14, roundi(bw * clampf(meter / mm, 0.0, 1.0)), 4, PixelArt.GOLD if full else PixelArt.METER)
	for k in range(1, 8): # eighths (Lore fills one)
		_rect(bx + roundi(bw * k / 8.0), y + 14, 1, 2, _a(PixelArt.PANEL, 0.5))


func _draw_buttons() -> void:
	var me: BattleSide = sides[PLAYER]
	var mine := _my_turn()
	if selected != NONE:
		var what := "WALL" if me.columns[selected.x][selected.y]["kind"] == "wall" else "UNIT"
		_draw_button(0, ["DISMISS", what], mine and me.can_delete(selected.x, selected.y))
	else:
		var left := "FREE" if me.reinforce_cost() == 0 else "%d LEFT" % me.reserve.size() # Oro: always free
		_draw_button(B_LEFT, ["REINFORCE", left], mine and me.can_reinforce())
	var ab := "-"
	if me.ability != "":
		ab = str(GameData.ABILITIES[me.ability]["name"]).to_upper()
		if PixelArt.text_width(ab) > BUTTONS[B_ABILITY][1] - 2: # too long: keep the last word
			ab = ab.get_slice(" ", ab.get_slice_count(" ") - 1)
	_draw_button(B_ABILITY, [ab, "%d/%d" % [int(disp[PLAYER].y), me.meter_max()]], mine and me.can_use_ability())
	var unused := me.items.filter(func(it): return not it["used"]).size()
	_draw_button(B_SATCHEL, ["SATCHEL", "%d" % unused if unused > 0 else "EMPTY"], mine and unused > 0,
		tray or item_aim >= 0)
	var show_pips := turn == PLAYER and not over and actions > 0
	_draw_button(B_END, ["END TURN", ""] if show_pips else ["END TURN"], mine)
	if show_pips:
		_draw_action_pips(actions)


## Your remaining actions as gold pips under "END TURN" (beyond 6: 4 pips and "+N").
func _draw_action_pips(n: int) -> void:
	var x: int = BUTTONS[B_END][0]
	var w: int = BUTTONS[B_END][1]
	var down := 1 if pressed_btn == B_END and _button_at(pointer) == B_END else 0
	var shown := n if n <= 6 else 4
	var label := "+%d" % (n - shown) if n > shown else ""
	var total := shown * 6 - 1 + (PixelArt.text_width(label) + 1 if label != "" else 0)
	var px := x + floori((w - total) / 2.0)
	var py := BTN_Y + 11 + down
	for i in shown:
		_rect(px + i * 6, py, 5, 5, INK)
		_rect(px + i * 6 + 1, py + 1, 3, 3, PixelArt.GOLD)
	if label != "":
		_text(label, px + shown * 6, py, PixelArt.RUBRIC)


func _draw_button(i: int, lines: Array, on: bool, held: bool = false) -> void:
	var x: int = BUTTONS[i][0]
	var w: int = BUTTONS[i][1]
	var down := 1 if held or (on and pressed_btn == i and _button_at(pointer) == i) else 0
	if down == 0:
		_rect(x + 1, BTN_Y + 1, w, BTN_H, INK)
	var y := BTN_Y + down
	_rect(x, y, w, BTN_H, PixelArt.PANEL.lerp(INK, 0.25) if down else PixelArt.PANEL)
	_frame(x, y, w, BTN_H, INK)
	var tc := INK if on else PixelArt.BTN_OFF
	var ty := y + floori((BTN_H - (lines.size() * 7 - 2)) / 2.0)
	for k in lines.size():
		var s: String = lines[k]
		_text(s, x + floori((w - PixelArt.text_width(s)) / 2.0), ty + k * 7, tc)


## What the item waiting for a tap may be used on, lit up: enemy columns, your columns, your banners, or
## the Lodestone's units and then the columns its unit can go to.
func _draw_item_aim() -> void:
	var me: BattleSide = sides[PLAYER]
	var targets := me.item_targets(item_aim, sides[ENEMY])
	var glow := _a(PixelArt.SELECT, 0.16)
	match GameData.item(me.items[item_aim]["id"]).target:
		"foe_col":
			for c in targets:
				_rect(BX + c * CELL, EF - BOARD_H, TILE, BOARD_H, glow)
		"my_col":
			for c in targets:
				_rect(BX + c * CELL, PF, TILE, BOARD_H, glow)
		"my_banner", "my_unit":
			if item_pick != NONE:
				for c in me.lodestone_to(item_pick.x, item_pick.y):
					_rect(BX + c * CELL, PF, TILE, BOARD_H, glow)
				targets = [[item_pick.x, item_pick.y]]
			var rw := me.rows()
			for t in targets:
				for c in BattleSide.COLS:
					for i in me.columns[c].size():
						var p: Dictionary = me.columns[c][i]
						if p["kind"] == "hole" or (BattleSide.is_wide(p) and p["col"] != c):
							continue
						if (t is Array) and (t[0] != c or t[1] != i):
							continue
						if not (t is Array) and p["id"] != t:
							continue
						var at := _slot(PLAYER, c, rw[c][i], p["height"])
						_frame(at.x - 1, at.y - 1, _pw(p) + 2, p["height"] * CELL + 1, PixelArt.SELECT)


## The open satchel: a plate for each potion and relic power, two to a row; what can't be used now is
## faded, what was used says so.
func _draw_tray() -> void:
	var me: BattleSide = sides[PLAYER]
	for k in me.items.size():
		var r := _tray_cell(k)
		var it: Dictionary = me.items[k]
		var d := GameData.item(it["id"])
		var on: bool = me.can_use_item(k, sides[ENEMY]) and (d.use != "undo" or not undo.is_empty())
		_rect(r.position.x + 1, r.position.y + 1, r.size.x, r.size.y, INK)
		_rect(r.position.x, r.position.y, r.size.x, r.size.y, PixelArt.PANEL)
		_frame(r.position.x, r.position.y, r.size.x, r.size.y, INK)
		var nm := d.name.to_upper()
		while PixelArt.text_width(nm) > TRAY_W - 4:
			nm = nm.left(nm.length() - 1)
		var tc := INK if on else PixelArt.BTN_OFF
		_text(nm, r.position.x + floori((TRAY_W - PixelArt.text_width(nm)) / 2.0), r.position.y + 4, tc,
			{"first": PixelArt.RUBRIC} if on else {})
		var sub := "USED" if it["used"] else ("POTION" if d.kind == "potion" else "ONCE A BATTLE")
		_text(sub, r.position.x + floori((TRAY_W - PixelArt.text_width(sub)) / 2.0), r.position.y + 11,
			PixelArt.BTN_OFF.lerp(INK, 0.3))


func _draw_status() -> void:
	var text := ""
	var col := INK
	if banner_t > 0.0:
		text = banner
		col = PixelArt.RUBRIC
	elif item_aim >= 0:
		var tg: String = GameData.item(sides[PLAYER].items[item_aim]["id"]).target
		text = "Tap a column to move it to" if item_pick != NONE else AIM_TEXT.get(tg, "")
		col = PixelArt.RUBRIC
	elif turn == PLAYER:
		text = "Your turn"
	else:
		text = "%s's turn" % sides[ENEMY].name
	text = text.to_upper().left(44)
	_text(text, floori((AW - PixelArt.text_width(text)) / 2.0), EF + floori((PF - EF - 5) / 2.0), col)


func _draw_result() -> void:
	var x := BX - 1
	var w := BOARD_W + 2
	var h := 40
	var y := floori((EF + PF - h) / 2.0)
	_rect(x + 1, y + 1, w, h, INK)
	_rect(x, y, w, h, PixelArt.PANEL)
	_frame(x, y, w, h, INK)
	_frame(x + 2, y + 2, w - 4, h - 4, PixelArt.RUBRIC)
	var title := "VICTORY" if won else "DEFEAT"
	_text(title, floori((AW - PixelArt.text_width(title) * 2) / 2.0), y + 9, INK,
		{"scale": 2, "first": PixelArt.RUBRIC})
	var sub := "THE FIELD IS YOURS" if won else "YOUR BANNER FALLS"
	_text(sub, floori((AW - PixelArt.text_width(sub)) / 2.0), y + 26, INK)
