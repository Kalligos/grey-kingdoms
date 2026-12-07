class_name UnitDef
extends ContentDef
## A troop type: a core unit, an elite or a champion (GameData.unit). What each field means is written
## above GameData's tables (UNIT_DATA, ELITE_DATA, CHAMPION_DATA).

var tier := "unit" ## "unit" (core), "elite" or "champion"
var glyph := "" ## core units: the letter the sims print
var atk := 0 ## at level 1: the formation's power
var hp := 0 ## toughness while idle
var charge := 0 ## turns to charge
var wall: float = 0.0 ## core units: share added to a wall's strength (Shield wall)
var meter: float = 0.0 ## share of the hero meter its banner adds when it strikes (Lore)
var family := ""
var role := "" ## core units: "fast", "heavy" or "special"
var skill := "" ## GameData.SKILLS


func is_core() -> bool:
	return tier == "unit"
