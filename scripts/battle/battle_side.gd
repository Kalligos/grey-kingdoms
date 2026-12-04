class_name BattleSide
extends RefCounted
## Pure rules for one side of the battlefield. No nodes, no drawing: easy to test and to clone for the AI.
##
## Each column is a stack of pieces ordered front (index 0, toward the enemy) to back.
## A piece is a Dictionary with a "kind":
##   "unit"      idle 1-cell unit
##   "elite"     idle elite, 2 cells tall (GameData.ELITES)
##   "formation" charging an attack: 3 same-colour units stacked vertically (3 cells tall, fights as one
##               troop type: "troop", "rank", see _make_formation), or an elite with the 2 units of its
##               colour that stood behind it ("elite": true, 2 cells tall, see _make_elite)
##   "wall"      a unit that was lined up horizontally with 2+ same-colour neighbours
## Pieces always sort walls -> formations -> idle units and elites, so walls end up in front.

const COLS := 8
const ROWS := 6
const METER_MAX := 12

var columns: Array = []
var reserve: Array = [] ## unit ids not on the board
## Empty rows at the front of each column. When the enemy destroys a front piece, the pieces behind stay
## put until this side's own turn starts (settle), so the matches they set off are this side's cascades.
var gaps: Array = []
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
		gaps.append(0)
	meter = mini(int(mods.get("start_meter", 0)), METER_MAX)


func clone() -> BattleSide:
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var s: BattleSide = get_script().new(name, mods, [], hp, max_hp, r, ability) # keeps subclasses (rule sims)
	s.reserve = reserve.duplicate()
	s.columns = columns.duplicate(true)
	s.gaps = gaps.duplicate()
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

## A new idle unit, or an idle elite if unit_id is one of GameData.ELITES.
func new_unit(unit_id: String, color: int) -> Dictionary:
	_next_id += 1
	var elite := GameData.is_elite(unit_id)
	return {"id": _next_id, "kind": "elite" if elite else "unit", "unit": unit_id, "color": color,
		"hp": GameData.unit(unit_id)["hp"], "height": 2 if elite else 1, "members": [unit_id]}


static func is_idle(p: Variant) -> bool:
	return p != null and (p["kind"] == "unit" or p["kind"] == "elite")


## Cells a reserve unit takes on the board.
static func size_of(unit_id: String) -> int:
	return 2 if GameData.is_elite(unit_id) else 1


func column_height(c: int) -> int:
	var h: int = gaps[c] # a gap counts as taken until it closes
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
	return columns[c].size() > 0 and is_idle(columns[c].back())


func can_move(a: int, b: int) -> bool:
	return a != b and can_pick(a) and free_space(b) >= columns[a].back()["height"]


func can_delete(c: int, i: int) -> bool:
	return i >= 0 and i < columns[c].size() and is_idle(columns[c][i])


func can_reinforce() -> bool:
	var room := 0
	for c in COLS:
		room = maxi(room, free_space(c))
	for uid in reserve:
		if size_of(uid) <= room:
			return true
	return false


func can_use_ability() -> bool:
	return meter >= METER_MAX and ability != ""


## Index of the piece covering a given row in a column, or -1.
func piece_index_at(c: int, row: int) -> int:
	var r: int = gaps[c]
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


## Dismiss an idle unit (it returns to the reserve). Units behind it slide forward, and every match
## that the gap sets off is a cascade worth +1 action.
func delete(c: int, i: int) -> Dictionary:
	var p = columns[c][i]
	columns[c].remove_at(i)
	return_members(p)
	return _all_cascades(resolve())


static func _all_cascades(r: Dictionary) -> Dictionary:
	r["cascades"] = r["groups"]
	r["bonus"] = r["groups"]
	return r


## Bring reserve units onto the board, avoiding accidental matches where possible. Elites need a column
## with 2 free rows; those that don't fit wait in the reserve.
func reinforce() -> int:
	var placed := 0
	var waiting: Array = []
	while reserve.size() > 0:
		var uid: String = reserve.pop_at(rng.randi() % reserve.size())
		var open: Array = []
		for c in COLS:
			if free_space(c) >= size_of(uid):
				open.append(c)
		if open.is_empty():
			if size_of(uid) > 1:
				waiting.append(uid)
				continue
			reserve.append(uid)
			break
		var done := false
		for attempt in 16:
			var c: int = open[rng.randi() % open.size()]
			var color := rng.randi() % 3
			if not _would_match(c, color, uid):
				columns[c].append(new_unit(uid, color))
				done = true
				break
		if not done:
			for c in open:
				for color in 3:
					if not done and not _would_match(c, color, uid):
						columns[c].append(new_unit(uid, color))
						done = true
		if not done:
			columns[open[0]].append(new_unit(uid, rng.randi() % 3))
		placed += 1
	reserve.append_array(waiting)
	resolve()
	return placed


func return_members(p: Dictionary) -> void:
	for m in p["members"]:
		reserve.append(m)


func gain_meter(n: int) -> void:
	meter = mini(METER_MAX, meter + n)


## Advance every charging formation. Returns [[col, piece_id], ...] for those ready to strike.
## Ready formations of the same colour strike together as a linked charge: each one's power grows by
## link_bonus(size), and "link" records the link's size.
func tick_formations(amount: int = 1) -> Array:
	var ready: Array = []
	var by_color := {}
	for c in COLS:
		for p in columns[c]:
			if p["kind"] == "formation":
				p["turns"] -= amount
				if p["turns"] <= 0:
					ready.append([c, p["id"]])
					by_color[p["color"]] = by_color.get(p["color"], []) + [p]
	for color in by_color:
		var group: Array = by_color[color]
		if group.size() < 2:
			continue
		for p in group:
			p["link"] = group.size()
			p["power"] = int(round(p["power"] * (1.0 + link_bonus(group.size()))))
	return ready


## Power bonus for each banner in a link of n banners: a pair gets LINK_BONUS, each extra one LINK_STEP.
func link_bonus(n: int) -> float:
	if n < 2:
		return 0.0
	return GameData.LINK_BONUS + GameData.LINK_STEP * (n - 2) + float(mod("link_bonus", 0.0))


## Formations that will strike linked with p (same colour, same timer), not counting p itself.
func link_partners(p: Dictionary) -> int:
	var n := 0
	for col in columns:
		for q in col:
			if q["kind"] == "formation" and q["id"] != p["id"] and q["color"] == p["color"] \
					and q["turns"] == p["turns"]:
				n += 1
	return n


## A formation charges straight down its column into the enemy's same column.
## Each piece it meets soaks up power equal to its toughness; leftovers hit the hero.
## The pieces it destroys leave a gap that only closes on the enemy's turn (settle); the gap the
## formation itself leaves closes at once, so matches it sets off are the striker's cascades.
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
			enemy.remove_front(c)
		else:
			damage(t, power)
			dealt += power
			power = 0
	var hero_dmg := power
	if hero_dmg > 0:
		enemy.hp = maxi(0, enemy.hp - hero_dmg)
		dealt += hero_dmg
	gain_meter(dealt + int(f.get("meter", 0)) + int(mod("meter_gain")))
	var own_r := _all_cascades(resolve()) # the gap the formation left can set off matches
	return {"col": c, "power": f["power"], "dealt": dealt, "kills": kills, "hero_dmg": hero_dmg,
		"color": f["color"], "depth": depth, "events": own_r["events"], "bonus": own_r["bonus"]}


## The front piece of column c is destroyed. The pieces behind it stay where they are: the gap closes
## when this side's turn starts (settle).
func remove_front(c: int) -> void:
	var t: Dictionary = columns[c].pop_front()
	gaps[c] += t["height"]
	return_members(t)


## Start of this side's turn, after its timers tick: the gaps the enemy left close and every match that
## sets off is a cascade worth +1 action. Returns the resolve() result.
func settle() -> Dictionary:
	close_gaps()
	return _all_cascades(resolve())


## Closes the gaps without looking for matches (the view animates the two steps apart). Returns whether
## any piece moved up.
func close_gaps() -> bool:
	var moved := false
	for c in COLS:
		if gaps[c] > 0 and not columns[c].is_empty():
			moved = true
		gaps[c] = 0
	return moved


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
				if toughness(t) <= GameData.FIREBRAND_DMG:
					enemy.remove_front(c)
				else:
					damage(t, GameData.FIREBRAND_DMG)
			return {}
		"tide":
			return {"ready": tick_formations(1)}
		"bulwark":
			for col in columns:
				for p in col:
					if p["kind"] == "wall":
						p["hp"] += GameData.BULWARK_HP
						p["max_hp"] += GameData.BULWARK_HP
			return {}
	return {}


# ---------------------------------------------------------------- matching

## Sort columns, merge walls, find matches, turn them into formations/walls, repeat until stable.
## "bonus" = extra actions earned: every match group beyond the first in the first wave (a combo), plus
## every group in later waves ("cascades": matches set off by pieces sliding after earlier matches).
## "events" tells the view what merged: {type, col, id (the new piece), from: [ids of the units it replaced]}.
func resolve() -> Dictionary:
	var result := {"formations": 0, "walls": 0, "groups": 0, "waves": 0, "cascades": 0, "form_cols": [],
		"wall_cols": [], "events": []}
	var first := 0
	for safety in 20:
		for c in COLS:
			_sort_column(c)
			_merge_walls(c)
		var found := _apply_matches()
		if found["groups"] == 0:
			break
		if result["waves"] == 0:
			first = found["groups"]
		else:
			result["cascades"] += found["groups"]
		result["formations"] += found["formations"]
		result["walls"] += found["walls"]
		result["groups"] += found["groups"]
		result["form_cols"].append_array(found["form_cols"])
		result["wall_cols"].append_array(found["wall_cols"])
		result["events"].append_array(found["events"])
		result["waves"] += 1
	result["bonus"] = maxi(0, first - 1) + result["cascades"]
	return result


## A wall right behind another wall merges into it, up to double a single wall's strength. Its stones
## go to the front wall and its soldier returns to the reserve, so merging frees a cell and a unit
## (walls that kept every unit became sinks: whole armies ended up stuck in them). A wall already at
## double strength doesn't merge further.
func _merge_walls(c: int) -> void:
	var col: Array = columns[c]
	var i := 0
	while i + 1 < col.size() and col[i]["kind"] == "wall" and col[i + 1]["kind"] == "wall":
		var a: Dictionary = col[i]
		var b: Dictionary = col[i + 1]
		var cap := 2 * maxi(int(a["base"]), int(b["base"]))
		if a["hp"] >= cap:
			i += 1
			continue
		a["hp"] = mini(cap, a["hp"] + b["hp"])
		a["max_hp"] = maxi(a["max_hp"], a["hp"])
		a["base"] = maxi(int(a["base"]), int(b["base"]))
		a["merged"] = true
		return_members(b)
		col.remove_at(i + 1)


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
		var r: int = gaps[c]
		for p in columns[c]:
			for k in p["height"]:
				if r < ROWS:
					col[r] = p
				r += 1
		g.append(col)
	return g


static func _is_unit(p: Variant, color: int) -> bool:
	return p != null and p["kind"] == "unit" and p["color"] == color


static func _is_elite(p: Variant, color: int) -> bool:
	return p != null and p["kind"] == "elite" and p["color"] == color


## Do two pieces belong to the same vertical run? (The rule sims override this.)
func chains(a: Variant, b: Variant) -> bool:
	return a != null and a["kind"] == "unit" and _is_unit(b, a["color"])


## Would dropping unit_id of this colour at the back of column c set off a match? (An elite never does:
## it needs two units behind it, and elites don't make walls.)
func _would_match(c: int, color: int, unit_id: String = "") -> bool:
	if unit_id != "" and GameData.is_elite(unit_id):
		return false
	var col: Array = columns[c]
	var n := col.size()
	var front = col[n - 2] if n >= 2 else null
	if _is_unit(col[n - 1] if n >= 1 else null, color) and (_is_unit(front, color) or _is_elite(front, color)):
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
	var egroups: Array = []
	for c in COLS:
		var col: Array = columns[c]
		var i := 0
		while i < col.size():
			var p: Dictionary = col[i]
			if p["kind"] == "elite": # charges with the two units of its colour right behind it
				if i + 2 < col.size() and _is_unit(col[i + 1], p["color"]) and _is_unit(col[i + 2], p["color"]):
					var grp: Array = col.slice(i, i + 3)
					egroups.append([c, grp])
					for q in grp:
						claimed[q["id"]] = true
					i += 3
				else:
					i += 1
				continue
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
	for eg in egroups:
		var c: int = eg[0]
		var members: Array = eg[1]
		var col: Array = columns[c]
		var idx := _index_of(col, members[0]["id"])
		var from: Array = []
		for m in members:
			col.remove_at(_index_of(col, m["id"]))
			from.append(m["id"])
		var f := _make_elite(members)
		col.insert(idx, f)
		form_cols.append(c)
		events.append({"type": "formation", "col": c, "id": f["id"], "from": from, "elite": true})

	var wall_cols: Array = []
	for hg in hgroups:
		for entry in hg:
			var col: Array = columns[entry[0]]
			var w := _make_wall(entry[1])
			col[_index_of(col, entry[1]["id"])] = w
			wall_cols.append(entry[0])
			events.append({"type": "wall", "col": entry[0], "id": w["id"], "from": [entry[1]["id"]]})

	return {"formations": vgroups.size() + egroups.size(), "walls": wall_cols.size(),
		"groups": vgroups.size() + egroups.size() + hgroups.size(), "form_cols": form_cols,
		"wall_cols": wall_cols, "events": events}


## The formation fights as one troop, the type most of its members share, with that type's ATK as its
## power and its charge as its timer. 3 alike = empowered (+EMPOWERED_BONUS), 2 alike = standard (the
## odd one only fills the rank), all different = neutral militia.
## "members" keeps the real units, which return to the reserve.
func _make_formation(members: Array) -> Dictionary:
	var ids: Array = []
	for m in members:
		ids.append(m["unit"])
	var troop: String = ids[0]
	for u in ids:
		if ids.count(u) > ids.count(troop):
			troop = u
	var n := ids.count(troop)
	var color: int = members[0]["color"]
	if n == 1:
		var mil: Dictionary = GameData.MILITIA
		return _formation(color, float(mil["atk"]), int(mil["charge"]), int(mil["meter"]), ids, "militia",
			"neutral")
	var d: Dictionary = GameData.UNITS[troop]
	var atk := float(d["atk"])
	var meter_bonus := int(d["meter"])
	var rank := "standard"
	if n == 3:
		rank = "empowered"
		atk *= 1.0 + GameData.EMPOWERED_BONUS + float(mod("empowered_bonus", 0.0))
		meter_bonus = int(round(meter_bonus * (1.0 + GameData.EMPOWERED_BONUS)))
	return _formation(color, atk, int(d["charge"]), meter_bonus, ids, troop, rank)


## A charging elite: the elite with the two units that stood behind it (members[0] is the elite). It
## fights as the elite, 2 rows tall. Both units of the elite's own family make it empowered.
func _make_elite(members: Array) -> Dictionary:
	var e: Dictionary = members[0]
	var d: Dictionary = GameData.ELITES[e["unit"]]
	var ids: Array = [e["unit"], members[1]["unit"], members[2]["unit"]]
	var atk := float(d["atk"])
	var meter_bonus := int(d["meter"])
	var rank := "standard"
	if GameData.UNITS[ids[1]]["family"] == d["family"] and GameData.UNITS[ids[2]]["family"] == d["family"]:
		rank = "empowered"
		atk *= 1.0 + GameData.EMPOWERED_BONUS + float(mod("empowered_bonus", 0.0))
		meter_bonus = int(round(meter_bonus * (1.0 + GameData.EMPOWERED_BONUS)))
	var f := _formation(e["color"], atk, int(d["charge"]), meter_bonus, ids, e["unit"], rank)
	f["height"] = 2
	f["elite"] = true
	return f


func _formation(color: int, atk: float, charge: int, meter_bonus: int, ids: Array, troop: String,
		rank: String) -> Dictionary:
	var power := int(round(atk * (1.0 + float(mod("power_bonus", 0.0))))) + int(mod("power_plus"))
	_next_id += 1
	return {"id": _next_id, "kind": "formation", "color": color, "power": power, "max_power": power,
		"turns": maxi(1, charge - int(mod("charge_minus"))), "height": 3, "members": ids,
		"troop": troop, "rank": rank, "meter": meter_bonus}


func _make_wall(u: Dictionary) -> Dictionary:
	var hp_ := GameData.WALL_HP + int(GameData.UNITS[u["unit"]]["wall"]) + int(mod("wall_hp"))
	_next_id += 1
	return {"id": _next_id, "kind": "wall", "color": -1, "hp": hp_, "max_hp": hp_, "base": hp_, "height": 1,
		"members": [u["unit"]]}


static func _index_of(col: Array, pid: int) -> int:
	for i in col.size():
		if col[i]["id"] == pid:
			return i
	return -1
