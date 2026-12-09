class_name TalentDef
extends ContentDef
## A talent: what a hero picks when it gains a level (GameData.TALENT_DATA). Each level offers two at
## random from the hero's own pool, none taken twice (RunState.talent_offers; the campaign will offer
## less at random, the user, 2026-12-08). Talents last for the run.

var hero := "" ## whose pool it is in (GameData.hero)
var mods: Dictionary = {} ## numbers and rule effects, summed with the hero's and the relics' (see GameData, above HERO_DATA)
