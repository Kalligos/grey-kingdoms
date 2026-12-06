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
## meter: hero meter its formation gives when it strikes. hp: toughness while idle.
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
	"mystic": {"name": "Mystic", "glyph": "M", "atk": 3, "hp": 1, "charge": 2, "wall": 0, "meter": 6, # half the meter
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
	"lore": {"name": "Lore", "short": "fills half the hero meter"},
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


# ---------------------------------------------------------------- typed definitions

static var _units := {} ## id -> UnitDef: cores, then elites, then champions
static var _heroes := {} ## id -> HeroDef, the heroes the player can lead
static var _enemies: Array = [] ## HeroDef, the enemy heroes met on the road
static var _boss: HeroDef = null
static var _items := {} ## id -> ItemDef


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
	for id in RELIC_DATA:
		_items[id] = ItemDef.new().fill(id, RELIC_DATA[id])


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


## The heroes the player can lead, in the tables' order.
static func hero_ids() -> Array:
	_load()
	return _heroes.keys()


static func enemy_heroes() -> Array:
	_load()
	return _enemies


static func boss() -> HeroDef:
	_load()
	return _boss


static func item(id: String) -> ItemDef:
	_load()
	return _items[id]


## Every relic, in the tables' order.
static func relic_ids() -> Array:
	_load()
	return _items.keys().filter(func(id: String) -> bool: return _items[id].kind == "relic")


## A troop's atk or hp at a level (1 = the base stats above). Growth rounds down, so a +0.25 a level
## stat gains its first point at level 5.
static func stat(id: String, key: String, level: int = 1) -> float:
	var v := float(unit(id).get(key))
	if level > 1:
		v += floorf(float(GROWTH[tier(id)][key]) * (level - 1))
	return v


## A wall's strength before unit (UnitDef.wall) and hero (wall_hp) bonuses: WALL_HP at hero level 1,
## WALL_HP_MAX at MAX_LEVEL (the user's numbers, 2026-12-04), evenly in between, rounded down.
static func wall_hp(level: int = 1) -> int:
	var l := clampi(level, 1, MAX_LEVEL)
	return WALL_HP + (WALL_HP_MAX - WALL_HP) * (l - 1) / (MAX_LEVEL - 1)

## What three different troops fight as. Never recruited, so not in UNIT_DATA.
const MILITIA := {"name": "Militia", "atk": 3, "charge": 3, "meter": 0,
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
## Firebrand's damage to each enemy front piece, and Bulwark's HP for each wall.
const FIREBRAND_DMG := 2
const BULWARK_HP := 2

const ABILITIES := {
	"rally": {"name": "Rally", "desc": "Gain 2 extra actions this turn."},
	"firebrand": {"name": "Firebrand", "desc": "Deal 2 damage to the front piece of every enemy column."},
	"tide": {"name": "Turning Tide", "desc": "Your charging formations advance 1 turn; ready ones strike at once."},
	"bulwark": {"name": "Bulwark", "desc": "Every wall you own gains +2 HP."},
}

## Mods are summed from hero + relics. Most keys are plain numbers the rules read:
## wall_hp, wall_share (fraction added to wall strength), wall_merge (walls merge up to 2 + this x a
## single wall), power_bonus (fraction), power_plus (flat, added to every formation),
## empowered_bonus / link_bonus (fractions added to the constants), charge_minus, actions, start_meter,
## meter_gain, heal_after (after a won battle, outside the rules).
## Others switch on a rule effect, the value being its parameter (Effects; see Effect for the hooks):
## wall_thorns (walls hit the striking hero for this share of the damage they take), free_reinforce
## (1: reinforcing costs no action; N: free once every N turns).
## Hero HP is tuned with the sims: the quick fight (everything level 1, with elites and a champion)
## needs about 30 per side for battles of about 10.5 rounds (2026-12-04, after elites and champions
## got their Clash of Heroes numbers; it was 14-16 before). See DESIGN.md, Levels, for the curve.
## Each hero fills its 3 core slots (SLOTS) and brings 2 of a signature elite and 1 champion ("big";
## Leadership will set how many, see DESIGN.md).
const HERO_DATA := {
	"ilsa": {"name": "Marshal Ilsa", "title": "the Unbending", "max_hp": 32,
		"slots": ["man_at_arms", "shield", "archer"], "big": {"warden": 2, "castellan": 1},
		"mods": {"wall_thorns": 0.5}, "passive_desc": "Walls hit back for half the damage they take.",
		"ability": "rally"},
	"vesk": {"name": "Vesk", "title": "the Burned", "max_hp": 28,
		"slots": ["brute", "spear", "archer"], "big": {"wodewose": 2, "ettin": 1},
		"mods": {"power_bonus": 0.2}, "passive_desc": "Formations hit 20% harder.", "ability": "firebrand"},
	"oro": {"name": "Oro Stillwater", "title": "of the Tides", "max_hp": 30,
		"slots": ["archer", "mystic", "rider"], "big": {"knight": 2, "destrier": 1},
		"mods": {"free_reinforce": 2, "meter_gain": 1},
		"passive_desc": "Every other turn one reinforce costs no action; +1 meter per strike.",
		"ability": "tide"},
}

## slots: their core slots, all the same size (the Grey Emperor has 4); elite, champion: the ones they
## field (see RunState.enemy_for for how many).
const ENEMY_DATA := {
	"gorran": {"name": "Gorran Mudjaw", "mods": {}, "slots": ["spear", "brute", "archer"], "elite": "wodewose",
		"champion": "ettin", "ability": "firebrand"},
	"abbess": {"name": "The Pale Abbess", "mods": {"wall_hp": 1}, "slots": ["shield", "mystic", "spear"],
		"elite": "warden", "champion": "castellan", "ability": "bulwark"},
	"rusk": {"name": "Captain Rusk", "mods": {"charge_minus": 1}, "slots": ["rider", "archer", "spear"],
		"elite": "knight", "champion": "destrier", "ability": "rally"},
}

const BOSS_DATA := {"name": "The Grey Emperor", "mods": {"power_plus": 1, "wall_hp": 1},
	"slots": ["brute", "shield", "rider", "spear"], "elite": "knight", "champion": "castellan",
	"ability": "tide"}

const RELIC_DATA := {
	"iron_banner": {"name": "Iron Banner", "desc": "Walls gain +1 HP.", "mods": {"wall_hp": 1}},
	"war_drums": {"name": "War Drums", "desc": "+1 action every turn.", "mods": {"actions": 1}},
	"whetstone": {"name": "Whetstone", "desc": "Formations hit +1 harder.", "mods": {"power_plus": 1}},
	"quick_horn": {"name": "Quick Horn", "desc": "Formations charge 1 turn faster (min 1).", "mods": {"charge_minus": 1}},
	"mana_shard": {"name": "Mana Shard", "desc": "Start each battle with 6 meter.", "mods": {"start_meter": 6}},
	"field_medic": {"name": "Field Medic", "desc": "Heal 2 HP after each victory.", "mods": {"heal_after": 2}},
	"runed_stone": {"name": "Runed Stone", "desc": "+2 meter every time a formation strikes.", "mods": {"meter_gain": 2}},
}
