class_name BattleSide
extends RefCounted
## Pure rules for one side of the battlefield. No nodes, no drawing: easy to test and to clone for the AI.
##
## Each column is a stack of pieces ordered front (index 0, toward the enemy) to back.
## A piece is a Dictionary with a "kind":
##   "unit"      idle 1-cell unit
##   "formation" 3 same-colour units stacked vertically, charging an attack (3 cells tall). It fights as
##               one troop type ("troop", "rank"): see GameData.UNITS and _make_formation.
##   "wall"      a unit that was lined up horizontally with 2+ same-colour neighbours
## Pieces always sort walls -> formations -> idle units, so walls end up in front.

const COLS := 8
const ROWS := 6
const METER_MAX := 12

var columns: Array = []
var reserve: Array = [] ## unit ids not on the board
var name := ""
var mods: Dictionary = {}
var hp := 0
var max_hp := 0
var meter := 0
var ability := ""
var rng: RandomNumberGenerator
var _next_id := 0


func _init(name_: String, mods_: Dictionary, army: Array, hp_: int, max_hp_: int,
		rng_: RandomNumberGenerator, ability_: String = "") -> void:
	name = name_
	mods = mods_
	hp = hp_
	max_hp = max_hp_
	rng = rng_
	ability = ability_
	reserve = army.duplicate()
	for c in COLS:
		columns.append([])
	meter = mini(int(mods.get("start_meter", 0)), METER_MAX)


func clone() -> BattleSide:
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var s: BattleSide = get_script().new(name, mods, [], hp, max_hp, r, ability) # keeps subclasses (rule sims)
	s.reserve = reserve.duplicate()
	s.columns = columns.duplicate(true)
	s.meter = meter
	s._next_id = _next_id
	return s


func mod(key: String, default: Variant = 0) -> Variant:
	return mods.get(key, default)


func actions_per_turn() -> int:
	return 3 + int(mod("actions"))


func reinforce_cost() -> int:
	return 0 if int(mod("free_reinforce")) > 0 else 1


# ---------------------------------------------------------------- queries

func new_unit(unit_id: String, color: int) -> Dictionary:
	_next_id += 1
	return {"id": _next_id, "kind": "unit", "unit": unit_id, "color": color,
		"hp": GameData.UNITS[unit_id]["hp"], "height": 1, "members": [unit_id]}


func column_height(c: int) -> int:
	var h := 0
	for p in columns[c]:
		h += p["height"]
	return h


func free_space(c: int) -> int:
	return ROWS - column_height(c)


func has_space() -> bool:
	for c in COLS:
		if free_space(c) > 0:
			return true
	return false


func can_pick(c: int) -> bool:
	return columns[c].size() > 0 and columns[c].back()["kind"] == "unit"


func can_move(a: int, b: int) -> bool:
	return a != b and can_pick(a) and free_space(b) >= 1


func can_delete(c: int, i: int) -> bool:
	return i >= 0 and i < columns[c].size() and columns[c][i]["kind"] == "unit"


func can_reinforce() -> bool:
	return reserve.size() > 0 and has_space()


func can_use_ability() -> bool:
	return meter >= METER_MAX and ability != ""


## Index of the piece covering a given row in a column, or -1.
func piece_index_at(c: int, row: int) -> int:
	var r := 0
	for i in columns[c].size():
		var h: int = columns[c][i]["height"]
		if row >= r and row < r + h:
			return i
		r += h
	return -1


func units_on_board() -> int:
	var n := 0
	for col in columns:
		for p in col:
			n += p["members"].size()
	return n


static func toughness(p: Dictionary) -> int:
	return p["power"] if p["kind"] == "formation" else p["hp"]


static func damage(p: Dictionary, amount: int) -> void:
	if p["kind"] == "formation":
		p["power"] -= amount
	else:
		p["hp"] -= amount


# ---------------------------------------------------------------- actions

## Take the back unit of column a and drop it at the back of column b.
func move(a: int, b: int) -> Dictionary:
	var p = columns[a].pop_back()
	columns[b].append(p)
	return resolve()


## Dismiss an idle unit (it returns to the reserve). Units behind it slide forward.
func delete(c: int, i: int) -> Dictionary:
	var p = columns[c][i]
	columns[c].remove_at(i)
	return_members(p)
	return resolve()


## Bring reserve units onto the board, avoiding accidental matches where possible.
func reinforce() -> int:
	var placed := 0
	while reserve.size() > 0:
		var open: Array = []
		for c in COLS:
			if free_space(c) > 0:
				open.append(c)
		if open.is_empty():
			break
		var uid: String = reserve.pop_at(rng.randi() % reserve.size())
		var done := false
		for attempt in 16:
			var c: int = open[rng.randi() % open.size()]
			var color := rng.randi() % 3
			if not _would_match(c, color):
				columns[c].append(new_unit(uid, color))
				done = true
				break
		if not done:
			for c in open:
				for color in 3:
					if not done and not _would_match(c, color):
						columns[c].append(new_unit(uid, color))
						done = true
		if not done:
			columns[open[0]].append(new_unit(uid, rng.randi() % 3))
		placed += 1
	resolve()
	return placed


func return_members(p: Dictionary) -> void:
	for m in p["members"]:
		reserve.append(m)


func gain_meter(n: int) -> void:
	meter = mini(METER_MAX, meter + n)


## Advance every charging formation. Returns [[col, piece_id], ...] for those ready to strike.
func tick_formations(amount: int = 1) -> Array:
	var ready: Array = []
	for c in COLS:
		for p in columns[c]:
			if p["kind"] == "formation":
				p["turns"] -= amount
				if p["turns"] <= 0:
					ready.append([c, p["id"]])
	return ready


## A formation charges straight down its column into the enemy's same column.
## Each piece it meets soaks up power equal to its toughness; leftovers hit the hero.
func strike(c: int, pid: int, enemy: BattleSide) -> Dictionary:
	var idx := _index_of(columns[c], pid)
	if idx == -1:
		return {}
	var f: Dictionary = columns[c][idx]
	columns[c].remove_at(idx)
	return_members(f)
	var power: int = f["power"]
	var dealt := 0
	var kills := 0
	var depth := 0
	var target_col: Array = enemy.columns[c]
	while power > 0 and target_col.size() > 0:
		var t: Dictionary = target_col[0]
		var tough := toughness(t)
		if power >= tough:
			power -= tough
			dealt += tough
			kills += 1
			depth += t["height"]
			target_col.remove_at(0)
			enemy.return_members(t)
		else:
			damage(t, power)
			dealt += power
			power = 0
	var hero_dmg := power
	if hero_dmg > 0:
		enemy.hp = maxi(0, enemy.hp - hero_dmg)
		dealt += hero_dmg
	gain_meter(dealt / 2 + int(f.get("meter", 0)) + int(mod("meter_gain")))
	var enemy_r := enemy.resolve()
	var own_r := resolve()
	return {"col": c, "power": f["power"], "dealt": dealt, "kills": kills, "hero_dmg": hero_dmg,
		"color": f["color"], "depth": depth, "events": own_r["events"], "enemy_events": enemy_r["events"]}


func use_ability(enemy: BattleSide) -> Dictionary:
	meter = 0
	match ability:
		"rally":
			return {"actions": 2}
		"firebrand":
			for c in COLS:
				var col: Array = enemy.columns[c]
				if col.is_empty():
					continue
				var t: Dictionary = col[0]
				if toughness(t) <= 3:
					col.remove_at(0)
					enemy.return_members(t)
				else:
					damage(t, 3)
			enemy.resolve()
			return {}
		"tide":
			return {"ready": tick_formations(1)}
		"bulwark":
			for col in columns:
				for p in col:
					if p["kind"] == "wall":
						p["hp"] += 3
						p["max_hp"] += 3
			return {}
	return {}


# ---------------------------------------------------------------- matching

## Sort columns, find matches, turn them into formations/walls, repeat until stable.
## "bonus" = extra actions earned: every match group beyond the first in one action.
## "events" tells the view what merged: {type, col, id (the new piece), from: [ids of the units it replaced]}.
func resolve() -> Dictionary:
	var result := {"formations": 0, "walls": 0, "groups": 0, "waves": 0, "form_cols": [], "wall_cols": [],
		"events": []}
	for safety in 20:
		for c in COLS:
			_sort_column(c)
		var found := _apply_matches()
		if found["groups"] == 0:
			break
		result["formations"] += found["formations"]
		result["walls"] += found["walls"]
		result["groups"] += found["groups"]
		result["form_cols"].append_array(found["form_cols"])
		result["wall_cols"].append_array(found["wall_cols"])
		result["events"].append_array(found["events"])
		result["waves"] += 1
	result["bonus"] = maxi(0, result["groups"] - 1)
	return result


func _sort_column(c: int) -> void:
	var walls: Array = []
	var forms: Array = []
	var units: Array = []
	for p in columns[c]:
		match p["kind"]:
			"wall": walls.append(p)
			"formation": forms.append(p)
			_: units.append(p)
	columns[c] = walls + forms + units


func _grid() -> Array:
	var g: Array = []
	for c in COLS:
		var col: Array = []
		col.resize(ROWS)
		var r := 0
		for p in columns[c]:
			for k in p["height"]:
				if r < ROWS:
					col[r] = p
				r += 1
		g.append(col)
	return g


static func _is_unit(p: Variant, color: int) -> bool:
	return p != null and p["kind"] == "unit" and p["color"] == color


## Do two pieces belong to the same vertical run? (The rule sims override this.)
func chains(a: Variant, b: Variant) -> bool:
	return a != null and a["kind"] == "unit" and _is_unit(b, a["color"])


func _would_match(c: int, color: int) -> bool:
	var col: Array = columns[c]
	var n := col.size()
	if n >= 2 and _is_unit(col[n - 1], color) and _is_unit(col[n - 2], color):
		return true
	var r := column_height(c)
	if r >= ROWS:
		return false
	var g := _grid()
	var run := 0
	var x := c - 1
	while x >= 0 and _is_unit(g[x][r], color):
		run += 1
		x -= 1
	x = c + 1
	while x < COLS and _is_unit(g[x][r], color):
		run += 1
		x += 1
	return run >= 2


func _apply_matches() -> Dictionary:
	var g := _grid()
	var claimed := {}
	var vgroups: Array = []
	for c in COLS:
		var col: Array = columns[c]
		var i := 0
		while i < col.size():
			var p: Dictionary = col[i]
			if p["kind"] != "unit":
				i += 1
				continue
			var j := i
			while j < col.size() and chains(p, col[j]):
				j += 1
			var k := i
			while j - k >= 3:
				var grp: Array = col.slice(k, k + 3)
				vgroups.append([c, grp])
				for q in grp:
					claimed[q["id"]] = true
				k += 3
			i = j

	var hgroups: Array = []
	for r in ROWS:
		var c := 0
		while c < COLS:
			var p = g[c][r]
			if p == null or p["kind"] != "unit" or claimed.has(p["id"]):
				c += 1
				continue
			var e := c
			while e < COLS and _is_unit(g[e][r], p["color"]) and not claimed.has(g[e][r]["id"]):
				e += 1
			if e - c >= 3:
				var grp: Array = []
				for x in range(c, e):
					grp.append([x, g[x][r]])
					claimed[g[x][r]["id"]] = true
				hgroups.append(grp)
			c = e

	var events: Array = []
	var form_cols: Array = []
	for vg in vgroups:
		var c: int = vg[0]
		var members: Array = vg[1]
		var col: Array = columns[c]
		var idx := _index_of(col, members[0]["id"])
		var from: Array = []
		for m in members:
			col.remove_at(_index_of(col, m["id"]))
			from.append(m["id"])
		var f := _make_formation(members)
		col.insert(idx, f)
		form_cols.append(c)
		events.append({"type": "formation", "col": c, "id": f["id"], "from": from})

	var wall_cols: Array = []
	for hg in hgroups:
		for entry in hg:
			var col: Array = columns[entry[0]]
			var w := _make_wall(entry[1])
			col[_index_of(col, entry[1]["id"])] = w
			wall_cols.append(entry[0])
			events.append({"type": "wall", "col": entry[0], "id": w["id"], "from": [entry[1]["id"]]})

	return {"formations": vgroups.size(), "walls": wall_cols.size(),
		"groups": vgroups.size() + hgroups.size(), "form_cols": form_cols, "wall_cols": wall_cols,
		"events": events}


## The formation fights as one troop: 3 alike = empowered, 2 alike = standard (the majority type),
## all different = neutral (militia). "members" keeps the real units, which return to the reserve.
func _make_formation(members: Array) -> Dictionary:
	var ids: Array = []
	var counts := {}
	for m in members:
		ids.append(m["unit"])
		counts[m["unit"]] = counts.get(m["unit"], 0) + 1
	var troop: String = ids[0]
	for u in counts:
		if counts[u] > counts[troop]:
			troop = u
	var rank: String = ["empowered", "standard", "neutral"][counts.size() - 1]
	var d: Dictionary = GameData.MILITIA if rank == "neutral" else GameData.UNITS[troop]
	if rank == "neutral":
		troop = "militia"
	var atk := 3.0 * float(d["atk"])
	if rank == "empowered":
		atk *= 1.0 + GameData.EMPOWERED_BONUS + float(mod("empowered_bonus", 0.0))
	return _formation(members[0]["color"], atk, int(d["charge"]), 3 * int(d["meter"]), ids, troop, rank)


func _formation(color: int, atk: float, charge: int, meter_bonus: int, ids: Array, troop: String,
		rank: String) -> Dictionary:
	var power := int(round(atk * (1.0 + float(mod("power_bonus", 0.0)))))
	_next_id += 1
	return {"id": _next_id, "kind": "formation", "color": color, "power": power, "max_power": power,
		"turns": maxi(1, charge - int(mod("charge_minus"))), "height": 3, "members": ids,
		"troop": troop, "rank": rank, "meter": meter_bonus}


func _make_wall(u: Dictionary) -> Dictionary:
	var hp_ := 3 + int(GameData.UNITS[u["unit"]]["wall"]) + int(mod("wall_hp"))
	_next_id += 1
	return {"id": _next_id, "kind": "wall", "color": -1, "hp": hp_, "max_hp": hp_, "height": 1,
		"members": [u["unit"]]}


static func _index_of(col: Array, pid: int) -> int:
	for i in col.size():
		if col[i]["id"] == pid:
			return i
	return -1
