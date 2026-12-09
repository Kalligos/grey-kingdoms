class_name Effects
extends RefCounted
## The rule effects (see Effect), each switched on by a mod key. A mod key that isn't here is a plain
## number (GameData lists them above HEROES).

static var _extra := {} ## key -> script, effects registered at run time (the tests' own)


## The effect a mod key switches on, or null if the key is a plain number.
static func make(key: String) -> Effect:
	match key:
		"free_reinforce":
			return FreeReinforce.new()
		"wall_thorns":
			return WallThorns.new()
		"wall_mend":
			return WallMend.new()
	if _extra.has(key):
		return _extra[key].new()
	return null


## The effects a side's mods switch on, in the mods' order.
static func from_mods(mods: Dictionary) -> Array:
	var out: Array = []
	for k in mods:
		var e := make(k)
		if e != null:
			e.key = k
			e.value = mods[k]
			out.append(e)
	return out


## Lets a mod key switch on an effect defined elsewhere (the tests use it).
static func register(key: String, script: Script) -> void:
	_extra[key] = script


## "free_reinforce": N (Oro: 1; 2 from 2026-12-05 to 12-07). Calling reinforcements costs no action; with N above 1, only once every N
## of the side's turns. side.state["free_at"]: the side's turn from which it is free again.
class FreeReinforce extends Effect:
	func hooks() -> Array:
		return ["reinforce_cost", "on_reinforce"]

	func reinforce_cost(side, cost: int) -> int:
		if int(value) > 0 and side.side_turns >= int(side.state.get("free_at", 0)):
			return 0
		return cost

	func on_reinforce(side, cost: int) -> void:
		if cost == 0 and int(value) > 1:
			side.state["free_at"] = side.side_turns + int(value)


## "wall_thorns": share (Ilsa: 0.5). The side's walls strike back at the hero whose banner hit them, for
## this share of the damage they took (rounded down), unless that strike felled the side's hero. The
## damage goes in the strike's "thorns". BattleAI.forecast models it from the same mod.
class WallThorns extends Effect:
	func hooks() -> Array:
		return ["on_struck"]

	func on_struck(side, attacker, r: Dictionary) -> void:
		if float(value) <= 0.0 or side.hp <= 0:
			return
		var soaked := 0
		for h in r["hits"]:
			if h["wall"]:
				soaked += int(h["dmg"])
		for sd in r["sides"]:
			for h in sd["hits"]:
				if h["wall"]:
					soaked += int(h["dmg"])
		var thorns := int(soaked * float(value))
		attacker.hp = maxi(0, attacker.hp - thorns)
		r["thorns"] = int(r["thorns"]) + thorns


## "wall_mend": share (Ilsa's talent Mending Crews: 1). At the start of the side's turn its walls win back
## this share of the strength they have lost (rounded up), up to their full strength.
class WallMend extends Effect:
	func hooks() -> Array:
		return ["on_turn_start"]

	func on_turn_start(side) -> void:
		for e in side.pieces():
			var p: Dictionary = e[1]
			if p["kind"] == "wall" and int(p["hp"]) > 0 and int(p["hp"]) < int(p["max_hp"]):
				var lost: int = int(p["max_hp"]) - int(p["hp"])
				p["hp"] = mini(int(p["max_hp"]), int(p["hp"]) + ceili(lost * float(value)))
