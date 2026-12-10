class_name HeroDef
extends ContentDef
## A hero: one the player leads (GameData.hero) or one they fight (GameData.enemy_heroes, boss). See
## GameData's HERO_DATA and ENEMY_DATA.

var title := ""
var hp_scale := 1.0 ## player heroes: HP is GameData.hero_hp(level, hp_scale); an enemy's depends on where it is met (RunState.enemy_for)
var slots: Array = [] ## its 3 core slots' troops (the Grey Emperor has 4)
var big: Dictionary = {} ## player heroes: {elite or champion id: count} it brings
var elite := "" ## enemies: the elite they field (how many depends on the place)
var champion := "" ## enemies: the champion they field at elite places and the keep
var mods: Dictionary = {} ## its passive: numbers and rule effects (see GameData, above HERO_DATA)
var passive_desc := ""
var ability := "" ## GameData.ABILITIES
var campaign := false ## a hero the campaign follows, not offered in the quick fight (Rook)


## "Marshal Ilsa the Unbending"
func full_name() -> String:
	return name if title == "" else "%s %s" % [name, title]
