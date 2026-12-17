class_name BattleSide
extends RefCounted
## Pure rules for one side of the battlefield. No nodes, no drawing: easy to test and to clone for the AI.
##
## Each column is a stack of pieces ordered front (index 0, toward the enemy) to back.
## A piece is a Dictionary with a "kind":
##   "unit"      idle 1-cell unit
##   "elite"     idle elite, 2 cells tall (GameData.ELITE_DATA)
##   "champion"  idle champion, 2 columns wide and 2 rows tall (GameData.CHAMPION_DATA)
##   "formation" charging an attack: 3 same-colour units stacked vertically (3 cells tall, fights as one
##               troop type: "troop", "rank", see _make_formation), an elite with the 2 units of its
##               colour that stood behind it ("elite": true, 2 cells tall, see _make_elite), or a
##               champion with the 4 units behind it ("champion": true, 2x2, see _make_champion)
##   "wall"      a unit that was lined up horizontally with 2+ same-colour neighbours
##   "hole"      where an enemy strike destroyed a piece. The pieces behind stay put until this side's
##               turn starts (settle), so the matches they then set off are this side's cascades.
## Wide pieces (champions, idle or charging) have "width": 2 and "col", their left column. The same
## Dictionary sits in both columns, at the same rows: the shorter column leaves the rows in front of it
## empty (see rows()). Pieces sort walls -> formations -> idle units, but never past a wide piece or a
## hole, so walls end up in front and a column never grows when it sorts.

const COLS := 8
const ROWS := 6

var columns: Array = []
var reserve: Array = [] ## unit ids not on the board
var name := ""
var mods: Dictionary = {} ## numbers summed from the hero and relics, and the keys that switch on effects
var effects: Array = [] ## the rule effects its mods switch on (Effect, Effects), shared by its clones
var state: Dictionary = {} ## what those effects remember during the battle (cloned and saved)
var hp := 0
var max_hp := 0
var meter := 0 ## fills toward meter_max(), when the ability can go off
var ability := ""
var level := 1 ## hero level: wall strength (GameData.wall_hp), the meter's size and the ability's numbers
var levels: Dictionary = {} ## troop id -> level (1 if missing): GameData.stat
var slots: Dictionary = {} ## troop id -> core slots it fills (1 if missing): GameData.EMPOWERED_BY_SLOTS
var rng: RandomNumberGenerator
var fusions := 0 ## fusions this side made (for the sims)
var side_turns := 0 ## turns this side has started (start_turn)
var items: Array = [] ## the potions and relic powers its hero can use this battle: {id, used} (use_item)
var _next_id := 0
var _hooks: Dictionary = {} ## hook name -> the effects that use it

const NONE := [] ## no effects use a hook


func _init(name_: String, mods_: Dictionary, army: Array, hp_: int, max_hp_: int,
		rng_: RandomNumberGenerator, ability_: String = "", level_: int = 1) -> void:
	name = name_
	mods = mods_
	hp = hp_
	max_hp = max_hp_
	rng = rng_
	ability = ability_
	level = level_
	reserve = army.duplicate()
	for c in COLS:
		columns.append([])
	meter = mini(roundi(float(mods.get("start_meter", 0.0)) * meter_max()), meter_max())
	effects = Effects.from_mods(mods)
	for e in effects:
		for h in e.hooks():
			if not _hooks.has(h):
				_hooks[h] = []
			_hooks[h].append(e)


## The effects that use a hook (see Effect), in the order of the mods.
func hooked(hook: String) -> Array:
	return _hooks.get(hook, NONE)


func clone() -> BattleSide:
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var s: BattleSide = get_script().new(name, mods, [], hp, max_hp, r, ability, level) # keeps subclasses (rule sims)
	s.reserve = reserve.duplicate()
	s.columns = columns.duplicate(true)
	s._relink()
	s.meter = meter
	s.levels = levels
	s.slots = slots
	s.side_turns = side_turns
	s.state = state.duplicate(true)
	s.items = items.duplicate(true)
	s._next_id = _next_id
	return s


## Everything a save needs to rebuild this side (plain values only; see from_dict). The RNG is the run's
## and is saved with it.
func to_dict() -> Dictionary:
	return {"name": name, "mods": mods.duplicate(true), "hp": hp, "max_hp": max_hp, "meter": meter,
		"ability": ability, "level": level, "levels": levels.duplicate(), "slots": slots.duplicate(),
		"reserve": reserve.duplicate(), "columns": columns.duplicate(true), "fusions": fusions,
		"side_turns": side_turns, "state": state.duplicate(true), "items": items.duplicate(true), "next_id": _next_id}


static func from_dict(d: Dictionary, rng_: RandomNumberGenerator) -> BattleSide:
	var s := BattleSide.new(d["name"], d["mods"], d["reserve"], d["hp"], d["max_hp"], rng_, d["ability"],
		d["level"])
	s.columns = d["columns"].duplicate(true)
	s._relink()
	s.meter = d["meter"]
	s.levels = d["levels"]
	s.slots = d["slots"]
	s.fusions = d["fusions"]
	s.side_turns = d["side_turns"]
	s.state = d.get("state", {}).duplicate(true)
	s.items = d.get("items", []).duplicate(true) # saved before items (2026-12-10): none
	if int(d.get("free_at", 0)) > 0: # saved before effects (2026-12-06)
		s.state["free_at"] = d["free_at"]
	s._next_id = d["next_id"]
	return s


## A deep copy gives each column its own copy of a wide piece: make both columns share one again.
func _relink() -> void:
	for c in COLS - 1:
		for p in columns[c]:
			if is_wide(p) and p["col"] == c:
				var j := _index_of(columns[c + 1], p["id"])
				if j >= 0:
					columns[c + 1][j] = p


func mod(key: String, default: Variant = 0) -> Variant:
	return mods.get(key, default)


## Signal Flags ("first_actions") add to the side's first turn.
func actions_per_turn() -> int:
	return 3 + int(mod("actions")) + (int(mod("first_actions")) if side_turns == 1 else 0)


## Calling reinforcements costs an action, unless an effect says otherwise (free_reinforce).
func reinforce_cost() -> int:
	var cost := 1
	for e in hooked("reinforce_cost"):
		cost = e.reinforce_cost(self, cost)
	return cost


## Reinforce as an action: returns the actions it cost.
func call_reinforcements() -> int:
	var cost := reinforce_cost()
	if reinforce() > 0:
		gain_meter(meter_share(float(mod("reinforce_meter", 0.0))))
	for e in hooked("on_reinforce"):
		e.on_reinforce(self, cost)
	return cost


## A new turn for this side: its charging formations tick (see tick_formations, which returns the
## ones ready to strike).
func start_turn() -> Array:
	side_turns += 1
	for e in hooked("on_turn_start"):
		e.on_turn_start(self)
	return tick_formations(1)


## A troop's atk or hp at this side's level for it.
func stat(unit_id: String, key: String) -> float:
	return GameData.stat(unit_id, key, int(levels.get(unit_id, 1)))


# ---------------------------------------------------------------- queries

## A new idle unit, elite or champion (GameData.unit). A champion's "col" is set when it
## is placed. "max_hp" is its toughness when unhurt.
func new_unit(unit_id: String, color: int) -> Dictionary:
	_next_id += 1
	var kind := "unit"
	if GameData.is_elite(unit_id):
		kind = "elite"
	elif GameData.is_champion(unit_id):
		kind = "champion"
	var hp_ := int(stat(unit_id, "hp"))
	var p := {"id": _next_id, "kind": kind, "unit": unit_id, "color": color,
		"hp": hp_, "max_hp": hp_, "height": size_of(unit_id), "members": [unit_id]}
	if kind == "champion":
		p["width"] = 2
		p["col"] = -1
	return p


static func is_idle(p: Variant) -> bool:
	return p != null and (p["kind"] == "unit" or p["kind"] == "elite" or p["kind"] == "champion")


static func is_wide(p: Variant) -> bool:
	return p != null and int(p.get("width", 1)) == 2


## Rows a reserve unit takes on the board.
static func size_of(unit_id: String) -> int:
	return 2 if GameData.is_elite(unit_id) or GameData.is_champion(unit_id) else 1


## Columns a reserve unit takes on the board.
static func width_of(unit_id: String) -> int:
	return 2 if GameData.is_champion(unit_id) else 1


## The columns taken by a piece found in column c.
static func span(c: int, p: Dictionary) -> Array:
	return [int(p["col"]), int(p["col"]) + 1] if is_wide(p) else [c]


## Start row of every piece: rows()[c][i] belongs to columns[c][i]. Pieces pack toward the front; a wide
## piece waits until both its columns reach it, then takes the lower of their next free rows.
func rows() -> Array:
	var out: Array = []
	var pos: Array = []
	var idx: Array = []
	for c in COLS:
		out.append([])
		pos.append(0)
		idx.append(0)
	var moved := true
	while moved:
		moved = false
		for c in COLS:
			var col: Array = columns[c]
			while idx[c] < col.size():
				var p: Dictionary = col[idx[c]]
				var h: int = p["height"]
				if is_wide(p):
					var o: int = p["col"] + 1 if c == p["col"] else p["col"]
					if idx[o] >= columns[o].size() or columns[o][idx[o]]["id"] != p["id"]:
						break # waits until its other column gets this far
					var r: int = maxi(pos[c], pos[o])
					out[o].append(r)
					pos[o] = r + h
					idx[o] += 1
					out[c].append(r)
				else:
					out[c].append(pos[c])
				pos[c] = out[c].back() + h
				idx[c] += 1
				moved = true
	return out


## Rows taken in each column, counting holes and the empty rows in front of a wide piece.
func heights() -> Array:
	var rw := rows()
	var out: Array = []
	for c in COLS:
		var col: Array = columns[c]
		out.append(0 if col.is_empty() else rw[c][col.size() - 1] + col.back()["height"])
	return out


func column_height(c: int) -> int:
	return heights()[c]


func free_space(c: int) -> int:
	return ROWS - column_height(c)


func has_space() -> bool:
	for h in heights():
		if h < ROWS:
			return true
	return false


## The back piece of column c is idle (a wide piece must be the back piece of both its columns).
func can_pick(c: int) -> bool:
	if columns[c].is_empty() or not is_idle(columns[c].back()):
		return false
	var p: Dictionary = columns[c].back()
	for k in span(c, p):
		if columns[k].back()["id"] != p["id"]:
			return false
	return true


func can_move(a: int, b: int) -> bool:
	if a == b or not can_pick(a):
		return false
	var p: Dictionary = columns[a].back()
	if not is_wide(p):
		return free_space(b) >= p["height"]
	var to := wide_target(p, a, b)
	if to == p["col"]:
		return false
	var from: int = p["col"]
	_lift(p)
	var ok := _wide_room(heights(), to, p["height"])
	_drop(p, from)
	return ok


## Where a wide piece picked up by its half in column a goes when dropped on column b: that half lands
## on b (kept on the board). Returns its new left column.
static func wide_target(p: Dictionary, a: int, b: int) -> int:
	return clampi(b - (a - int(p["col"])), 0, COLS - 2)


static func _wide_room(h: Array, left: int, height: int) -> bool:
	return maxi(h[left], h[left + 1]) + height <= ROWS


## Take a wide piece off the back of both its columns.
func _lift(p: Dictionary) -> void:
	columns[p["col"]].pop_back()
	columns[p["col"] + 1].pop_back()


## Put a wide piece at the back of columns left and left + 1.
func _drop(p: Dictionary, left: int) -> void:
	p["col"] = left
	columns[left].append(p)
	columns[left + 1].append(p)


## Idle pieces and walls can be dismissed (walls: the user's rule, 2026-12-04).
func can_delete(c: int, i: int) -> bool:
	return i >= 0 and i < columns[c].size() and (is_idle(columns[c][i]) or columns[c][i]["kind"] == "wall")


func can_reinforce() -> bool:
	var h := heights()
	for uid in reserve:
		if not _spots(uid, h).is_empty():
			return true
	return false


## Where a reserve unit fits, given heights(): columns for a 1-wide unit; for a champion, left columns,
## keeping only the pairs where it stands furthest forward (room behind it for the 4 units it charges
## with), then the fewest empty rows in front of it.
func _spots(unit_id: String, h: Array) -> Array:
	var out: Array = []
	var need := size_of(unit_id)
	if width_of(unit_id) == 1:
		for c in COLS:
			if ROWS - h[c] >= need:
				out.append(c)
		return out
	var best := ROWS * ROWS
	for c in COLS - 1:
		if not _wide_room(h, c, need):
			continue
		var score: int = maxi(h[c], h[c + 1]) * ROWS + absi(h[c] - h[c + 1])
		if score < best:
			best = score
			out = []
		if score == best:
			out.append(c)
	return out


## The meter the ability needs at this side's level (GameData.meter_max: stronger abilities need more).
func meter_max() -> int:
	return GameData.meter_max(ability, level, float(mod("ability_cost", 0.0)))


## The meter a share of it gives (talents: walls raised, reinforcements): at least 1 if the share is any.
func meter_share(share: float) -> int:
	return maxi(1, roundi(share * meter_max())) if share > 0.0 else 0


func can_use_ability() -> bool:
	return ability != "" and meter >= meter_max()


## The AI saves Turning Tide until the banners it sends in at once are worth this much: a core banner 1,
## an elite or champion 2 (2026-12-09: used whenever a banner charged, it went off about 8 times a battle
## and more or bigger tides added nothing). 0: whenever a banner charges, the rule before.
static var tide_hold := 2
## The AI saves Shield Bash until what it would hit is worth this many walls of its level
## (GameData.wall_hp; bash_worth). 0: at any two walls, the rule before (2026-12-09).
static var bash_hold := 3.0


## Whether the ability would do much now (the AI waits until it does): Shield Bash wants hits worth
## bash_hold walls (two walls without a foe to look at), Turning Tide to send in two banners or an elite
## or champion (tide_hold), or with Ebb Tide to hold back the foe's charging elite or champion; Bulwark a
## wall.
func ability_useful(foe: BattleSide = null) -> bool:
	match ability:
		"bash":
			var walls := 0
			for e in pieces():
				walls += 1 if e[1]["kind"] == "wall" else 0
			if foe == null or bash_hold <= 0.0:
				return walls >= 2
			return walls > 0 and bash_worth(foe) >= bash_hold * GameData.wall_hp(level)
		"tide":
			var reach := GameData.TIDE_TURNS + int(mod("tide_turns"))
			var charging := false
			var worth := 0
			for e in pieces():
				var p: Dictionary = e[1]
				if p["kind"] == "formation":
					charging = true
					if int(p["turns"]) <= reach:
						worth += 2 if p.has("full") else 1
			if foe != null and int(mod("tide_ebb")) > 0:
				for e in foe.pieces():
					if e[1]["kind"] == "formation" and e[1].has("full"):
						return true
			return charging and worth >= tide_hold
		"bulwark":
			for e in pieces():
				if e[1]["kind"] == "wall":
					return true
			return false
	return true


## What Shield Bash would do now, tried on copies of both sides: damage to the foe's hero and power off
## its charging banners count in full, strength off its walls half (a wall only blocks), and idle pieces
## it knocks out nothing (they go back to the reserve, and the gaps close into the foe's cascades). A
## bash that fells the hero is worth anything.
func bash_worth(foe: BattleSide) -> float:
	var me := clone()
	var them := foe.clone()
	var before := them._bash_targets()
	me.use_ability(them)
	if them.hp <= 0:
		return INF
	var after := them._bash_targets()
	var worth := float(foe.hp - them.hp)
	for id in before:
		var left: int = after[id][0] if after.has(id) else 0
		worth += (int(before[id][0]) - left) * float(before[id][1])
	return worth


## Charging banners' power and walls' strength by piece id: [points, what bash_worth counts each].
func _bash_targets() -> Dictionary:
	var out := {}
	for e in pieces():
		var p: Dictionary = e[1]
		if p["kind"] == "formation":
			out[p["id"]] = [int(p["power"]), 1.0]
		elif p["kind"] == "wall":
			out[p["id"]] = [int(p["hp"]), 0.5]
	return out


## Index of the piece covering a given row in a column, or -1 (empty, or a hole).
func piece_index_at(c: int, row: int) -> int:
	var rw: Array = rows()[c]
	for i in columns[c].size():
		var p: Dictionary = columns[c][i]
		if p["kind"] != "hole" and row >= rw[i] and row < rw[i] + p["height"]:
			return i
	return -1


## Every piece once (a wide piece in its left column), holes left out: [[column, piece], ...].
func pieces() -> Array:
	var out: Array = []
	for c in COLS:
		for p in columns[c]:
			if p["kind"] != "hole" and (not is_wide(p) or p["col"] == c):
				out.append([c, p])
	return out


## The charging elite or champion (any banner if any_banner; only a champion if champions_only) that strikes
## within this many of this side's turn starts, the soonest and then the strongest: [column, piece], or [] if
## none (the campaign's battle events: Chapters, Battle.stand).
func charging_soon(within: int, any_banner: bool, champions_only: bool = false) -> Array:
	var best: Array = []
	for e in pieces():
		var p: Dictionary = e[1]
		if p["kind"] != "formation" or int(p["turns"]) > within:
			continue
		if not any_banner and not p.get("elite", false) and not p.get("champion", false):
			continue
		if champions_only and not p.get("champion", false):
			continue
		if best.is_empty() or int(p["turns"]) < int(best[1]["turns"]) \
				or (int(p["turns"]) == int(best[1]["turns"]) and int(p["power"]) > int(best[1]["power"])):
			best = e
	return best


## The pieces an attack down these columns meets, nearest first: [[column, piece], ...]. A wide piece
## counts once; at equal rows the left column goes first.
func in_path(cols: Array) -> Array:
	var rw := rows()
	var seen := {}
	var found: Array = []
	for c in cols:
		for i in columns[c].size():
			var p: Dictionary = columns[c][i]
			if p["kind"] == "hole" or seen.has(p["id"]):
				continue
			seen[p["id"]] = true
			found.append([c, p, rw[c][i]])
	found.sort_custom(func(x, y): return x[2] < y[2] or (x[2] == y[2] and x[0] < y[0]))
	var out: Array = []
	for e in found:
		out.append([e[0], e[1]])
	return out


func units_on_board() -> int:
	var n := 0
	for e in pieces():
		n += e[1]["members"].size()
	return n


static func toughness(p: Dictionary) -> int:
	return p["power"] if p["kind"] == "formation" else p["hp"]


static func damage(p: Dictionary, amount: int) -> void:
	if p["kind"] == "formation":
		p["power"] -= amount
	else:
		p["hp"] -= amount


# ---------------------------------------------------------------- actions

## Take the back unit of column a and drop it at the back of column b (a champion: see wide_target).
func move(a: int, b: int) -> Dictionary:
	var p: Dictionary = columns[a].back()
	if is_wide(p):
		var to := wide_target(p, a, b)
		_lift(p)
		_drop(p, to)
	else:
		columns[a].pop_back()
		columns[b].append(p)
	return resolve()


## Dismiss an idle unit or a wall (its soldier returns to the reserve). Units behind it slide forward,
## and every match that the gap sets off is a cascade worth +1 action.
func delete(c: int, i: int) -> Dictionary:
	var p: Dictionary = columns[c][i]
	_take(c, p)
	return_members(p)
	for e in hooked("on_dismiss"):
		e.on_dismiss(self, p)
	var r := _all_cascades(resolve())
	var burn := float(mod("dismiss_burn", 0.0))
	if burn > 0.0 and is_idle(p): # Burning Ranks: the battle burns the foe (burn_columns)
		r["burns"] = [{"col": c, "dmg": maxi(1, roundi(burn * max_hp))}]
	return r


## Fire on the first piece of each column given ({col, dmg}); a column with no piece is spared (only
## pieces burn, never the hero). Returns the bolts that landed, for the battle to show: {col, id, dmg}.
func burn_columns(burns: Array) -> Array:
	var bolts: Array = []
	for b in burns:
		var c: int = b["col"]
		if not in_path([c]).is_empty():
			bolts.append({"col": c, "id": _burn(c, int(b["dmg"])), "dmg": int(b["dmg"])})
	return bolts


## Take a piece found in column c off the board (out of both columns if it is wide).
func _take(c: int, p: Dictionary) -> void:
	for k in span(c, p):
		columns[k].remove_at(_index_of(columns[k], p["id"]))


static func _all_cascades(r: Dictionary) -> Dictionary:
	r["cascades"] = r["groups"]
	r["bonus"] = r["groups"]
	return r


## Bring reserve units onto the board, avoiding accidental matches where possible. Elites and champions
## need room for their size; those that don't fit wait in the reserve.
func reinforce() -> int:
	var placed := 0
	var waiting: Array = []
	while reserve.size() > 0:
		var uid: String = reserve.pop_at(rng.randi() % reserve.size())
		var open := _spots(uid, heights())
		if open.is_empty():
			if size_of(uid) > 1:
				waiting.append(uid)
				continue
			reserve.append(uid)
			break
		var at := -1
		var color := 0
		for attempt in 16:
			var c: int = open[rng.randi() % open.size()]
			var k := rng.randi() % 3
			if not _would_match(c, k, uid):
				at = c
				color = k
				break
		if at < 0:
			for c in open:
				for k in 3:
					if at < 0 and not _would_match(c, k, uid):
						at = c
						color = k
		if at < 0:
			at = open[0]
			color = rng.randi() % 3
		var p := new_unit(uid, color)
		if is_wide(p):
			_drop(p, at)
		else:
			columns[at].append(p)
		placed += 1
	reserve.append_array(waiting)
	resolve()
	return placed


func return_members(p: Dictionary) -> void:
	for m in p["members"]:
		reserve.append(m)


func gain_meter(n: int) -> void:
	meter = mini(meter_max(), meter + n)


## Advance every charging formation. Returns [[col, piece_id], ...] for those ready to strike (a
## champion's col is its left column). Ready formations of the same colour strike together as a linked
## charge: each one's power grows by link_bonus(size), and "link" records the link's size.
## A charging elite or champion grows toward its full power on each tick (see _start_ramp); one with
## Regrowth also heals up to GameData.REGROWTH of its full power (at least 1) of the damage it took, each tick.
func tick_formations(amount: int = 1) -> Array:
	var ready: Array = []
	var by_color := {}
	for e in pieces():
		var p: Dictionary = e[1]
		if p["kind"] == "formation":
			var before: int = p["turns"]
			p["turns"] -= amount
			if p.has("full"):
				var was := ramp_at(p, before)
				var hurt := was - int(p["power"])
				p["power"] += ramp_at(p, p["turns"]) - was
				if hurt > 0 and p.get("skill", "") == "regrowth":
					p["power"] += mini(hurt, maxi(1, roundi(int(p["full"]) * GameData.REGROWTH)) * amount)
			if p["turns"] <= 0:
				ready.append([e[0], p["id"]])
				by_color[p["color"]] = by_color.get(p["color"], []) + [p]
	for color in by_color:
		var group: Array = by_color[color]
		if group.size() < 2:
			continue
		for p in group:
			p["link"] = group.size()
			p["power"] = int(round(p["power"] * (1.0 + link_bonus(group.size()))))
	return ready


## A ramping formation's power (before damage and link bonuses) with t turns left: its "start" power
## when it began charging ("charge" turns left), its "full" power when it strikes.
static func ramp_at(p: Dictionary, t: int) -> int:
	var left := clampf(float(t) / maxf(1.0, float(p["charge"])), 0.0, 1.0)
	return int(round(float(p["full"]) - float(p["full"] - p["start"]) * left))


## Power bonus for each banner in a link of n banners: a pair gets LINK_BONUS, each extra one LINK_STEP.
func link_bonus(n: int) -> float:
	if n < 2:
		return 0.0
	return GameData.LINK_BONUS + GameData.LINK_STEP * (n - 2) + float(mod("link_bonus", 0.0))


## Formations that will strike linked with p (same colour, same timer), not counting p itself.
func link_partners(p: Dictionary) -> int:
	var n := 0
	for e in pieces():
		var q: Dictionary = e[1]
		if q["kind"] == "formation" and q["id"] != p["id"] and q["color"] == p["color"] \
				and q["turns"] == p["turns"]:
			n += 1
	return n


## A formation charges straight down its column into the enemy's same column (a champion down both of
## its columns, with one pool of power). Each piece it meets, nearest first, soaks up power (see
## _charge); leftovers hit the hero. The pieces it destroys leave holes that only close on the enemy's
## turn (settle); the gap the formation itself leaves closes at once, so matches it sets off are the
## striker's cascades. "hits" logs each piece it met: {id, dmg (toughness it lost), cost (power that
## took), kill}. Skills: Pursuit adds to the damage that reaches the hero ("hero_main"); Two heads also
## strikes the columns either side ("sides": [{col, hits, hero_dmg}]). "hero_dmg" is the total.
func strike(c: int, pid: int, enemy: BattleSide) -> Dictionary:
	var idx := _index_of(columns[c], pid)
	if idx == -1:
		return {}
	var f: Dictionary = columns[c][idx]
	var cols := span(c, f)
	_take(c, f)
	return_members(f)
	var skill: String = f.get("skill", "")
	var main := _charge(cols, f["power"], skill, enemy)
	var dealt: int = main["dealt"]
	var kills: int = main["kills"]
	var hero_main: int = main["left"]
	if hero_main > 0 and skill == "pursuit":
		hero_main += int(hero_main * GameData.PURSUIT)
	var hero_dmg := hero_main
	var sides: Array = []
	var share := int(f["power"] * GameData.TWO_HEADS_SHARE) if skill == "two_heads" else 0
	if share > 0:
		for k in [cols[0] - 1, cols.back() + 1]:
			if k < 0 or k >= COLS:
				continue
			var r := _charge([k], share, "", enemy)
			dealt += r["dealt"]
			kills += r["kills"]
			hero_dmg += r["left"]
			sides.append({"col": k, "hits": r["hits"], "hero_dmg": r["left"]})
	if hero_dmg > 0:
		enemy.hp = maxi(0, enemy.hp - hero_dmg)
		dealt += hero_dmg
		enemy.gain_meter(roundi(hero_dmg * float(enemy.mod("meter_on_hurt", 0.0)))) # Scars
	gain_meter(dealt + roundi((float(f.get("meter", 0.0)) + float(mod("meter_gain", 0.0))) * meter_max()))
	var own_r := _all_cascades(resolve()) # the gap the formation left can set off matches
	var r := {"col": c, "cols": cols, "power": f["power"], "dealt": dealt, "kills": kills,
		"hits": main["hits"], "hero_main": hero_main, "sides": sides, "hero_dmg": hero_dmg, "thorns": 0,
		"color": f["color"], "skill": skill, "events": own_r["events"], "bonus": own_r["bonus"]}
	for e in enemy.hooked("on_struck"): # wall_thorns: "thorns", the damage the struck walls hit back with
		e.on_struck(enemy, self, r)
	for e in hooked("on_strike"):
		e.on_strike(self, enemy, r)
	return r


## One charge down these columns of the enemy's board: each piece it meets, nearest first, takes damage
## at hit_rate per point of power, so breaking it costs its toughness / rate (rounded up). An idle piece
## (unit, elite or champion) that is hit always falls, even by a weaker hit: its toughness is only what
## it takes off the charge (the user's rule, 2026-12-05). A wall or a charging banner only loses what a
## weaker hit deals, power x rate (rounded down). "wall": the piece was a wall (for "wall_thorns").
## Returns {left (power that reaches the hero), dealt, kills, hits}.
func _charge(cols: Array, power: int, skill: String, enemy: BattleSide) -> Dictionary:
	var dealt := 0
	var kills := 0
	var hits: Array = []
	var first := true
	for e in enemy.in_path(cols):
		if power <= 0:
			break
		var t: Dictionary = e[1]
		var rate := hit_rate(skill, t, first)
		if rate <= 0.0:
			continue # Volley flies over walls
		first = false
		var tough := toughness(t)
		var cost := ceili(tough / rate)
		var wall: bool = t["kind"] == "wall"
		if power >= cost:
			power -= cost
			dealt += tough
			kills += 1
			hits.append({"id": t["id"], "dmg": tough, "cost": cost, "kill": true, "wall": wall})
			enemy.knock_out(e[0], t)
		elif is_idle(t):
			dealt += mini(tough, floori(power * rate))
			kills += 1
			hits.append({"id": t["id"], "dmg": tough, "cost": power, "kill": true, "wall": false})
			enemy.knock_out(e[0], t)
			power = 0
		else:
			var dmg := floori(power * rate)
			hits.append({"id": t["id"], "dmg": dmg, "cost": power, "kill": false, "wall": wall})
			if dmg > 0:
				damage(t, dmg)
				dealt += dmg
			power = 0
	return {"left": power, "dealt": dealt, "kills": kills, "hits": hits}


## How hard a banner with this skill hits a piece: damage per point of power. 2 = double (Pikes against
## charging banners, Smash against walls, Trample against walls and idle pieces, Lance against the first
## piece it meets, Poleaxe against elites and champions, idle or charging), 0 = passes it by (Volley over
## walls). A charging banner with Brace takes half.
static func hit_rate(skill: String, t: Dictionary, first: bool) -> float:
	var kind: String = t["kind"]
	if skill == "volley" and kind == "wall":
		return 0.0
	var rate := 1.0
	match skill:
		"pikes":
			if kind == "formation":
				rate = 2.0
		"smash":
			if kind == "wall":
				rate = 2.0
		"trample":
			if kind != "formation":
				rate = 2.0
		"lance":
			if first:
				rate = 2.0
		"poleaxe":
			if kind == "elite" or kind == "champion" or t.has("full"):
				rate = 2.0
	if kind == "formation" and t.get("skill", "") == "brace":
		rate *= 0.5
	return rate


## A piece found in column c is destroyed. The pieces behind it stay where they are: in each column it
## took, a hole keeps its rows (and any empty rows in front of a wide piece) until this side's turn
## starts (settle).
func knock_out(c: int, p: Dictionary) -> void:
	var rw := rows()
	for k in span(c, p):
		var col: Array = columns[k]
		var i := _index_of(col, p["id"])
		var start: int = 0 if i == 0 else rw[k][i - 1] + col[i - 1]["height"]
		col[i] = {"id": 0, "kind": "hole", "height": rw[k][i] + p["height"] - start, "members": []}
	return_members(p)
	for e in hooked("on_lost"):
		e.on_lost(self, p)


## Start of this side's turn, after its timers tick: the holes the enemy left close and every match that
## sets off is a cascade worth +1 action. Returns the resolve() result.
func settle() -> Dictionary:
	close_gaps()
	return _all_cascades(resolve())


## Closes the holes without looking for matches (the view animates the two steps apart). Returns whether
## any piece moved up.
func close_gaps() -> bool:
	var any := false
	for col in columns:
		for p in col:
			if p["kind"] == "hole":
				any = true
	if not any:
		return false
	var before := _row_map()
	for c in COLS:
		columns[c] = columns[c].filter(func(p): return p["kind"] != "hole")
	return _row_map() != before


## piece id -> start row, for every piece on the board.
func _row_map() -> Dictionary:
	var rw := rows()
	var out := {}
	for c in COLS:
		for i in columns[c].size():
			if columns[c][i]["kind"] != "hole":
				out[columns[c][i]["id"]] = rw[c][i]
	return out


## The hero's ability (GameData.ABILITIES); the meter empties. Returns what the view needs: "actions"
## (extra actions), "ready" (banners to strike now), "bolts" (Firestorm and Shield Bash: {col, id of the
## piece hit, or 0 for the hero, dmg, and for a bash "from", the wall that struck}).
## Ebb Tide: this side's charging banners fall back n turns; an elite or champion loses the power it
## would have gained in them (ramp_at).
func hold_back(n: int) -> void:
	for e in pieces():
		var p: Dictionary = e[1]
		if p["kind"] != "formation":
			continue
		var before: int = p["turns"]
		p["turns"] = before + n
		if p.has("full"):
			p["power"] = maxi(1, int(p["power"]) + ramp_at(p, p["turns"]) - ramp_at(p, before))


func use_ability(enemy: BattleSide) -> Dictionary:
	meter = 0
	var power := GameData.ability_power(ability, level)
	match ability:
		"bash": # every wall, front first in each column; it stays standing
			var bolts: Array = []
			for e in pieces():
				var w: Dictionary = e[1]
				if w["kind"] == "wall":
					var dmg := int(int(w["hp"]) * (1.0 + float(mod("bash_share", 0.0))))
					bolts.append({"col": e[0], "id": enemy._burn(e[0], dmg), "dmg": dmg, "from": w["id"]})
			return {"bolts": bolts}
		"firestorm": # distinct columns with pieces, never the hero (it was too strong; 2026-12-07); a
			# champion in two of them burns twice
			var cols: Array = []
			for c in COLS:
				if not enemy.in_path([c]).is_empty():
					cols.append(c)
			for i in range(cols.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t = cols[i]
				cols[i] = cols[j]
				cols[j] = t
			var bolts: Array = []
			for c in cols.slice(0, GameData.FIRESTORM_BOLTS + int(mod("firestorm_bolts"))):
				bolts.append({"col": c, "id": enemy._burn(c, power), "dmg": power})
			return {"bolts": bolts}
		"firebrand": # the nearest piece in each column; a champion in front of two columns burns once
			var burnt := {}
			for c in COLS:
				var path := enemy.in_path([c])
				if path.is_empty() or burnt.has(path[0][1]["id"]):
					continue
				burnt[path[0][1]["id"]] = true
				enemy._burn(c, power)
			return {}
		"tide":
			var ready := tick_formations(GameData.TIDE_TURNS + int(mod("tide_turns")))
			var boost := float(mod("tide_power", 0.0)) # Riptide: the banners it sends in at once
			if boost > 0.0:
				for rd in ready:
					var f: Dictionary = columns[rd[0]][_index_of(columns[rd[0]], rd[1])]
					f["power"] = int(f["power"] * (1.0 + boost))
			if int(mod("tide_ebb")) > 0: # Ebb Tide
				enemy.hold_back(int(mod("tide_ebb")))
			var walls := float(mod("tide_walls", 0.0)) # Breakwater
			if walls > 0.0:
				for e in pieces():
					var p: Dictionary = e[1]
					if p["kind"] == "wall":
						var add := maxi(1, int(p["hp"] * walls))
						p["hp"] += add
						p["max_hp"] += add
			return {"ready": ready, "actions": int(mod("tide_actions"))} # Slack Water: actions
		"rally":
			return {"actions": 2}
		"bulwark":
			for e in pieces():
				var p: Dictionary = e[1]
				if p["kind"] == "wall":
					var add := maxi(1, int(p["hp"] * GameData.BULWARK_SHARE))
					p["hp"] += add
					p["max_hp"] += add
			return {}
	return {}


# ---------------------------------------------------------------- items

## Whether the potion or relic power at i can be used now: not used yet, and something for it to do.
## (The Hourglass: the battle knows whether there is an action to take back.)
func can_use_item(i: int, foe: BattleSide) -> bool:
	if i < 0 or i >= items.size() or items[i]["used"]:
		return false
	var d := GameData.item(items[i]["id"])
	match d.use:
		"heal":
			return hp < max_hp
		"tonic":
			return ability != "" and meter < meter_max()
		"smoke":
			for e in foe.pieces():
				if e[1]["kind"] == "formation":
					return true
			return false
		"lime":
			for e in pieces():
				if e[1]["kind"] == "wall" and int(e[1]["hp"]) < wall_cap(e[1]):
					return true
			return false
		"recall":
			for e in pieces():
				if is_idle(e[1]):
					return true
			return false
	return d.target == "" or not item_targets(i, foe).is_empty()


## What the player may tap for the item at i: enemy columns with pieces ("foe_col"), columns of theirs
## with room ("my_col"), the ids of their charging banners ("my_banner"), or [column, index] of the idle
## pieces that could move to another column ("my_unit", the Lodestone; then lodestone_to).
func item_targets(i: int, foe: BattleSide) -> Array:
	var out: Array = []
	match GameData.item(items[i]["id"]).target:
		"foe_col":
			for c in COLS:
				if not foe.in_path([c]).is_empty():
					out.append(c)
		"my_col":
			for c in COLS:
				if heights()[c] < ROWS:
					out.append(c)
		"my_banner":
			for e in pieces():
				if e[1]["kind"] == "formation":
					out.append(e[1]["id"])
		"my_unit":
			for c in COLS:
				for k in columns[c].size():
					if not lodestone_to(c, k).is_empty():
						out.append([c, k])
	return out


## Columns the Lodestone could take the piece at (c, k) to: an idle piece one column wide, to the back of
## any other column with room for it.
func lodestone_to(c: int, k: int) -> Array:
	var out: Array = []
	if k < 0 or k >= columns[c].size():
		return out
	var p: Dictionary = columns[c][k]
	if not is_idle(p) or is_wide(p):
		return out
	for b in COLS:
		if b != c and free_space(b) >= int(p["height"]):
			out.append(b)
	return out


## Uses the potion or relic power at i (a potion is spent, a relic power is used for the battle; neither
## costs an action). target: a column ("foe_col", "my_col"), a banner's id ("my_banner"), or [column,
## index, column to] ("my_unit"). Returns what the battle shows: "heal", "bolts" (as use_ability),
## "actions", "ready" (a banner to strike now), "undo" (the battle takes back the last action), and for
## pieces that moved a resolve() result ("bonus", "events").
func use_item(i: int, foe: BattleSide, target: Variant = null) -> Dictionary:
	var d := GameData.item(items[i]["id"])
	items[i]["used"] = true
	match d.use:
		"heal": # Healing Draught
			var n := mini(max_hp - hp, maxi(1, roundi(d.amount * max_hp)))
			hp += n
			return {"heal": n}
		"firepot": # one aimed Firestorm bolt, on a column with pieces
			var c: int = target
			var dmg := maxi(1, roundi(d.amount * GameData.hero_hp(level)))
			return {"bolts": [{"col": c, "id": foe._burn(c, dmg), "dmg": dmg}]}
		"haste":
			return {"actions": int(d.amount)}
		"smoke": # as Ebb Tide
			foe.hold_back(int(d.amount))
			return {}
		"lime": # never past what walls can merge to (the user, 2026-12-10)
			for e in pieces():
				var w: Dictionary = e[1]
				if w["kind"] == "wall":
					var add := maxi(1, int(int(w["hp"]) * d.amount))
					w["hp"] = maxi(int(w["hp"]), mini(wall_cap(w), int(w["hp"]) + add))
					w["max_hp"] = maxi(int(w["max_hp"]), int(w["hp"]))
			return {}
		"tonic":
			gain_meter(meter_share(d.amount))
			return {}
		"bell": # War Bell: the banner strikes at the power it has now
			for e in pieces():
				if e[1]["id"] == target and e[1]["kind"] == "formation":
					return {"ready": [[e[0], e[1]["id"]]]}
			return {}
		"lodestone":
			var p: Dictionary = columns[target[0]][target[1]]
			_take(target[0], p)
			columns[target[2]].append(p)
			return resolve()
		"hammer": # a wall with no soldier in it, at the front; what it sets off are cascades
			columns[target].insert(0, _new_wall([]))
			return _all_cascades(resolve())
		"recall": # Horn of Recall
			for e in pieces():
				if is_idle(e[1]):
					_take(e[0], e[1])
					return_members(e[1])
			reinforce()
			return {}
		"undo":
			return {"undo": true}
	return {}


## Fire on column c: the first piece in it takes dmg (destroyed if that is all it has left), or the
## hero if the column is empty. Returns the id of the piece hit, 0 for the hero.
func _burn(c: int, dmg: int) -> int:
	var path := in_path([c])
	if path.is_empty():
		hp = maxi(0, hp - dmg)
		return 0
	var t: Dictionary = path[0][1]
	if toughness(t) <= dmg:
		knock_out(c, t)
	else:
		damage(t, dmg)
	return t["id"]


# ---------------------------------------------------------------- matching

## Sort columns, merge walls, find matches, turn them into formations/walls, repeat until stable.
## "bonus" = extra actions earned: every match group beyond the first in the first wave (a combo), plus
## every group in later waves ("cascades": matches set off by pieces sliding after earlier matches).
## "events" tells the view what merged: {type, col, id (the new piece), from: [ids of the units it replaced]}.
## A new banner that fused (see _fuse) has type "fusion", "into" (the banner it joined) and "gain".
func resolve() -> Dictionary:
	var result := {"formations": 0, "walls": 0, "groups": 0, "waves": 0, "cascades": 0, "form_cols": [],
		"wall_cols": [], "events": [], "fusions": 0}
	var first := 0
	var fresh: Array = []
	for safety in 20:
		_sort_board()
		for c in COLS:
			_merge_walls(c)
		for fz in _fuse(fresh): # the rows it frees close at once, so what that sets off is a cascade
			result["fusions"] += 1
			for e in result["events"]:
				if e["id"] == fz[1]["id"] and e["type"] == "formation":
					e["type"] = "fusion"
					e["into"] = fz[0]["id"]
					e["gain"] = fz[2]
		var found := _apply_matches()
		fresh = found["fresh"]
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


## Fusion (the user's rule, 2026-12-05): a new banner that stands right behind a charging banner of its
## colour and size fuses into it (a core banner into a core banner, an elite into an elite, a champion
## into a champion in both its columns). The front banner keeps its timer, troop and skill and gains
## the new banner's power, but not its skill (_fuse_into); the new banner's units join it (they return to the reserve when it strikes) and
## its rows free up. fresh: ids of the banners made in the last wave. Returns [[front, new banner,
## power gained now], ...].
func _fuse(fresh: Array) -> Array:
	var out: Array = []
	if fresh.is_empty():
		return out
	var again := true
	while again:
		again = false
		for c in COLS:
			var col: Array = columns[c]
			for i in range(1, col.size()):
				var a: Dictionary = col[i - 1]
				var b: Dictionary = col[i]
				if not fresh.has(b["id"]) or not _can_fuse(a, b):
					continue
				if is_wide(b): # right behind it in its other column too; found once, from its left column
					var o: Array = columns[int(b["col"]) + 1]
					if c != int(b["col"]) or _index_of(o, b["id"]) != _index_of(o, a["id"]) + 1:
						continue
				out.append([a, b, _fuse_into(a, b)])
				for k in span(c, b):
					columns[k].remove_at(_index_of(columns[k], b["id"]))
				fusions += 1
				again = true
				break
			if again:
				break
	return out


## Charging banners of the same colour and size: core into core, elite into elite, champion into a
## champion in the same two columns. (The rule sims override this.)
func _can_fuse(a: Dictionary, b: Dictionary) -> bool:
	if a["kind"] != "formation" or b["kind"] != "formation" or a["color"] != b["color"]:
		return false
	if a.get("elite", false) != b.get("elite", false) or a.get("champion", false) != b.get("champion", false):
		return false
	return not is_wide(a) or int(a["col"]) == int(b["col"])


## Front banner a takes in b: it gains _fuse_gain() power, b's units and b's meter. A growing elite or
## champion gains it on the power it grows to (and half on where it started), so it still grows evenly,
## to both banners' power together. Returns the power it gained now.
func _fuse_into(a: Dictionary, b: Dictionary) -> int:
	var gain := _fuse_gain(a, b)
	if a.has("full"):
		var was := ramp_at(a, a["turns"])
		a["full"] += gain
		a["start"] += maxi(1, int(round(gain * GameData.BIG_START)))
		gain = ramp_at(a, a["turns"]) - was
	a["power"] += gain
	a["max_power"] += gain
	a["meter"] = float(a["meter"]) + float(b["meter"])
	a["members"] = a["members"] + b["members"]
	a["fused"] = int(a.get("fused", 0)) + 1
	return gain


## What fusing adds to the front banner: the new banner's power (an elite's or champion's full power), not
## its skill (the user, 2026-12-06, "for now": a Brute banner fused into Archers strikes for 7 after one
## turn). The rule sims also try doubling the front banner instead ("double").
func _fuse_gain(_a: Dictionary, b: Dictionary) -> int:
	return int(b["base"])


## A wall right behind another wall merges into it, up to double a single wall's strength. Its stones
## go to the front wall and its soldier returns to the reserve, so merging frees a cell and a unit
## (walls that kept every unit became sinks: whole armies ended up stuck in them). A wall already at
## double strength doesn't merge further. A hero's "wall_merge" mod raises the cap (1: triple).
## The most a wall can merge to (and Mason's Lime raise it to): double the stronger wall's strength, or
## more with "wall_merge".
func wall_cap(w: Dictionary) -> int:
	return (2 + int(mod("wall_merge"))) * int(w["base"])


func _merge_walls(c: int) -> void:
	var col: Array = columns[c]
	var i := 0
	while i + 1 < col.size():
		var a: Dictionary = col[i]
		var b: Dictionary = col[i + 1]
		if a["kind"] != "wall" or b["kind"] != "wall": # walls also merge behind a champion that stayed put
			i += 1
			continue
		var cap := (2 + int(mod("wall_merge"))) * maxi(int(a["base"]), int(b["base"])) # wall_cap of the stronger
		if a["hp"] >= cap:
			i += 1
			continue
		a["hp"] = mini(cap, a["hp"] + b["hp"])
		a["max_hp"] = maxi(a["max_hp"], a["hp"])
		a["base"] = maxi(int(a["base"]), int(b["base"]))
		a["merged"] = true
		return_members(b)
		col.remove_at(i + 1)


## Sorts every column (_sort_column), then lets pieces pass champions in the same order, walls ->
## charging banners -> idle pieces (the user's rule, 2026-12-05): the walls right behind a champion, and
## the charging banners too if it is idle, move in front of it in either of its columns, and a charging
## champion moves in front of the idle pieces right in front of it, if the board still fits. A champion stands at the same rows in both its columns, so the column with more in front
## sets where it stands and the other keeps empty rows in front of it; if that would push a column past
## ROWS, it all stays put (and walls behind it merge there).
func _sort_board() -> void:
	for c in COLS:
		_sort_column(c)
	for guard in 8: # each pass moves one champion; there are rarely more than two
		var moved := false
		for e in pieces():
			if is_wide(e[1]) and _pass_wide(e[1]):
				moved = true
				break
		if not moved:
			return


## Moves the pieces that rank before wide piece w and stand right behind it (walls; charging banners
## too if w is idle) in front of it, and if w is charging, the idle pieces right in front of it behind
## it, in both its columns, if the board still fits. Returns whether anything moved.
func _pass_wide(w: Dictionary) -> bool:
	var saved: Array = []
	var any := false
	var idle := is_idle(w)
	for k in [int(w["col"]), int(w["col"]) + 1]:
		var col: Array = columns[k]
		saved.append(col.duplicate())
		var i := _index_of(col, w["id"])
		var f := i
		while not idle and f > 0 and not is_wide(col[f - 1]) and is_idle(col[f - 1]):
			f -= 1
		var j := i + 1
		while j < col.size() and not is_wide(col[j]) and (col[j]["kind"] == "wall"
				or (idle and col[j]["kind"] == "formation")):
			j += 1
		if f == i and j == i + 1:
			continue
		columns[k] = col.slice(0, f) + col.slice(i + 1, j) + [w] + col.slice(f, i) + col.slice(j)
		_sort_column(k) # the walls join the stretch in front of it
		any = true
	if not any:
		return false
	if _fits():
		return true
	columns[int(w["col"])] = saved[0]
	columns[int(w["col"]) + 1] = saved[1]
	return false


## Every piece has a row (wide pieces agree in both columns) and no column runs past ROWS.
func _fits() -> bool:
	var rw := rows()
	for c in COLS:
		var col: Array = columns[c]
		if rw[c].size() != col.size():
			return false
		if not col.is_empty() and int(rw[c].back()) + int(col.back()["height"]) > ROWS:
			return false
	return true


## Walls -> formations -> idle units, within each stretch between wide pieces and holes (see _sort_board
## for walls passing a champion).
func _sort_column(c: int) -> void:
	var out: Array = []
	var walls: Array = []
	var forms: Array = []
	var units: Array = []
	for p in columns[c]:
		if is_wide(p) or p["kind"] == "hole":
			out.append_array(walls + forms + units)
			out.append(p)
			walls = []
			forms = []
			units = []
			continue
		match p["kind"]:
			"wall": walls.append(p)
			"formation": forms.append(p)
			_: units.append(p)
	columns[c] = out + walls + forms + units


## g[c][row] = the piece covering that cell, or null.
func _grid() -> Array:
	var rw := rows()
	var g: Array = []
	for c in COLS:
		var col: Array = []
		col.resize(ROWS)
		for i in columns[c].size():
			var p: Dictionary = columns[c][i]
			if p["kind"] == "hole":
				continue
			for k in p["height"]:
				var r: int = rw[c][i] + k
				if r < ROWS:
					col[r] = p
		g.append(col)
	return g


static func _is_unit(p: Variant, color: int) -> bool:
	return p != null and p["kind"] == "unit" and p["color"] == color


static func _is_elite(p: Variant, color: int) -> bool:
	return p != null and p["kind"] == "elite" and p["color"] == color


## Do two pieces belong to the same vertical run? (The rule sims override this.)
func chains(a: Variant, b: Variant) -> bool:
	return a != null and a["kind"] == "unit" and _is_unit(b, a["color"])


## Can this unit join a charging champion? Any unit of its colour. (The rule sims override this to try
## "4 of its family".)
func _joins_champion(champ: Dictionary, q: Variant) -> bool:
	return _is_unit(q, champ["color"])


## Would dropping unit_id of this colour at the back of column c set off a match? (Elites and champions
## never do: they need units behind them, and they don't make walls.)
func _would_match(c: int, color: int, unit_id: String = "") -> bool:
	if unit_id != "" and size_of(unit_id) > 1:
		return false
	var u := new_unit(unit_id if unit_id != "" else "spear", color)
	columns[c].append(u)
	var found := _find_matches()
	columns[c].pop_back()
	_next_id -= 1
	return found["ids"].has(u["id"])


## Every match on the board as it stands, without changing it:
##   cgroups [champion, its 4 units]: 2 units right behind each half of a champion;
##   egroups [column, [elite, unit, unit]]: 2 units of its colour right behind an elite;
##   vgroups [column, [3 units]]: vertical runs (chains());
##   hgroups [[column, unit, in a banner], ...]: 3+ same-colour units side by side in a row.
## Champions claim their units first, then elites and runs, then rows. "ids" holds every claimed id.
## A unit already in a banner still counts towards a row: it goes into the banner and also leaves a wall
## with no soldier in it, so the troop count doesn't change (the user, 2026-12-09).
func _find_matches() -> Dictionary:
	var claimed := {}
	var cgroups: Array = []
	for e in pieces():
		var p: Dictionary = e[1]
		if p["kind"] != "champion":
			continue
		var grp: Array = [p]
		for k in span(e[0], p):
			var col: Array = columns[k]
			var i := _index_of(col, p["id"])
			for d in [1, 2]:
				if i + d < col.size() and _joins_champion(p, col[i + d]):
					grp.append(col[i + d])
		if grp.size() == 5:
			cgroups.append(grp)
			for q in grp:
				claimed[q["id"]] = true

	var vgroups: Array = []
	var egroups: Array = []
	for c in COLS:
		var col: Array = columns[c]
		var i := 0
		while i < col.size():
			var p: Dictionary = col[i]
			if p["kind"] == "elite": # charges with the two units of its colour right behind it
				if i + 2 < col.size() and _is_unit(col[i + 1], p["color"]) and _is_unit(col[i + 2], p["color"]) \
						and not claimed.has(col[i + 1]["id"]) and not claimed.has(col[i + 2]["id"]):
					var grp: Array = col.slice(i, i + 3)
					egroups.append([c, grp])
					for q in grp:
						claimed[q["id"]] = true
					i += 3
				else:
					i += 1
				continue
			if p["kind"] != "unit" or claimed.has(p["id"]):
				i += 1
				continue
			var j := i
			while j < col.size() and chains(p, col[j]) and not claimed.has(col[j]["id"]):
				j += 1
			var k := i
			while j - k >= 3:
				var grp: Array = col.slice(k, k + 3)
				vgroups.append([c, grp])
				for q in grp:
					claimed[q["id"]] = true
				k += 3
			i = j

	var g := _grid()
	var hgroups: Array = []
	for r in ROWS:
		var c := 0
		while c < COLS:
			var p = g[c][r]
			if p == null or p["kind"] != "unit":
				c += 1
				continue
			var e := c
			while e < COLS and _is_unit(g[e][r], p["color"]):
				e += 1
			if e - c >= 3:
				var grp: Array = []
				for x in range(c, e):
					grp.append([x, g[x][r], claimed.has(g[x][r]["id"])])
				for entry in grp:
					claimed[entry[1]["id"]] = true
				hgroups.append(grp)
			c = e
	return {"cgroups": cgroups, "egroups": egroups, "vgroups": vgroups, "hgroups": hgroups, "ids": claimed}


func _apply_matches() -> Dictionary:
	var found := _find_matches()
	var events: Array = []
	var form_cols: Array = []
	var champs: Array = []
	for grp in found["cgroups"]:
		var f := _make_champion(grp)
		champs.append(f)
		var from := _merge_into(f["col"], grp, f)
		form_cols.append(f["col"])
		events.append({"type": "formation", "col": f["col"], "id": f["id"], "from": from, "champion": true})
		_formed(f)
	for vg in found["vgroups"]:
		var f := _make_formation(vg[1])
		var from := _merge_into(vg[0], vg[1], f)
		form_cols.append(vg[0])
		events.append({"type": "formation", "col": vg[0], "id": f["id"], "from": from})
		_formed(f)
	for eg in found["egroups"]:
		var f := _make_elite(eg[1])
		var from := _merge_into(eg[0], eg[1], f)
		form_cols.append(eg[0])
		events.append({"type": "formation", "col": eg[0], "id": f["id"], "from": from, "elite": true})
		_formed(f)

	var wall_cols: Array = []
	for hg in found["hgroups"]:
		for entry in hg:
			var col: Array = columns[entry[0]]
			var w: Dictionary
			if entry[2]: # its unit went into a banner: a wall with no soldier, in front, if the column has room
				if heights()[entry[0]] >= ROWS:
					continue
				w = _new_wall([], GameData.unit(entry[1]["unit"]).wall)
				col.insert(0, w)
			else:
				w = _make_wall(entry[1])
				col[_index_of(col, entry[1]["id"])] = w
			gain_meter(meter_share(float(mod("wall_meter", 0.0)))) # Stonemason's Pay
			wall_cols.append(entry[0])
			events.append({"type": "wall", "col": entry[0], "id": w["id"], "from": [entry[1]["id"]]})
			for e in hooked("on_wall"):
				e.on_wall(self, w)

	# Fortify: a champion that starts charging strengthens every wall of its side (those just made too).
	for f in champs:
		if f.get("skill", "") == "fortify":
			for e in pieces():
				if e[1]["kind"] == "wall":
					var add := int(int(e[1]["max_hp"]) * GameData.FORTIFY)
					e[1]["hp"] += add
					e[1]["max_hp"] += add

	var forms: int = found["cgroups"].size() + found["vgroups"].size() + found["egroups"].size()
	var fresh: Array = [] # new banners, which fuse if they stand right behind one of their colour and size
	for e in events:
		if e["type"] == "formation":
			fresh.append(e["id"])
	return {"formations": forms, "walls": wall_cols.size(), "groups": forms + found["hgroups"].size(),
		"form_cols": form_cols, "wall_cols": wall_cols, "events": events, "fresh": fresh}


## Tells the effects that a banner of this side started charging.
func _formed(f: Dictionary) -> void:
	for e in hooked("on_formation"):
		e.on_formation(self, f)


## Replace a match's members with the new piece f where the front member stood (in every column f
## takes). Returns the members' ids.
func _merge_into(c: int, members: Array, f: Dictionary) -> Array:
	var from: Array = []
	for m in members:
		from.append(m["id"])
	for k in span(c, f):
		var col: Array = columns[k]
		var idx := -1
		for m in members:
			var j := _index_of(col, m["id"])
			if j >= 0:
				idx = j if idx < 0 else mini(idx, j)
				col.remove_at(j)
		col.insert(idx, f)
	return from


## The formation fights as one troop, the type most of its members share, with that type's ATK as its
## power and its charge as its timer. 3 alike = empowered (+EMPOWERED_BONUS, less if the troop fills
## more than one of the army's core slots and none if it fills all three: GameData.EMPOWERED_BY_SLOTS),
## 2 alike = standard (the odd one only fills the rank), all different = neutral militia (which grows
## with its members' levels). "members" keeps the real units, which return to the reserve.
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
		var lv := 0.0
		for u in ids:
			lv += float(levels.get(u, 1)) / ids.size()
		var matk := float(mil["atk"]) + floorf(float(GameData.GROWTH["unit"]["atk"]) * (roundi(lv) - 1))
		return _formation(color, matk, int(mil["charge"]), float(mil["meter"]), ids, "militia", "neutral")
	var d := GameData.unit(troop)
	var atk := stat(troop, "atk")
	var meter_bonus := d.meter
	var rank := "standard"
	var share: float = GameData.EMPOWERED_BY_SLOTS[clampi(int(slots.get(troop, 1)), 1, GameData.SLOTS) - 1]
	if n == 3 and share > 0.0:
		rank = "empowered"
		atk *= 1.0 + (GameData.EMPOWERED_BONUS + float(mod("empowered_bonus", 0.0))) * share
		meter_bonus *= 1.0 + GameData.EMPOWERED_BONUS * share
	return _formation(color, atk, d.charge, meter_bonus, ids, troop, rank)


## A charging elite: the elite with the two units that stood behind it (members[0] is the elite). It
## fights as the elite, 2 rows tall. Elites and champions are never empowered (the user, 2026-12-05:
## with families, an army of one family made them empowered almost every time).
func _make_elite(members: Array) -> Dictionary:
	var e: Dictionary = members[0]
	var d := GameData.unit(e["unit"])
	var ids: Array = [e["unit"], members[1]["unit"], members[2]["unit"]]
	var atk := stat(e["unit"], "atk")
	var f := _formation(e["color"], atk, d.charge - int(mod("elite_charge_minus")), d.meter, ids, e["unit"],
		"standard")
	f["height"] = 2
	f["elite"] = true
	return _start_ramp(f)


## A charging champion: the champion with the 4 units that stood behind it (members[0] is the champion).
## It fights as the champion, 2 columns wide and 2 rows tall (never empowered, see _make_elite).
func _make_champion(members: Array) -> Dictionary:
	var ch: Dictionary = members[0]
	var d := GameData.unit(ch["unit"])
	var ids: Array = [ch["unit"]]
	for m in members.slice(1):
		ids.append(m["unit"])
	var atk := stat(ch["unit"], "atk")
	var f := _formation(ch["color"], atk, d.charge, d.meter, ids, ch["unit"], "standard")
	f["height"] = 2
	f["width"] = 2
	f["col"] = ch["col"]
	f["champion"] = true
	return _start_ramp(f)


## Elites and champions start charging at GameData.BIG_START of their power ("full"; Barding adds
## "big_start") and grow evenly to
## all of it by the time they strike (tick_formations), so they are easier to break early. Damage they
## take while charging is lost for good; the growth still comes.
func _start_ramp(f: Dictionary) -> Dictionary:
	f["full"] = f["power"]
	f["start"] = maxi(1, int(round(f["power"] * minf(1.0, GameData.BIG_START + float(mod("big_start", 0.0))))))
	f["charge"] = f["turns"]
	f["power"] = f["start"]
	return f


func _formation(color: int, atk: float, charge: int, meter_bonus: float, ids: Array, troop: String,
		rank: String) -> Dictionary:
	var bonus := float(mod("power_bonus", 0.0))
	var faster := int(mod("charge_minus"))
	if GameData.has_unit(troop) and GameData.unit(troop).role != "": # talents for a role (fast, heavy, special)
		bonus += float(mod("power_" + GameData.unit(troop).role, 0.0))
		faster += int(mod("charge_minus_" + GameData.unit(troop).role)) # Quick Rein
	if hp * 2 < max_hp: # Berserker
		bonus += float(mod("rage", 0.0))
	var power := int(round(atk * (1.0 + bonus))) + int(mod("power_plus"))
	_next_id += 1
	return {"id": _next_id, "kind": "formation", "color": color, "power": power, "max_power": power,
		"base": power, "turns": maxi(1, charge - faster), "height": 3, "members": ids,
		"troop": troop, "rank": rank, "meter": meter_bonus, "skill": GameData.skill_of(troop)}


## A wall's strength grows with the hero's level (GameData.wall_hp), plus the hero's bonus; a unit with
## Shield wall (UnitDef.wall) and the hero's "wall_share" make it a share stronger (added, rounded down).
func _make_wall(u: Dictionary) -> Dictionary:
	return _new_wall([u["unit"]], GameData.unit(u["unit"]).wall)


## A wall of this side's strength, a share stronger (Shield wall), made of these units.
func _new_wall(members: Array, unit_share: float = 0.0) -> Dictionary:
	var share := unit_share + float(mod("wall_share", 0.0))
	var hp_ := int((GameData.wall_hp(level) + int(mod("wall_hp"))) * (1.0 + share))
	_next_id += 1
	return {"id": _next_id, "kind": "wall", "color": -1, "hp": hp_, "max_hp": hp_, "base": hp_, "height": 1,
		"members": members}


static func _index_of(col: Array, pid: int) -> int:
	for i in col.size():
		if col[i]["id"] == pid:
			return i
	return -1
