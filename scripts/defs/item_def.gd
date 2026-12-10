class_name ItemDef
extends ContentDef
## Something a hero carries (DESIGN.md, Heroes, Equipment): a relic, which lasts (GameData.RELIC_DATA),
## gear, which wears out after "durability" battles (GEAR_DATA), or a potion, used once (POTION_DATA).
## Relics and gear are worn in slots and take "affinity" points (Equipment). A potion, and a relic with
## a power, has a "use" (BattleSide.use_item): what it does, its "amount" and what the player taps
## ("target").

var kind := "relic" ## "relic", "gear" or "potion" (set from the table it is in)
var mods: Dictionary = {} ## numbers and rule effects, summed with the hero's (see GameData, above HERO_DATA)
var affinity := 1 ## points it takes out of the hero's while worn (Equipment.points_at); potions none
var durability := 0 ## gear: the battles it lasts
var use := "" ## potions and relic powers: the effect in battle (BattleSide.use_item)
var amount := 0.0 ## its number: a share, actions or turns
var target := "" ## what the player taps for it: "foe_col", "my_col", "my_banner", "my_unit", or "" (none)
