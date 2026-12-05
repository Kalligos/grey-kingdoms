class_name BattleAI
extends RefCounted
## Plans two actions ahead. Every legal first action (a move or a dismiss) is tried on a cloned board;
## the most promising few are followed by every legal second action. A plan scores what its actions
## build (formations, walls, links, combos, set-ups for later matches) plus how the coming strikes play
## out after it (forecast: both sides' charging banners strike in turn order, with no further actions).
## The forecast is what makes it defend and bonk: pieces in the path of a big enemy charge soak it, and
## a formation that strikes an enemy elite or champion before it has grown breaks it (or snipes power
## off it) before it can strike (see BattleSide._start_ramp).
## The tests/sim/greedy_ai.gd baseline is the one-action AI this replaced.

const LINK_WEIGHT := 3.0
## The settings below are static vars so the sims can try others (run_sims.gd, the fourth argument).
## Tuned against the greedy AI (2026-12-05, 180 battles each): weight 2 beat 1, 1.5 and 3; discount
## 0.93 beat 0.9 and 0.97; lethal 30 or 60 made no difference.
## First actions that get a second one planned after them, best first. 8 wins about 3 points more
## often but thinks 30% longer (a "hard" setting, perhaps).
static var beam := 4
## Hero damage in the forecast against what a plan builds: 1 HP = this many points (a new formation is
## worth 10 + its power).
static var forecast_weight := 2.0
## Each side-turn further ahead counts this much less in the forecast (both sides act in between).
static var discount := 0.93
## Bonus (or penalty) when the forecast fells a hero.
static var lethal := 60.0


## actions_left: actions this side still has this turn (a second action is only planned if it will get
## one, counting the bonus actions the first one earns).
static func choose(me: BattleSide, foe: BattleSide, actions_left: int = 2) -> Dictionary:
	if me.can_use_ability():
		return {"type": "ability"}
	var on_board := me.units_on_board()
	var total := on_board + me.reserve.size()
	if me.can_reinforce() and (me.reinforce_cost() == 0 or float(on_board) / maxf(1.0, total) < 0.6):
		return {"type": "reinforce"}

	var ctx := {}
	var now := {"potential": _potential(me), "forecast": forecast(me, foe, ctx)}
	var firsts := _options(me, foe, now, ctx)
	for o in firsts:
		o["score"] += randf() * 0.2
	firsts.sort_custom(func(x, y): return x["score"] > y["score"])
	var best := {"type": "end"}
	var best_score := 0.5
	for i in firsts.size():
		var o: Dictionary = firsts[i]
		var score: float = o["score"]
		if i < beam and actions_left - 1 + int(o["bonus"]) > 0:
			for t in _options(o["side"], foe, o, ctx):
				score = maxf(score, o["score"] + t["score"])
		if score > best_score:
			best_score = score
			best = o["action"]
	if best["type"] == "end" and me.can_reinforce():
		return {"type": "reinforce"}
	return best


## Every legal move and dismiss from this board, each tried on a clone and scored against "from" (the
## potential and forecast of the board it starts from): {action, side (the board after it), score,
## bonus, potential, forecast}.
static func _options(me: BattleSide, foe: BattleSide, from: Dictionary, ctx: Dictionary) -> Array:
	var out: Array = []
	for a in BattleSide.COLS:
		for b in BattleSide.COLS:
			if not me.can_move(a, b):
				continue
			var s := me.clone()
			out.append(_option({"type": "move", "a": a, "b": b}, s, s.move(a, b), foe, from, ctx, 0.0))
	for c in BattleSide.COLS:
		for i in me.columns[c].size():
			if not me.can_delete(c, i):
				continue
			var p: Dictionary = me.columns[c][i]
			if BattleSide.is_wide(p) and p["col"] != c:
				continue # the same champion from its left column
			var cost := 0.75
			if p["kind"] == "wall":
				cost += 2.0 + p["hp"] # a wall is worth keeping unless the gap sets off something good
			var s := me.clone()
			out.append(_option({"type": "delete", "c": c, "i": i}, s, s.delete(c, i), foe, from, ctx, cost))
	return out


static func _option(action: Dictionary, s: BattleSide, r: Dictionary, foe: BattleSide, from: Dictionary,
		ctx: Dictionary, cost: float) -> Dictionary:
	var pot := _potential(s)
	var fc := forecast(s, foe, ctx)
	var score: float = _built(r, s) + (pot - from["potential"]) * 1.5 \
		+ (fc - from["forecast"]) * forecast_weight - cost
	return {"action": action, "side": s, "score": score, "bonus": r["bonus"], "potential": pot,
		"forecast": fc}


## What an action built: new formations (more for strong, empowered and linked ones; a fusion for what it
## added), walls and the bonus actions it earned.
static func _built(r: Dictionary, s: BattleSide) -> float:
	var v: float = r["formations"] * 10.0 + r["walls"] * 2.0 + r["bonus"] * 6.0
	for e in r["events"]:
		if e["type"] == "fusion":
			v += e["gain"]
		elif e["type"] == "formation":
			for p in s.columns[e["col"]]:
				if p["id"] == e["id"]:
					v += p.get("full", p["power"]) # empowered and strong troops are worth building
					v += s.link_partners(p) * LINK_WEIGHT # will strike linked with another banner
	return v


## How the coming strikes play out if neither side acts again: every charging banner on both boards
## strikes in turn order (the foe's next turn first; ready banners of a colour link), meeting the
## pieces in its path as they stand by then (charging elites and champions grow, see
## BattleSide.ramp_at). Returns the damage to the foe's hero minus the damage to ours, each side-turn
## further ahead discounted, plus or minus "lethal" if a hero falls. Skills count (BattleSide.hit_rate,
## Pursuit), except Two heads' side strikes and Regrowth; so do walls that hit back (wall_thorns). Gaps
## closing and the matches they set off are left out. ctx caches what only depends on the foe's board,
## which is the same for every plan (pass a new Dictionary for each foe board).
static func forecast(me: BattleSide, foe: BattleSide, ctx: Dictionary) -> float:
	var sides := [foe, me] # the foe strikes first
	if not ctx.has("foe_charging"):
		ctx["foe_charging"] = _charging(foe)
		ctx["foe_paths"] = {}
	var charging := [ctx["foe_charging"], _charging(me)] # [columns, piece] per side
	var last := 0
	for k in 2:
		for c in charging[k]:
			last = maxi(last, int(c[1]["turns"]))
	if last == 0:
		return 0.0
	var paths := [ctx["foe_paths"], {}]
	var hp := [foe.hp, me.hp]
	var hurt := [{}, {}] # piece id -> damage taken in the forecast, per side
	var gone := [{}, {}] # piece ids destroyed or already struck
	var value := 0.0
	var w := 1.0
	for step in 2 * last:
		var k := step % 2
		var ticks := step / 2 + 1 # side k's turns so far, this one included
		var ready: Array = []
		var colours := {}
		for c in charging[k]:
			var p: Dictionary = c[1]
			if int(p["turns"]) == ticks and not gone[k].has(p["id"]):
				ready.append(c)
				colours[p["color"]] = colours.get(p["color"], 0) + 1
		for c in ready:
			var p: Dictionary = c[1]
			gone[k][p["id"]] = true
			var power := _power_then(p, 0) - int(hurt[k].get(p["id"], 0))
			var n: int = colours[p["color"]]
			if n >= 2:
				power = int(round(power * (1.0 + sides[k].link_bonus(n))))
			var j := 1 - k
			var skill: String = p.get("skill", "")
			var first := true
			var soaked := 0 # damage walls took, for walls that hit back ("wall_thorns")
			for e in _path(sides[j], c[0], paths[j]):
				if power <= 0:
					break
				var q: Dictionary = e[1]
				if gone[j].has(q["id"]):
					continue
				var rate := BattleSide.hit_rate(skill, q, first)
				if rate <= 0.0:
					continue
				first = false
				var left := int(q["turns"]) - _ticks(j, step) if q["kind"] == "formation" else 0
				var tough := _power_then(q, left) - int(hurt[j].get(q["id"], 0)) \
					if q["kind"] == "formation" else int(q["hp"]) - int(hurt[j].get(q["id"], 0))
				var cost := ceili(tough / rate)
				if power >= cost:
					power -= cost
					gone[j][q["id"]] = true
					if q["kind"] == "wall":
						soaked += tough
				elif BattleSide.is_idle(q): # an idle piece that is hit always falls
					gone[j][q["id"]] = true
					power = 0
				else:
					hurt[j][q["id"]] = int(hurt[j].get(q["id"], 0)) + floori(power * rate)
					if q["kind"] == "wall":
						soaked += floori(power * rate)
					power = 0
			if power > 0 and skill == "pursuit":
				power += int(power * GameData.PURSUIT)
			var sign := 1.0 if k == 1 else -1.0
			if power > 0:
				hp[j] -= power # a strike that fells the hero still counts in full, so soaking part of it pays
				value += sign * w * power
				if hp[j] <= 0:
					return value + sign * lethal
			var thorns := int(soaked * float(sides[j].mod("wall_thorns", 0.0)))
			if thorns > 0: # the struck walls hit back at the striker's hero
				hp[k] -= thorns
				value -= sign * w * thorns
				if hp[k] <= 0:
					return value - sign * lethal
		w *= discount
	return value


## A side's charging banners: [[columns, piece], ...].
static func _charging(s: BattleSide) -> Array:
	var out: Array = []
	for e in s.pieces():
		if e[1]["kind"] == "formation":
			out.append([BattleSide.span(e[0], e[1]), e[1]])
	return out


## Turns side j has had by forecast step "step" (side 0, the foe, moves on even steps).
static func _ticks(j: int, step: int) -> int:
	return 0 if step < j else (step - j) / 2 + 1


## A charging banner's power (its toughness) with "left" turns to go, before any damage it takes in the
## forecast: an elite or champion keeps growing (the damage it already took stays lost).
static func _power_then(p: Dictionary, left: int) -> int:
	if not p.has("full"):
		return p["power"]
	var taken := BattleSide.ramp_at(p, p["turns"]) - int(p["power"])
	return BattleSide.ramp_at(p, maxi(0, left)) - maxi(0, taken)


static func _path(s: BattleSide, cols: Array, cache: Dictionary) -> Array:
	var key := str(cols)
	if not cache.has(key):
		cache[key] = s.in_path(cols)
	return cache[key]


## Rough "how close am I to new matches" heuristic: stacked neighbours that chain (more if they share a
## type, since that builds a standard or empowered formation), units of an elite's or a champion's
## colour right behind it (more if of its family), and same-colour row neighbours.
static func _potential(s: BattleSide) -> float:
	var v := 0.0
	for c in BattleSide.COLS:
		var col: Array = s.columns[c]
		for i in range(1, col.size()):
			var a: Dictionary = col[i - 1]
			if s.chains(a, col[i]):
				v += 1.0
				if a["unit"] == col[i]["unit"]:
					v += 0.5
			elif a["kind"] == "elite" and BattleSide._is_unit(col[i], a["color"]):
				v += 1.5
				if _family(col[i]) == GameData.ELITES[a["unit"]]["family"]:
					v += 0.5
			elif a["kind"] == "champion":
				if not s._joins_champion(a, col[i]):
					v -= 0.75 # blocks it: only units of its colour right behind it make it charge
					continue
				v += 1.5 # per half; the second unit behind it is counted below
				if _family(col[i]) == GameData.CHAMPIONS[a["unit"]]["family"]:
					v += 0.25
				if i + 1 < col.size() and s._joins_champion(a, col[i + 1]):
					v += 1.5
	var g := s._grid()
	for r in BattleSide.ROWS:
		for c in BattleSide.COLS - 1:
			var a = g[c][r]
			if a != null and a["kind"] == "unit" and BattleSide._is_unit(g[c + 1][r], a["color"]):
				v += 0.5
	return v


static func _family(p: Dictionary) -> String:
	return GameData.UNITS[p["unit"]]["family"]
