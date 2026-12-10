class_name GameData
extends RefCounted
## All static content: units, heroes, abilities, relics, enemies. The content is written as literal
## tables (the *_DATA consts) and read through typed definitions (the user, 2026-12-06: classes in code,
## not .tres files): unit() gives a UnitDef, hero() a HeroDef, item() an ItemDef. Read the tables only
## through those.

const COLORS := [Color(0.85, 0.33, 0.31), Color(0.29, 0.56, 0.85), Color(0.36, 0.72, 0.36)]
const COLOR_NAMES := ["Crimson", "Azure", "Verdant"]

## A formation fights as one troop type, picked from its three members:
##   3 of a type   -> empowered: that type, + EMPOWERED_BONUS
##   2 of a type   -> standard: that type (the odd member only fills the rank)
##   all different -> neutral: MILITIA
## atk IS the formation's power and charge its timer: what the stats say is what the banner shows.
## meter: share of the hero's meter (see ABILITIES) its formation adds when it strikes. hp: toughness while idle.
## wall: share added to a wall's strength when this unit becomes one (Shield wall: 0.5 = +50%).
## family: see FAMILIES. skill: see SKILLS.
## role: as in Clash of Heroes, each hero's cores should have one "fast", one "heavy" (hard-hitting) and
## one "special" type (the user, 2026-12-05).
## Charge times: mostly 2 or 3 turns, a few 4; Archers strike after 1.
## Numbers start small (2026-12-04, the user's call) so that upgrades can grow them later.
const UNIT_DATA := {
	"spear": {"name": "Spearman", "glyph": "S", "atk": 3, "hp": 1, "charge": 3, "wall": 0, "meter": 0,
		"family": "foot", "role": "special", "skill": "pikes", "desc": "Reliable line infantry."},
	"archer": {"name": "Archer", "glyph": "A", "atk": 2, "hp": 1, "charge": 1, "wall": 0, "meter": 0,
		"family": "riders", "role": "fast", "skill": "volley", "desc": "Fragile, but strikes after a single turn."},
	"brute": {"name": "Brute", "glyph": "B", "atk": 5, "hp": 2, "charge": 4, "wall": 0, "meter": 0,
		"family": "wild", "role": "heavy", "skill": "smash", "desc": "Slow to rouse, devastating when it lands."},
	"shield": {"name": "Shieldbearer", "glyph": "H", "atk": 2, "hp": 2, "charge": 3, "wall": 0.5, "meter": 0,
		"family": "foot", "role": "special", "skill": "shield_wall", "desc": "Builds much sturdier walls."},
	"man_at_arms": {"name": "Man-at-arms", "glyph": "P", "atk": 5, "hp": 2, "charge": 4, "wall": 0, "meter": 0,
		"family": "foot", "role": "heavy", "skill": "poleaxe", "desc": "A soldier in plate with a poleaxe. Fells giants."},
	"rider": {"name": "Outrider", "glyph": "R", "atk": 4, "hp": 1, "charge": 3, "wall": 0, "meter": 0,
		"family": "riders", "role": "heavy", "skill": "pursuit", "desc": "Strong all-rounder."},
	"mystic": {"name": "Mystic", "glyph": "M", "atk": 3, "hp": 1, "charge": 2, "wall": 0, "meter": 0.125, # an eighth of the meter (half until 2026-12-07, a quarter until 12-09)
		"family": "wild", "role": "special", "skill": "lore", "desc": "Its formations feed your hero's ability meter."},
}

## Families group troop types (first draft, 2026-12-04); every family has an elite and a champion.
## They gave elites and champions an empowered bonus until 2026-12-05, when the user removed it (an
## army of one family made it near certain), so families have no effect in battle for now.
const FAMILIES := {
	"foot": {"name": "Footmen", "desc": "Line infantry: Spearmen, Shieldbearers and Men-at-arms."},
	"riders": {"name": "Riders", "desc": "Light, quick troops: Outriders and Archers."},
	"wild": {"name": "Old Ways", "desc": "Wild folk of the hills: Brutes and Mystics."},
}

## Elites are 1 column wide and 2 rows tall. An idle elite charges when two units of its colour stand
## right behind it: they join it, and the charging elite stays 2 rows tall. Any two units work. Elites
## and champions are never empowered.
## atk, charge, meter and hp mean the same as in UNIT_DATA. Never become walls.
## Elites and champions start charging at BIG_START of their power and grow to all of it by the time
## they strike (the user's rule, 2026-12-04: bonk them early). Charge times follow Clash of Heroes:
## elites mostly 4, a few 2-3; champions 4-6.
## Draft numbers (2026-12-04), scaled from Clash of Heroes at about 0.8x: an elite hits about 3x a
## core formation of the level it joins at (cores at level 2-3), a champion about 9x (cores at 3-4).
const ELITE_DATA := {
	"warden": {"name": "Warden", "atk": 13, "hp": 4, "charge": 4, "meter": 0, "family": "foot",
		"skill": "brace",
		"desc": "Armoured halberdier. Hard to break while it waits."},
	"knight": {"name": "Knight", "atk": 12, "hp": 3, "charge": 3, "meter": 0, "family": "riders",
		"skill": "lance",
		"desc": "A lance at full tilt."},
	"wodewose": {"name": "Wodewose", "atk": 16, "hp": 3, "charge": 4, "meter": 0, "family": "wild",
		"skill": "regrowth",
		"desc": "The wild man of the woods. Slow, and crushing."},
}


## Champions are 2 columns wide and 2 rows tall. An idle champion charges when two units of its colour
## stand right behind each of its halves (4 in all): they join it, and it charges as one 2x2 banner down
## both its columns with one pool of power, meeting the nearest enemy piece in either column first.
## Any four units work (never empowered). Never become walls.
## The rule sims also try "only 4 of its family" (CHFAM in run_sims.gd).
const CHAMPION_DATA := {
	"castellan": {"name": "Castellan", "atk": 50, "hp": 12, "charge": 5, "meter": 0, "family": "foot",
		"skill": "fortify",
		"desc": "A commander in full plate behind a tower shield: a keep on two legs."},
	"destrier": {"name": "Destrier", "atk": 45, "hp": 9, "charge": 4, "meter": 0, "family": "riders",
		"skill": "trample",
		"desc": "A barded warhorse and its rider. Nothing stands in front of it for long."},
	"ettin": {"name": "Ettin", "atk": 60, "hp": 11, "charge": 6, "meter": 0, "family": "wild",
		"skill": "two_heads",
		"desc": "A two-headed giant of the hills. Slow to agree with itself, terrible when it does."},
}

## Special abilities of troop types (first draft, 2026-12-05; hero abilities are ABILITIES). A banner
## fights with its troop's skill (militia has none); see BattleSide.hit_rate and strike for how they
## work. "short" fits the status line (at most 35 characters with the name).
## Every skill must work at every level (the user, 2026-12-05: a flat +2 doubled a level-1 wall): a
## share or multiplier, something that grows with level, or a rule (like flying over walls).
const SKILLS := {
	"pikes": {"name": "Pikes", "short": "x2 vs charging banners"},
	"volley": {"name": "Volley", "short": "flies over walls"},
	"smash": {"name": "Smash", "short": "x2 vs walls"},
	"shield_wall": {"name": "Shield wall", "short": "its walls +50%"},
	"poleaxe": {"name": "Poleaxe", "short": "x2 vs elites, champions"},
	"pursuit": {"name": "Pursuit", "short": "+50% to the hero"},
	"lore": {"name": "Lore", "short": "fills 1/8 of the hero meter"},
	"brace": {"name": "Brace", "short": "half damage while charging"},
	"lance": {"name": "Lance", "short": "x2 vs the first piece hit"},
	"regrowth": {"name": "Regrowth", "short": "heals 1/8 each turn"},
	"fortify": {"name": "Fortify", "short": "walls +50% as it charges"},
	"trample": {"name": "Trample", "short": "x2 vs walls and units"},
	"two_heads": {"name": "Two heads", "short": "1/4 power to each side"},
}
## Pursuit: share added to the damage that reaches the hero (rounded down).
const PURSUIT := 0.5
## Regrowth: each turn while charging it heals up to this share of its full power (at least 1) of the
## damage it took.
const REGROWTH := 0.125
## Fortify: when the champion starts charging, every wall of its side gains this share of its strength.
const FORTIFY := 0.5
const TWO_HEADS_SHARE := 0.25 ## Two heads: share of its power that strikes each neighbouring column

## A charging elite or champion starts at this share of its power and grows evenly each turn.
const BIG_START := 0.5

## Levels. Heroes go to MAX_LEVEL, troops to MAX_UNIT_LEVEL (as in Clash of Heroes). A troop gains
## GROWTH[tier] per level above 1 (flat steps, like Clash of Heroes: every core there gains about +5
## attack from level 1 to 5 whatever its base). Draft numbers (2026-12-04) for the sims.
const MAX_LEVEL := 10
const MAX_UNIT_LEVEL := 5
const GROWTH := {
	"unit": {"atk": 1.0, "hp": 0.25},
	"elite": {"atk": 2.0, "hp": 0.5},
	"champion": {"atk": 7.0, "hp": 2.0},
}
## Hero levels: a hero fields its elites from ELITE_LEVEL and its champion from CHAMPION_LEVEL (about when
## Clash of Heroes brings them in).
const ELITE_LEVEL := 3
const CHAMPION_LEVEL := 4
## Hero HP by level, before the hero's hp_scale (the user, 2026-12-07: the sims' curve, 12 to 48, was
## "way too low"; Clash of Heroes reaches 100 at level 10). It jumps when the elites join (the user's
## wish, 2026-12-05) and again with the champion, then grows about 12% a level.
const HERO_HP := [0, 20, 24, 40, 50, 56, 63, 70, 79, 89, 100]


# ---------------------------------------------------------------- typed definitions

static var _units := {} ## id -> UnitDef: cores, then elites, then champions
static var _heroes := {} ## id -> HeroDef, the heroes the player can lead
static var _enemies: Array = [] ## HeroDef, the enemy heroes who lead the elites
static var _armies: Array = [] ## ArmyDef, the armies with no leader in ordinary battles
static var _boss: HeroDef = null
static var _items := {} ## id -> ItemDef
static var _talents := {} ## id -> TalentDef


## Builds the definitions from the tables, once.
static func _load() -> void:
	if not _units.is_empty():
		return
	for tbl in [[UNIT_DATA, "unit"], [ELITE_DATA, "elite"], [CHAMPION_DATA, "champion"]]:
		for id in tbl[0]:
			var u := UnitDef.new().fill(id, tbl[0][id]) as UnitDef
			u.tier = tbl[1]
			_units[id] = u
	for id in HERO_DATA:
		_heroes[id] = HeroDef.new().fill(id, HERO_DATA[id])
	for id in ENEMY_DATA:
		_enemies.append(HeroDef.new().fill(id, ENEMY_DATA[id]))
	_boss = HeroDef.new().fill("emperor", BOSS_DATA) as HeroDef
	for id in ARMY_DATA:
		_armies.append(ArmyDef.new().fill(id, ARMY_DATA[id]))
	for tbl in [[RELIC_DATA, "relic"], [GEAR_DATA, "gear"], [POTION_DATA, "potion"]]:
		for id in tbl[0]:
			var it := ItemDef.new().fill(id, tbl[0][id]) as ItemDef
			it.kind = tbl[1]
			if it.kind == "gear":
				it.durability = GEAR_DURABILITY
			if it.kind == "potion":
				it.affinity = 0
			_items[id] = it
	for id in TALENT_DATA:
		_talents[id] = TalentDef.new().fill(id, TALENT_DATA[id])


## A core unit's, an elite's or a champion's definition.
static func unit(id: String) -> UnitDef:
	_load()
	return _units[id]


static func has_unit(id: String) -> bool:
	_load()
	return _units.has(id)


## Troop ids of a tier ("unit" for the core troops, "elite", "champion"), in the tables' order.
static func unit_ids(tier_: String = "unit") -> Array:
	_load()
	return _units.keys().filter(func(id: String) -> bool: return _units[id].tier == tier_)


static func is_elite(id: String) -> bool:
	return has_unit(id) and _units[id].tier == "elite"


static func is_champion(id: String) -> bool:
	return has_unit(id) and _units[id].tier == "champion"


## The skill a banner of this troop fights with ("" for militia or anything unknown).
static func skill_of(troop: String) -> String:
	return _units[troop].skill if has_unit(troop) else ""


static func tier(id: String) -> String:
	return unit(id).tier


static func hero(id: String) -> HeroDef:
	_load()
	return _heroes[id]


## The heroes the player can lead in the quick fight, in the tables' order (campaign: the campaign's too).
static func hero_ids(campaign: bool = false) -> Array:
	_load()
	return _heroes.keys().filter(func(id: String) -> bool: return campaign or not _heroes[id].campaign)


static func enemy_heroes() -> Array:
	_load()
	return _enemies


## The armies with no leader that ordinary battles are fought against.
static func armies() -> Array:
	_load()
	return _armies


static func boss() -> HeroDef:
	_load()
	return _boss


static func item(id: String) -> ItemDef:
	_load()
	return _items[id]


## Every relic, in the tables' order.
static func relic_ids() -> Array:
	return item_ids("relic")


## Every item of a kind ("relic", "gear", "potion"), in the tables' order.
static func item_ids(kind: String) -> Array:
	_load()
	return _items.keys().filter(func(id: String) -> bool: return _items[id].kind == kind)


static func has_item(id: String) -> bool:
	_load()
	return _items.has(id)


static func talent(id: String) -> TalentDef:
	_load()
	return _talents[id]


## A hero's talent pool, in the table's order.
static func talent_ids(hero_id: String) -> Array:
	_load()
	return _talents.keys().filter(func(id: String) -> bool: return _talents[id].hero == hero_id)


## A troop's atk or hp at a level (1 = the base stats above). Growth rounds down, so a +0.25 a level
## stat gains its first point at level 5.
static func stat(id: String, key: String, level: int = 1) -> float:
	var v := float(unit(id).get(key))
	if level > 1:
		v += floorf(float(GROWTH[tier(id)][key]) * (level - 1))
	return v


static func hero_hp(level: int, scale: float = 1.0) -> int:
	return roundi(HERO_HP[clampi(level, 1, MAX_LEVEL)] * scale)


## The quick fight's troops train with their hero: every 2 hero levels a troop gains one, cores from
## hero level 1, elites from ELITE_LEVEL and champions from CHAMPION_LEVEL (the sims' checkpoints: hero
## level 3 = cores 2 and elites 1; 5 = cores 3, elites 2, champions 1; 10 = cores 5, elites and
## champions 4). The campaign will train troops its own way (DESIGN.md, open questions).
static func troop_level(id: String, hero_level: int) -> int:
	var from: int = {"unit": 1, "elite": ELITE_LEVEL, "champion": CHAMPION_LEVEL}[tier(id)]
	return clampi(1 + (hero_level - from) / 2, 1, MAX_UNIT_LEVEL)


## troop_level for every troop in the list: {id: level}, for BattleSide.levels.
static func troop_levels(ids: Array, hero_level: int) -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = troop_level(id, hero_level)
	return out


## A wall's strength before unit (UnitDef.wall) and hero (wall_hp) bonuses: WALL_HP at hero level 1,
## WALL_HP_MAX at MAX_LEVEL (the user's numbers, 2026-12-04), evenly in between, rounded down.
static func wall_hp(level: int = 1) -> int:
	var l := clampi(level, 1, MAX_LEVEL)
	return WALL_HP + (WALL_HP_MAX - WALL_HP) * (l - 1) / (MAX_LEVEL - 1)

## What three different troops fight as. Never recruited, so not in UNIT_DATA.
const MILITIA := {"name": "Militia", "atk": 3, "charge": 3, "meter": 0.0,
	"desc": "Three different troops fight as a plain levy."}
## Empowered formations (3 of a type): power and meter x (1 + this).
const EMPOWERED_BONUS := 0.5
## An army has 3 core slots, each a troop type, and every slot gives the same number of units (the
## user's rule, 2026-12-05): no army has more of one core troop than another. A troop may fill 2 or 3
## slots, but then its empowered bonus shrinks (to this share of it: 1, 2 or 3 slots), since 3 alike
## come together far more often; an army of one troop has no empowered formations at all.
const SLOTS := 3
const SLOT_SIZE := 7
const EMPOWERED_BY_SLOTS := [1.0, 0.5, 0.0]


## The unit ids a hero (or any army) fields: per_slot of each slot's troop, then its elites and
## champions ("big": {id: count}).
static func army_list(slots: Array, big: Dictionary, per_slot: int = SLOT_SIZE) -> Array:
	var out: Array = []
	for uid in slots:
		for i in per_slot:
			out.append(uid)
	for uid in big:
		for i in int(big[uid]):
			out.append(uid)
	return out


## How many slots each troop fills: {id: count}, for BattleSide.slots.
static func slot_counts(slots: Array) -> Dictionary:
	var out := {}
	for uid in slots:
		out[uid] = int(out.get(uid, 0)) + 1
	return out
## Formations of the same colour that strike on the same turn are linked. A pair gains LINK_BONUS power
## each; every further banner in the link adds LINK_STEP more (3 linked: +35% each, 4: +45%).
const LINK_BONUS := 0.25
const LINK_STEP := 0.1
## A wall's HP at hero level 1 and at MAX_LEVEL, before unit (UnitDef.wall) and hero (wall_hp) bonuses.
const WALL_HP := 2
const WALL_HP_MAX := 7

## Hero abilities (the user, 2026-12-07): really powerful, but each goes off according to its power. None
## may leave you defenceless (a hero's walls charging away and spent, "Advance", is kept for a later hero)
## or be purely defensive (walls rising in every column, "Ramparts", was turned down).
## The meter fills with the damage your banners deal (plus Lore and meter_gain). An ability needs "cost"
## times the hero HP of its level (HERO_HP), times METER_SCALE, to go off, so it comes round about as often at every level
## and a stronger one waits longer. Their numbers grow with level as well (burn, the walls). "%d" in a
## desc is the ability's number at the hero's level (ability_desc).
## Every meter is this much bigger than its abilities' costs (the user, 2026-12-09: meters should charge
## slower all around). The shares that fill it (Lore, meter_gain, the talents') were halved with it.
static var METER_SCALE := 2.0

const ABILITIES := {
	"bash": {"name": "Shield Bash", "cost": 0.45,
		"desc": "Each of your walls strikes the first enemy piece in its column (or the hero) for its strength, and stands."},
	"firestorm": {"name": "Firestorm", "cost": 0.5,
		"desc": "Fire falls on 5 enemy columns that hold pieces, burning the first piece in each for %d."},
	"tide": {"name": "Turning Tide", "cost": 0.35,
		"desc": "Your charging banners advance 2 turns; those ready strike at once."},
	"rally": {"name": "Rally", "cost": 0.25, "desc": "Gain 2 extra actions this turn."},
	"bulwark": {"name": "Bulwark", "cost": 0.3, "desc": "Every wall you own grows by half."},
	"firebrand": {"name": "Firebrand", "cost": 0.35, "desc": "Burn the front piece of every enemy column for %d."},
}
## Firestorm's bolts and Firebrand's burn: shares of the hero HP of the level (at least 1).
const FIRESTORM_SHARE := 0.25
const FIRESTORM_BOLTS := 5
const FIREBRAND_SHARE := 0.1
const TIDE_TURNS := 2
## Bulwark: share of its strength every wall gains.
const BULWARK_SHARE := 0.5


## The meter an ability needs at a hero level (see ABILITIES).
## cut: a share off the cost (a talent's "ability_cost", e.g. -0.2).
static func meter_max(ability: String, level: int, cut: float = 0.0) -> int:
	if not ABILITIES.has(ability):
		return 1
	return maxi(4, roundi(float(ABILITIES[ability]["cost"]) * (1.0 + cut) * HERO_HP[clampi(level, 1, MAX_LEVEL)] * METER_SCALE))


## An ability's number at a hero level (the damage of a bolt or a burn; 0 if it has none).
static func ability_power(ability: String, level: int) -> int:
	var hp_: int = HERO_HP[clampi(level, 1, MAX_LEVEL)]
	match ability:
		"firestorm":
			return maxi(1, roundi(hp_ * FIRESTORM_SHARE))
		"firebrand":
			return maxi(1, roundi(hp_ * FIREBRAND_SHARE))
	return 0


static func ability_desc(ability: String, level: int) -> String:
	var d: String = ABILITIES[ability]["desc"]
	return d % ability_power(ability, level) if d.contains("%d") else d

## Mods are summed from hero + relics + gear + talents. Most keys are plain numbers the rules read:
## wall_hp (flat: the sims only), wall_share (fraction added to wall strength), wall_mend (share of their lost strength walls win back at the side's turn start; an Effect), wall_merge (walls merge up
## to 2 + this x a single wall), power_bonus (fraction), power_plus (flat, added to every formation; the
## sims only), empowered_bonus / link_bonus (fractions added to the constants), charge_minus, actions,
## start_meter (share of the meter at the start), meter_gain (share of the meter each strike adds),
## heal_after (share of max HP healed after a won battle, outside the rules). Talents add: ability_cost
## (share off the meter the ability needs), bash_share (Shield Bash hits this share harder),
## firestorm_bolts, tide_turns (more), tide_power (share added to the banners Turning Tide sends in at
## once), tide_ebb (turns Turning Tide holds the foe's charging banners back), tide_actions (actions it
## gives), tide_walls (share it adds to every wall), power_fast / power_heavy / power_special (share added
## to formations of troops of that role), charge_minus_fast / _heavy / _special (turns off their charge),
## rage (share added to formations made while the hero is below half HP), elite_charge_minus, wall_meter
## / reinforce_meter (share of the meter each wall raised / each reinforce that brings units fills, at
## least 1), meter_on_hurt (share of the damage the hero takes that fills the meter), big_start (share added
## to the power elites and champions start charging at, BIG_START), first_actions (actions added to the
## side's first turn), dismiss_burn (a
## dismissed unit burns the first enemy piece in its column for this share of the hero's full HP; the
## battle passes it on, BattleSide.burn_columns). Content uses shares, not flat numbers, so every power
## works at every level (the user, 2026-12-05).
## Others switch on a rule effect, the value being its parameter (Effects; see Effect for the hooks):
## wall_thorns (walls hit the striking hero for this share of the damage they take), free_reinforce
## (1: reinforcing costs no action; N: free once every N turns).
## hp_scale: the hero's HP is HERO_HP at its level times this (Ilsa had 32 and Vesk 28 against Oro's 30).
## Each hero fills its 3 core slots (SLOTS) and brings 2 of a signature elite and 1 champion ("big", from
## ELITE_LEVEL and CHAMPION_LEVEL; Leadership will set how many, see DESIGN.md).
const HERO_DATA := {
	"ilsa": {"name": "Marshal Ilsa", "title": "the Unbending", "hp_scale": 1.05,
		"slots": ["man_at_arms", "shield", "archer"], "big": {"warden": 2, "castellan": 1},
		"mods": {"wall_thorns": 0.5}, "passive_desc": "Walls hit back for half the damage they take.",
		"ability": "bash"},
	"vesk": {"name": "Vesk", "title": "the Burned", "hp_scale": 0.95,
		"slots": ["brute", "spear", "archer"], "big": {"wodewose": 2, "ettin": 1},
		"mods": {"power_bonus": 0.2}, "passive_desc": "Formations hit 20% harder.", "ability": "firestorm"},
	"oro": {"name": "Oro Stillwater", "title": "of the Tides", "hp_scale": 1.0,
		"slots": ["archer", "mystic", "rider"], "big": {"knight": 2, "destrier": 1},
		"mods": {"free_reinforce": 1, "meter_gain": 0.05},
		"passive_desc": "Reinforcing costs no action; each strike adds a twentieth of the meter.",
		"ability": "tide"},
	# Chapter 0 (2026-12-10): the campaign follows him, so he is not offered in the quick fight. His troops,
	# elite and champion are a draft (DESIGN.md, Chapter 0); his passive and ability are placeholders until
	# his kit is drafted and priced by the sims.
	"rook": {"name": "Rook", "title": "of the Grey Company", "hp_scale": 1.0, "campaign": true,
		"slots": ["spear", "archer", "man_at_arms"], "big": {"knight": 2, "destrier": 1},
		"mods": {}, "passive_desc": "None yet: his own is still to come.", "ability": "rally"},
}

## slots: their core slots, all the same size (the Grey Emperor has 4); elite, champion: the ones they
## field (see RunState.enemy_for for how many).
const ENEMY_DATA := {
	"gorran": {"name": "Gorran Mudjaw", "mods": {}, "slots": ["spear", "brute", "archer"], "elite": "wodewose",
		"champion": "ettin", "ability": "firebrand"},
	"abbess": {"name": "The Pale Abbess", "mods": {"wall_share": 0.5}, "slots": ["shield", "mystic", "spear"],
		"elite": "warden", "champion": "castellan", "ability": "bulwark"},
	"rusk": {"name": "Captain Rusk", "mods": {"charge_minus": 1}, "slots": ["rider", "archer", "spear"],
		"elite": "knight", "champion": "destrier", "ability": "rally"},
}

## Armies with no leader (the user, 2026-12-09: only elites and the keep have enemy heroes): each fights
## with the troops of one enemy hero's people, but no passive and no ability.
const ARMY_DATA := {
	"warband": {"name": "Marsh Warband", "slots": ["spear", "brute", "archer"], "elite": "wodewose"},
	"levy": {"name": "Abbey Levy", "slots": ["shield", "mystic", "spear"], "elite": "warden"},
	"company": {"name": "Free Company", "slots": ["rider", "archer", "spear"], "elite": "knight"},
}

const BOSS_DATA := {"name": "The Grey Emperor", "mods": {"power_bonus": 0.15, "wall_share": 0.5},
	"slots": ["brute", "shield", "rider", "spear"], "elite": "knight", "champion": "castellan",
	"ability": "tide"}

## Equipment (first draft, 2026-12-10; DESIGN.md, Heroes, Equipment): ItemDef. Relics last; worn relics
## and gear take "affinity" points (Equipment.points_at), so the strongest crowd out others. A relic with
## a "use" has a power, once a battle (BattleSide.use_item); "target" is what the player taps for it.
const RELIC_DATA := {
	"iron_banner": {"name": "Iron Banner", "desc": "Walls are half as strong again.", "mods": {"wall_share": 0.5},
		"affinity": 2},
	"war_drums": {"name": "War Drums", "desc": "+1 action every turn.", "mods": {"actions": 1}, "affinity": 3},
	"whetstone": {"name": "Whetstone", "desc": "Formations hit 15% harder.", "mods": {"power_bonus": 0.15},
		"affinity": 2},
	"quick_horn": {"name": "Quick Horn", "desc": "Formations charge 1 turn faster (min 1).", "mods": {"charge_minus": 1},
		"affinity": 3},
	"mana_shard": {"name": "Mana Shard", "desc": "Start each battle with half the meter.", "mods": {"start_meter": 0.5}},
	"field_medic": {"name": "Field Medic", "desc": "Heal a tenth of your HP after each victory.",
		"mods": {"heal_after": 0.1}},
	"runed_stone": {"name": "Runed Stone", "desc": "Each strike adds a twelfth of the meter.", "mods": {"meter_gain": 0.08},
		"affinity": 2},
	# relics with a power, once a battle
	"war_bell": {"name": "War Bell", "desc": "Once a battle: one of your charging banners strikes now.",
		"use": "bell", "target": "my_banner", "affinity": 2},
	"lodestone": {"name": "Lodestone",
		"desc": "Once a battle: move any unit, not just the back one, to the back of another column.",
		"use": "lodestone", "target": "my_unit"},
	"masons_hammer": {"name": "Mason's Hammer", "desc": "Once a battle: a wall rises at the front of a column you tap.",
		"use": "hammer", "target": "my_col"},
	"horn_of_recall": {"name": "Horn of Recall",
		"desc": "Once a battle: your idle units go back to the reserve and fresh ones are called in, free.",
		"use": "recall"},
	"hourglass": {"name": "Hourglass", "desc": "Once a battle: take back your last action.", "use": "undo",
		"affinity": 2},
}

## Gear wears out: it loses 1 durability for each battle fought and breaks at 0. It is stronger than a
## relic of its kind, as it doesn't last (first draft, 2026-12-10: the user will see how they feel).
const GEAR_DATA := {
	"tempered_blades": {"name": "Tempered Blades", "desc": "Formations hit 25% harder.", "mods": {"power_bonus": 0.25},
		"affinity": 2},
	"spiked_pavises": {"name": "Spiked Pavises", "desc": "Walls hit back for a quarter of what they take.",
		"mods": {"wall_thorns": 0.25}},
	"fresh_horses": {"name": "Fresh Horses", "desc": "Heavy troops charge a turn faster.",
		"mods": {"charge_minus_heavy": 1}, "affinity": 2},
	"fletchers_sheaf": {"name": "Fletcher's Sheaf", "desc": "Fast troops hit 25% harder.", "mods": {"power_fast": 0.25}},
	"barding": {"name": "Barding", "desc": "Elites and champions start charging at three quarters of their power, not half.",
		"mods": {"big_start": 0.25}, "affinity": 2},
	"signal_flags": {"name": "Signal Flags", "desc": "+1 action on your first turn of each battle.",
		"mods": {"first_actions": 1}},
}
const GEAR_DURABILITY := 3

## Potions: single use, from the satchel in battle, costing no action (first draft, 2026-12-10: all six
## to try; Firepot and Smoke Pot may prove too strong, see DESIGN.md).
const POTION_DATA := {
	"healing_draught": {"name": "Healing Draught", "desc": "Heals a quarter of your HP.", "use": "heal", "amount": 0.25},
	"firepot": {"name": "Firepot",
		"desc": "Tap an enemy column with pieces: the first burns for a quarter of your level's hero HP.",
		"use": "firepot", "amount": 0.25, "target": "foe_col"},
	"haste": {"name": "Draught of Haste", "desc": "+2 actions now.", "use": "haste", "amount": 2},
	"smoke_pot": {"name": "Smoke Pot", "desc": "Every enemy charging banner waits a turn longer.", "use": "smoke",
		"amount": 1},
	"masons_lime": {"name": "Mason's Lime",
		"desc": "Your walls grow half as strong again, up to the most two walls can merge to.", "use": "lime",
		"amount": 0.5},
	"spirit_tonic": {"name": "Spirit Tonic", "desc": "Fills a third of your meter.", "use": "tonic", "amount": 0.34},
}

## Talents (first draft, 2026-12-08): each level a hero gains offers 2 at random from its own pool (TalentDef).
## Shares or rules, so they work at every level; the "power_<role>" keys follow the troop's role, so they
## move with a retrained slot.
const TALENT_DATA := {
	# Marshal Ilsa: walls
	"masonry": {"hero": "ilsa", "name": "Masonry", "desc": "Walls are a quarter stronger.",
		"mods": {"wall_share": 0.25}},
	"mending_crews": {"hero": "ilsa", "name": "Mending Crews",
		"desc": "Your walls are mended to full strength at the start of your turn.", "mods": {"wall_mend": 1}},
	"iron_thorns": {"hero": "ilsa", "name": "Iron Thorns", "desc": "Walls hit back for 75% of what they take, not half.",
		"mods": {"wall_thorns": 0.25}},
	"drilled_shields": {"hero": "ilsa", "name": "Drilled Shields", "desc": "Shield Bash needs a third less meter.",
		"mods": {"ability_cost": -0.33}},
	"battering_line": {"hero": "ilsa", "name": "Battering Line", "desc": "Shield Bash strikes for half as much again.",
		"mods": {"bash_share": 0.5}},
	"poleaxe_drill": {"hero": "ilsa", "name": "Poleaxe Drill",
		"desc": "Heavy troops (Men-at-arms, Brutes, Outriders) hit 20% harder.", "mods": {"power_heavy": 0.2}},
	"wardens_oath": {"hero": "ilsa", "name": "Warden's Oath", "desc": "Your elites charge a turn faster.",
		"mods": {"elite_charge_minus": 1}},
	"stonemasons_pay": {"hero": "ilsa", "name": "Stonemason's Pay", "desc": "Every wall you raise fills a twentieth of the meter.",
		"mods": {"wall_meter": 0.05}},
	# Vesk the Burned: power and fire
	"bloodlust": {"hero": "vesk", "name": "Bloodlust", "desc": "Formations hit 10% harder.",
		"mods": {"power_bonus": 0.1}},
	"wildfire": {"hero": "vesk", "name": "Wildfire", "desc": "Firestorm throws 6 bolts.",
		"mods": {"firestorm_bolts": 1}},
	"kindling": {"hero": "vesk", "name": "Kindling", "desc": "Firestorm needs a third less meter.",
		"mods": {"ability_cost": -0.33}},
	"brute_strength": {"hero": "vesk", "name": "Brute Strength",
		"desc": "Heavy troops (Brutes, Men-at-arms, Outriders) hit 20% harder.", "mods": {"power_heavy": 0.2}},
	"pack_howl": {"hero": "vesk", "name": "Pack Howl", "desc": "Linked banners hit 10% harder still.",
		"mods": {"link_bonus": 0.1}},
	"burning_ranks": {"hero": "vesk", "name": "Burning Ranks",
		"desc": "A unit you dismiss explodes: the first enemy piece in its column burns for 10% of your full HP.",
		"mods": {"dismiss_burn": 0.1}},
	"berserker": {"hero": "vesk", "name": "Berserker", "desc": "Below half HP, new formations hit 25% harder.",
		"mods": {"rage": 0.25}},
	"scars": {"hero": "vesk", "name": "Scars", "desc": "Damage you take fills the meter as damage you deal does.",
		"mods": {"meter_on_hurt": 1.0}},
	# Oro Stillwater: tempo and the meter
	"undertow": {"hero": "oro", "name": "Undertow", "desc": "Turning Tide advances banners 3 turns, not 2.",
		"mods": {"tide_turns": 1}},
	"ebb_tide": {"hero": "oro", "name": "Ebb Tide", "desc": "Turning Tide also holds the enemy's charging banners back a turn.",
		"mods": {"tide_ebb": 1}},
	"slack_water": {"hero": "oro", "name": "Slack Water", "desc": "Turning Tide gives you one more action.",
		"mods": {"tide_actions": 1}},
	"breakwater": {"hero": "oro", "name": "Breakwater", "desc": "Turning Tide also makes each of your walls a quarter stronger.",
		"mods": {"tide_walls": 0.25}},
	"swift_arrows": {"hero": "oro", "name": "Swift Arrows", "desc": "Fast troops (Archers) hit 25% harder.",
		"mods": {"power_fast": 0.25}},
	"knights_vow": {"hero": "oro", "name": "Knight's Vow", "desc": "Your elites charge a turn faster.",
		"mods": {"elite_charge_minus": 1}},
	"quick_rein": {"hero": "oro", "name": "Quick Rein",
		"desc": "Heavy troops (Outriders, Men-at-arms, Brutes) charge a turn faster.", "mods": {"charge_minus_heavy": 1}},
	"riptide": {"hero": "oro", "name": "Riptide", "desc": "Banners Turning Tide sends in at once hit 20% harder.",
		"mods": {"tide_power": 0.2}},
}
