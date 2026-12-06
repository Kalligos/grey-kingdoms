class_name ItemDef
extends ContentDef
## Something a hero carries. Only relics so far (GameData.RELIC_DATA): they never wear out. Gear with
## durability and single-use potions come with M3 (DESIGN.md, Equipment).

var kind := "relic"
var mods: Dictionary = {} ## numbers and rule effects, summed with the hero's (see GameData, above HERO_DATA)
