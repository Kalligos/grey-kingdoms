class_name Campaign
extends RefCounted
## The campaign's progress in a save slot (2026-12-10): the chapter, the step of its script it is on
## (Chapters), the gold, the troop types' levels and story flags. The hero the chapter follows (Rook in
## Chapter 0) is RunState's hero, as in the quick fight. No autoloads here, so the tests can use it.

## What the camps on the war road charge (Chapters, "camps"; first draft, 2026-12-12): training a core troop
## type to a level, a potion, and gear by the affinity it takes (the stronger, the dearer). The battles of
## Chapter 0's Part Two pay 230 gold in all: about three troop levels and a few items.
const TROOP_PRICE := {2: 20, 3: 30, 4: 60, 5: 100}
const POTION_PRICE := 15
const GEAR_PRICE := 25 ## and 5 a point of affinity

var chapter := 0
var step := 0
var part := "" ## the part of the chapter, from its last title card: what the save slot shows
var gold := 0
## Troop type -> level (1 if not here). The campaign's troops don't train with the hero: the story and,
## later, gold raise them (DESIGN.md, Chapter 0).
var troops: Dictionary = {}
var flags: Dictionary = {}


## The step being played ({} past the end).
func current() -> Dictionary:
	var st := Chapters.steps(chapter)
	return st[step] if step >= 0 and step < st.size() else {}


func troop_level(id: String) -> int:
	return int(troops.get(id, 1))


## {id: level} for BattleSide.levels.
func troop_levels(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = troop_level(id)
	return out


## Every troop type here goes up to at least its level.
func raise_troops(to: Dictionary) -> void:
	for id in to:
		troops[id] = clampi(maxi(troop_level(id), int(to[id])), 1, GameData.MAX_UNIT_LEVEL)


static func troop_price(level: int) -> int:
	return int(TROOP_PRICE.get(level, 999))


static func item_price(id: String) -> int:
	var d := GameData.item(id)
	return POTION_PRICE if d.kind == "potion" else GEAR_PRICE + 5 * d.affinity


func to_dict() -> Dictionary:
	return {"chapter": chapter, "step": step, "part": part, "gold": gold, "troops": troops.duplicate(),
		"flags": flags.duplicate(true)}


static func from_dict(d: Dictionary) -> Campaign:
	var c := Campaign.new()
	c.chapter = int(d["chapter"])
	c.step = int(d["step"])
	c.part = str(d.get("part", ""))
	c.gold = int(d.get("gold", 0))
	c.troops = d.get("troops", {}).duplicate()
	c.flags = d.get("flags", {}).duplicate(true)
	return c


## A battle's enemy (Chapters, battles' "enemy") as the battle wants it: {name, mods, ability, army, level,
## hp, levels}. Its HP is hp_share of a hero's at its level; its troops train with its level
## (GameData.troop_levels) unless "troops" sets them.
static func enemy(def: Dictionary) -> Dictionary:
	var lv := clampi(int(def.get("level", 1)), 1, GameData.MAX_LEVEL)
	var army := GameData.army_list(def["slots"], def.get("big", {}), int(def.get("per_slot", GameData.SLOT_SIZE)))
	var ids: Array = GameData.slot_counts(army).keys()
	var levels := GameData.troop_levels(ids, lv)
	for id in def.get("troops", {}):
		levels[id] = int(def["troops"][id])
	return {"name": def["name"], "mods": def.get("mods", {}).duplicate(true), "ability": str(def.get("ability", "")),
		"army": army, "level": lv, "hp": GameData.hero_hp(lv, float(def.get("hp_share", 0.5))), "levels": levels}
