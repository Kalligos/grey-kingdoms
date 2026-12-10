class_name Equipment
extends RefCounted
## What one hero wears and carries (DESIGN.md, Heroes, Equipment). Made for the campaign first, where every
## hero has their own and unworn items wait in a shared stash; the quick fight's RunState keeps its one
## hero's and a pack. Relics and gear are worn in slots that open with the hero's level (SLOTS), and each
## takes affinity points (ItemDef.affinity) out of the hero's (points_at), so a strong item crowds out
## others (the user, 2026-12-10: slots by level, and affinity points to balance strong items). Potions
## ride on a belt of BELT and take no points.
## An item the hero holds is an entry: {"id"}, and gear also "left", the battles it has left.

## The slots open at each level: [level, relic, gear, either kind] (first draft).
const SLOTS := [[1, 1, 1, 0], [3, 1, 1, 1], [5, 1, 1, 2], [8, 1, 1, 3]]
const BELT := 3

var worn: Array = [] ## relics and gear: entries
var belt: Array = [] ## potion ids


## Slots open at a level: {relic, gear, either}.
static func slots_at(level: int) -> Dictionary:
	var row: Array = SLOTS[0]
	for s in SLOTS:
		if level >= int(s[0]):
			row = s
	return {"relic": row[1], "gear": row[2], "either": row[3]}


## A hero's affinity points at a level (first draft: 3 at level 1, 12 at level 10).
static func points_at(level: int) -> int:
	return 2 + level


static func entry(id: String) -> Dictionary:
	var e := {"id": id}
	if GameData.item(id).kind == "gear":
		e["left"] = GameData.item(id).durability
	return e


func points_used() -> int:
	var n := 0
	for e in worn:
		n += GameData.item(e["id"]).affinity
	return n


func has(id: String) -> bool:
	for e in worn:
		if e["id"] == id:
			return true
	return belt.has(id)


## Why the item can't be worn at this level, or "" if it can: every slot of its kind taken, not enough
## affinity points left, or already worn. Potions go on the belt.
func why_not(id: String, level: int) -> String:
	var d := GameData.item(id)
	if d.kind == "potion":
		return "The belt is full." if belt.size() >= BELT else ""
	for e in worn:
		if e["id"] == id:
			return "Already worn."
	var n := {"relic": 0, "gear": 0}
	for e in worn:
		n[GameData.item(e["id"]).kind] += 1
	n[d.kind] += 1
	var s := slots_at(level)
	if maxi(0, n["relic"] - s["relic"]) + maxi(0, n["gear"] - s["gear"]) > int(s["either"]):
		return "No %s slot free." % d.kind
	if points_used() + d.affinity > points_at(level):
		return "Needs %d affinity, %d left." % [d.affinity, points_at(level) - points_used()]
	return ""


## Wears (or belts) an entry if it fits; returns whether it did.
func wear(e: Dictionary, level: int) -> bool:
	if why_not(e["id"], level) != "":
		return false
	if GameData.item(e["id"]).kind == "potion":
		belt.append(e["id"])
	else:
		worn.append(e.duplicate())
	return true


## Takes off the worn entry at i (relics and gear) and returns it.
func take_off(i: int) -> Dictionary:
	return worn.pop_at(i)


## The numbers and rules the worn relics and gear add to the hero's (GameData, above HERO_DATA).
func mods() -> Dictionary:
	var m := {}
	for e in worn:
		var src: Dictionary = GameData.item(e["id"]).mods
		for k in src:
			m[k] = m.get(k, 0) + src[k]
	return m


## What the hero can use in a battle: the belt's potions and the worn relics' powers (BattleSide.items).
func battle_items() -> Array:
	var out: Array = []
	for id in belt:
		out.append({"id": id, "used": false})
	for e in worn:
		if GameData.item(e["id"]).use != "":
			out.append({"id": e["id"], "used": false})
	return out


## After a battle: the potions used come off the belt and every worn gear loses 1 durability. used: the
## battle's items (BattleSide.items). Returns the names of the gear that broke.
func after_battle(used: Array) -> Array:
	for it in used:
		if it["used"] and GameData.item(it["id"]).kind == "potion":
			belt.erase(it["id"])
	var broke: Array = []
	for i in range(worn.size() - 1, -1, -1):
		if worn[i].has("left"):
			worn[i]["left"] = int(worn[i]["left"]) - 1
			if worn[i]["left"] <= 0:
				broke.push_front(GameData.item(worn[i]["id"]).name)
				worn.remove_at(i)
	return broke


func to_dict() -> Dictionary:
	return {"worn": worn.duplicate(true), "belt": belt.duplicate()}


static func from_dict(d: Dictionary) -> Equipment:
	var q := Equipment.new()
	q.worn = d.get("worn", []).duplicate(true)
	q.belt = d.get("belt", []).duplicate()
	return q
