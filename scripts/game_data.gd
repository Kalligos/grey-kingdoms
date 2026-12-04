class_name GameData
extends RefCounted
## All static content lives here for now: units, heroes, abilities, relics, enemies.
## Later this is a good candidate to move into .tres Resources so you can edit it in the inspector.

const COLORS := [Color(0.85, 0.33, 0.31), Color(0.29, 0.56, 0.85), Color(0.36, 0.72, 0.36)]
const COLOR_NAMES := ["Crimson", "Azure", "Verdant"]

## A formation fights as one troop type, picked from its three members:
##   3 of a type   -> empowered: that type, + EMPOWERED_BONUS
##   2 of a type   -> standard: that type (the odd member only fills the rank)
##   all different -> neutral: MILITIA
## atk IS the formation's power and charge its timer: what the stats say is what the banner shows.
## meter: hero meter its formation gives when it strikes. hp: toughness while idle.
## wall: extra HP when this unit becomes a wall. family: see FAMILIES.
## Charge times: mostly 2 or 3 turns, a few 4; Archers strike after 1.
## Numbers start small (2026-12-04, the user's call) so that upgrades can grow them later.
const UNITS := {
	"spear": {"name": "Spearman", "glyph": "S", "atk": 3, "hp": 1, "charge": 3, "wall": 0, "meter": 0,
		"family": "foot", "desc": "Reliable line infantry."},
	"archer": {"name": "Archer", "glyph": "A", "atk": 2, "hp": 1, "charge": 1, "wall": 0, "meter": 0,
		"family": "riders", "desc": "Fragile, but strikes after a single turn."},
	"brute": {"name": "Brute", "glyph": "B", "atk": 5, "hp": 2, "charge": 4, "wall": 0, "meter": 0,
		"family": "wild", "desc": "Slow to rouse, devastating when it lands."},
	"shield": {"name": "Shieldbearer", "glyph": "H", "atk": 2, "hp": 2, "charge": 3, "wall": 2, "meter": 0,
		"family": "foot", "desc": "Builds much sturdier walls."},
	"rider": {"name": "Outrider", "glyph": "R", "atk": 4, "hp": 1, "charge": 3, "wall": 0, "meter": 0,
		"family": "riders", "desc": "Strong all-rounder."},
	"mystic": {"name": "Mystic", "glyph": "M", "atk": 3, "hp": 1, "charge": 2, "wall": 0, "meter": 6,
		"family": "wild", "desc": "Its formations feed your hero's ability meter."},
}

## Families group troop types that fight well together (first draft, 2026-12-04). Every family has
## an elite; champions will use families too.
const FAMILIES := {
	"foot": {"name": "Footmen", "desc": "Line infantry: Spearmen and Shieldbearers."},
	"riders": {"name": "Riders", "desc": "Light, quick troops: Outriders and Archers."},
	"wild": {"name": "Old Ways", "desc": "Wild folk of the hills: Brutes and Mystics."},
}

## Elites are 1 column wide and 2 rows tall. An idle elite charges when two units of its colour stand
## right behind it: they join it, and the charging elite stays 2 rows tall. Any two units work; two of
## its own family make it empowered (+EMPOWERED_BONUS), like 3 of a type in a formation.
## atk, charge, meter and hp mean the same as in UNITS. Never become walls.
const ELITES := {
	"warden": {"name": "Warden", "atk": 5, "hp": 3, "charge": 3, "meter": 0, "family": "foot",
		"desc": "Armoured halberdier. Hard to break while it waits."},
	"knight": {"name": "Knight", "atk": 6, "hp": 2, "charge": 3, "meter": 0, "family": "riders",
		"desc": "A lance at full tilt."},
	"wodewose": {"name": "Wodewose", "atk": 7, "hp": 3, "charge": 4, "meter": 0, "family": "wild",
		"desc": "The wild man of the woods. Slow, and crushing."},
}


## Champions are 2 columns wide and 2 rows tall. An idle champion charges when two units of its colour
## stand right behind each of its halves (4 in all): they join it, and it charges as one 2x2 banner down
## both its columns with one pool of power, meeting the nearest enemy piece in either column first.
## Any four units work; four of its own family make it empowered. Never become walls.
## The rule sims also try "only 4 of its family" (CHFAM in run_sims.gd).
const CHAMPIONS := {
	"castellan": {"name": "Castellan", "atk": 10, "hp": 5, "charge": 3, "meter": 0, "family": "foot",
		"desc": "A commander in full plate behind a tower shield: a keep on two legs."},
	"destrier": {"name": "Destrier", "atk": 11, "hp": 4, "charge": 3, "meter": 0, "family": "riders",
		"desc": "A barded warhorse and its rider. Nothing stands in front of it for long."},
	"ettin": {"name": "Ettin", "atk": 13, "hp": 5, "charge": 4, "meter": 0, "family": "wild",
		"desc": "A two-headed giant of the hills. Slow to agree with itself, terrible when it does."},
}


## A unit's, an elite's or a champion's stats.
static func unit(id: String) -> Dictionary:
	if UNITS.has(id):
		return UNITS[id]
	return ELITES[id] if ELITES.has(id) else CHAMPIONS[id]


static func is_elite(id: String) -> bool:
	return ELITES.has(id)


static func is_champion(id: String) -> bool:
	return CHAMPIONS.has(id)

## What three different troops fight as. Never recruited, so not in UNITS.
const MILITIA := {"name": "Militia", "atk": 3, "charge": 3, "meter": 0,
	"desc": "Three different troops fight as a plain levy."}
## Empowered formations (3 of a type): power and meter x (1 + this).
const EMPOWERED_BONUS := 0.5
## Formations of the same colour that strike on the same turn are linked. A pair gains LINK_BONUS power
## each; every further banner in the link adds LINK_STEP more (3 linked: +35% each, 4: +45%).
const LINK_BONUS := 0.25
const LINK_STEP := 0.1
## A wall's HP before unit (UNITS.wall) and hero (wall_hp) bonuses.
const WALL_HP := 2
## Firebrand's damage to each enemy front piece, and Bulwark's HP for each wall.
const FIREBRAND_DMG := 2
const BULWARK_HP := 2

const ABILITIES := {
	"rally": {"name": "Rally", "desc": "Gain 2 extra actions this turn."},
	"firebrand": {"name": "Firebrand", "desc": "Deal 2 damage to the front piece of every enemy column."},
	"tide": {"name": "Turning Tide", "desc": "Your charging formations advance 1 turn; ready ones strike at once."},
	"bulwark": {"name": "Bulwark", "desc": "Every wall you own gains +2 HP."},
}

## Mods are summed from hero + relics. Known keys:
## wall_hp, power_bonus (fraction), power_plus (flat, added to every formation),
## empowered_bonus / link_bonus (fractions added to the constants), charge_minus, actions, start_meter,
## free_reinforce, meter_gain, heal_after
## Hero HP is tuned with the sims (16 per side in run_sims): battles last about 10 rounds without
## champions, 13.8 with them (DESIGN.md, open questions: lower HP to 13?).
## Each hero brings 2 of a signature elite and 1 champion (Leadership will set how many, see DESIGN.md).
const HEROES := {
	"ilsa": {"name": "Marshal Ilsa", "title": "the Unbending", "max_hp": 16,
		"army": {"spear": 9, "shield": 6, "archer": 6, "warden": 2, "castellan": 1},
		"mods": {"wall_hp": 1}, "passive_desc": "Walls gain +1 HP.", "ability": "rally"},
	"vesk": {"name": "Vesk", "title": "the Burned", "max_hp": 14,
		"army": {"brute": 6, "spear": 9, "archer": 6, "wodewose": 2, "ettin": 1},
		"mods": {"power_bonus": 0.25}, "passive_desc": "Formations hit 25% harder.", "ability": "firebrand"},
	"oro": {"name": "Oro Stillwater", "title": "of the Tides", "max_hp": 15,
		"army": {"archer": 9, "mystic": 6, "rider": 6, "knight": 2, "destrier": 1},
		"mods": {"free_reinforce": 1, "meter_gain": 1}, "passive_desc": "Reinforcing costs no action; +1 meter per strike.",
		"ability": "tide"},
}

## elite, champion: the ones they field (see RunState.enemy_for for how many).
const ENEMY_HEROES := [
	{"name": "Gorran Mudjaw", "mods": {}, "pool": ["spear", "brute", "archer"], "elite": "wodewose",
		"champion": "ettin", "ability": "firebrand"},
	{"name": "The Pale Abbess", "mods": {"wall_hp": 1}, "pool": ["shield", "mystic", "spear"], "elite": "warden",
		"champion": "castellan", "ability": "bulwark"},
	{"name": "Captain Rusk", "mods": {"charge_minus": 1}, "pool": ["rider", "archer", "spear"], "elite": "knight",
		"champion": "destrier", "ability": "rally"},
]

const BOSS := {"name": "The Grey Emperor", "mods": {"power_plus": 1, "wall_hp": 1},
	"pool": ["brute", "shield", "rider", "spear"], "elite": "knight", "champion": "castellan",
	"ability": "tide"}

const RELICS := {
	"iron_banner": {"name": "Iron Banner", "desc": "Walls gain +1 HP.", "mods": {"wall_hp": 1}},
	"war_drums": {"name": "War Drums", "desc": "+1 action every turn.", "mods": {"actions": 1}},
	"whetstone": {"name": "Whetstone", "desc": "Formations hit +1 harder.", "mods": {"power_plus": 1}},
	"quick_horn": {"name": "Quick Horn", "desc": "Formations charge 1 turn faster (min 1).", "mods": {"charge_minus": 1}},
	"mana_shard": {"name": "Mana Shard", "desc": "Start each battle with 6 meter.", "mods": {"start_meter": 6}},
	"field_medic": {"name": "Field Medic", "desc": "Heal 2 HP after each victory.", "mods": {"heal_after": 2}},
	"runed_stone": {"name": "Runed Stone", "desc": "+2 meter every time a formation strikes.", "mods": {"meter_gain": 2}},
}
