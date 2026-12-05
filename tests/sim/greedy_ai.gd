extends RefCounted
## The greedy one-action AI the game used before the two-action planner (BattleAI), frozen as a
## baseline for the balance sims (run_sims.gd, the "ai" army option). Not used by the game.

const LINK_WEIGHT := 3.0


static func choose(me: BattleSide, foe: BattleSide) -> Dictionary:
	if me.can_use_ability():
		return {"type": "ability"}
	var on_board := me.units_on_board()
	var total := on_board + me.reserve.size()
	if me.can_reinforce() and (me.reinforce_cost() == 0 or float(on_board) / maxf(1.0, total) < 0.6):
		return {"type": "reinforce"}

	var base := _potential(me)
	var best := {"type": "end"}
	var best_score := 0.5
	for a in BattleSide.COLS:
		for b in BattleSide.COLS:
			if not me.can_move(a, b):
				continue
			var s := me.clone()
			var score := _score(s.move(a, b), s, foe, base) + randf() * 0.2
			if score > best_score:
				best_score = score
				best = {"type": "move", "a": a, "b": b}
	for c in BattleSide.COLS:
		for i in me.columns[c].size():
			if not me.can_delete(c, i):
				continue
			var s := me.clone()
			var score := _score(s.delete(c, i), s, foe, base) - 0.75 + randf() * 0.2
			var p: Dictionary = me.columns[c][i]
			if p["kind"] == "wall":
				score -= 2.0 + p["hp"] # a wall is worth keeping unless the gap sets off something good
			if score > best_score:
				best_score = score
				best = {"type": "delete", "c": c, "i": i}
	if best["type"] == "end" and me.can_reinforce():
		return {"type": "reinforce"}
	return best


static func _score(r: Dictionary, s: BattleSide, foe: BattleSide, base: float) -> float:
	var v: float = r["formations"] * 10.0 + r["walls"] * 2.0 + r["bonus"] * 6.0
	for e in r["events"]:
		if e["type"] == "formation":
			for p in s.columns[e["col"]]:
				if p["id"] == e["id"]:
					v += p.get("full", p["power"]) # empowered and strong troops are worth building
					v += _bonk(e["col"], p, foe)
					v += s.link_partners(p) * LINK_WEIGHT # will strike linked with another banner
	for c in r["form_cols"]:
		var soak := 0
		for t in foe.in_path([c]):
			soak += BattleSide.toughness(t[1])
		v += 4.0 if soak < 4 else 0.0 # likely to reach the hero
	for c in r["wall_cols"]:
		for p in foe.columns[c]:
			if p["kind"] == "formation":
				v += 2.5 # wall in the path of an incoming attack
	return v + (_potential(s) - base) * 1.5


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


## A new formation that will strike before an enemy elite or champion charging in its path, with enough
## power left after what stands in front to break it then: worth part of what that piece would deal
## (they start weak and grow, so early hits pay; see BattleSide._start_ramp).
static func _bonk(c: int, p: Dictionary, foe: BattleSide) -> float:
	var power: int = p.get("full", p["power"])
	var soak := 0
	for t in foe.in_path(BattleSide.span(c, p)):
		var q: Dictionary = t[1]
		if q["kind"] == "formation" and q.has("full") and int(q["turns"]) > int(p["turns"]):
			# by our strike the foe's turns have ticked p.turns times: what it will have grown by then
			var grow := BattleSide.ramp_at(q, int(q["turns"]) - int(p["turns"])) - BattleSide.ramp_at(q, q["turns"])
			if power - soak >= int(q["power"]) + grow:
				return q["full"] * 0.5
			return 0.0
		soak += BattleSide.toughness(q)
		if soak >= power:
			return 0.0
	return 0.0
