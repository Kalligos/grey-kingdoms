extends Node
## Autoload: the game in a save slot. A quick fight (one roguelite run: hero, army, equipment, talents, map
## position, HP) or the campaign (campaign holds its progress; the hero is the one its chapter follows, Rook
## in Chapter 0, kept in the same fields). The quick fight is an endgame extension; the campaign is the main
## game (the user, 2026-12-10), so what a hero carries is an Equipment that the campaign will keep per hero,
## with a shared stash for the pack.

const LAYERS := 9
const MAX_BATTLES := 2 ## battles in a row on any path, at most
const ARMY_CAP := 36
## Levels a won battle gives (the user agreed, 2026-12-07: the hero levels up during the run, from 1).
const LEVELS_FOR := {"battle": 1, "elite": 2}
## Enemies: their level grows with the layer they stand on (about as fast as a hero who fights on every
## other layer), elites one more, the Grey Emperor BOSS_LEVEL; their HP is HP_SHARE of a hero's at that
## level (they don't carry their wounds from battle to battle).
const ENEMY_LEVEL_PER_LAYER := 0.6
const BOSS_LEVEL := 6
const HP_SHARE := {"battle": 0.5, "elite": 0.7, "boss": 1.0}
## Their core troops at the first layer; battles and elites bring one more each layer. Never fewer than the
## player's starting army (the user, 2026-12-09: 12 were too few, they made some walls and had nothing left).
const ENEMY_SIZE := {"battle": 21, "elite": 24, "boss": 32}
## Every run starts with one, so the satchel is there from the first battle.
const START_POTION := "healing_draught"

var hero_id := ""
var hero: HeroDef = null
var level := 1 ## the hero's: HP, walls, the meter, when elites and the champion join, troop levels
var hp := 0
var max_hp := 0
var slots: Array = [] ## the army's core slots: a troop id each (GameData.SLOTS)
var per_slot := GameData.SLOT_SIZE ## units each slot gives (Muster raises it)
var big: Dictionary = {} ## elites and champions in the army: id -> count (the hero's, as its level allows)
var army: Dictionary = {} ## unit_id -> count, rebuilt from the above
var equip := Equipment.new() ## what the hero wears and carries
var pack: Array = [] ## items held but not worn (Equipment entries); the campaign's stash, later
var talents: Array = [] ## the hero's talents, in the order taken (GameData.talent)
var map: Array = [] ## Array of layers; each layer is an Array of node Dictionaries
var pos := Vector2i(-1, -1)
var rng := RandomNumberGenerator.new()
var slot := -1 ## the save slot this run lives in (SaveGame), -1 for none
var campaign: Campaign = null ## the campaign's progress, or null in a quick fight
## The screen the run is on, as plain data with every random pick made (see main.gd), so a saved run
## resumes on the same screen with the same choices. A battle adds its last checkpoint ("snapshot").
var stage: Dictionary = {}


func new_run(id: String, seed_value: int = 0) -> void:
	_fresh(id, seed_value)
	big = _big_for(level)
	_rebuild_army()
	take(START_POTION)
	generate_map()


## The campaign from the start of a chapter, with the hero it follows at level 1 and no elites or
## champions (its steps bring them, Chapters).
func new_campaign(chapter: int, seed_value: int = 0) -> void:
	_fresh(Chapters.hero_of(chapter), seed_value)
	campaign = Campaign.new()
	campaign.chapter = chapter


func _fresh(id: String, seed_value: int) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
		seed(seed_value) # the AI's tie-breaking uses the global RNG
	hero_id = id
	hero = GameData.hero(id)
	level = 1
	max_hp = GameData.hero_hp(level, hero.hp_scale)
	hp = max_hp
	slots = hero.slots.duplicate()
	per_slot = GameData.SLOT_SIZE
	big = {}
	_rebuild_army()
	equip = Equipment.new()
	pack = []
	talents = []
	map = []
	pos = Vector2i(-1, -1)
	stage = {}
	campaign = null


# ---------------------------------------------------------------- saving

## Everything a save needs (plain values; the hero and the army are rebuilt from hero_id and the slots).
func to_dict() -> Dictionary:
	return {"hero_id": hero_id, "level": level, "hp": hp, "max_hp": max_hp, "slots": slots.duplicate(), "per_slot": per_slot,
		"big": big.duplicate(), "equip": equip.to_dict(), "pack": pack.duplicate(true), "talents": talents.duplicate(), "map": map.duplicate(true), "pos": pos,
		"rng_seed": rng.seed, "rng_state": rng.state, "stage": stage.duplicate(true),
		"campaign": campaign.to_dict() if campaign != null else {}}


func load_dict(d: Dictionary) -> void:
	hero_id = d["hero_id"]
	hero = GameData.hero(hero_id)
	level = int(d.get("level", 4)) # saved before levels (2026-12-07): the elites and champion were in
	hp = d["hp"]
	max_hp = d["max_hp"]
	slots = d["slots"].duplicate()
	per_slot = d["per_slot"]
	big = d["big"].duplicate()
	equip = Equipment.from_dict(d.get("equip", {}))
	pack = d.get("pack", []).duplicate(true)
	for r in d.get("relics", []): # saved before equipment (2026-12-10): every relic was worn
		take(r)
	talents = d.get("talents", []).duplicate() # saved before talents (2026-12-08): none
	map = d["map"].duplicate(true)
	pos = d["pos"]
	rng.seed = d["rng_seed"]
	rng.state = d["rng_state"] # after the seed, which resets the state
	stage = d["stage"].duplicate(true)
	var c: Dictionary = d.get("campaign", {}) # none in saves before the campaign (2026-12-10)
	campaign = Campaign.from_dict(c) if not c.is_empty() else null
	_rebuild_army()


## What the slot list shows: the hero, where the run stands and its army.
func save_meta() -> Dictionary:
	var ports: Array = []
	for uid in army:
		ports.append([uid, army[uid]])
	if campaign != null:
		var at := campaign.part if campaign.part != "" else Chapters.title(campaign.chapter)
		match str(stage.get("screen", "")):
			"battle", "retreat":
				at += ", in battle"
			"chapter_end":
				at = Chapters.title(campaign.chapter) + ", complete"
		return {"hero": hero.name, "campaign": true, "level": level, "where": at, "hp": hp, "max_hp": max_hp,
			"army": ports, "player": Profile.player_name(), "player_id": Profile.player_id()}
	var where := "On the march"
	match str(stage.get("screen", "map")):
		"battle":
			where = {"elite": "Fighting an elite", "boss": "Storming the keep"}.get(stage.get("type"), "In battle")
		"units", "pick_slot", "relics", "armourer":
			where = "Taking the spoils"
		"camp":
			where = "At camp"
		"shrine":
			where = "At a shrine"
	return {"hero": hero.full_name(), "level": level, "where": where, "hp": hp,
		"max_hp": max_hp, "place": pos.x + 1, "places": LAYERS, "army": ports,
		"player": Profile.player_name(), "player_id": Profile.player_id()} # who played, for playtests


## Autosave into this run's slot (main.gd calls it whenever the run moves on, and at battle checkpoints).
func save() -> void:
	if slot >= 0 and not hero_id.is_empty():
		SaveGame.write(slot, save_meta(), to_dict())


# ---------------------------------------------------------------- run

func mods() -> Dictionary:
	var m := {}
	if hero != null:
		_add_mods(m, hero.mods)
	_add_mods(m, equip.mods())
	for t in talents:
		_add_mods(m, GameData.talent(t).mods)
	return m


static func _add_mods(into: Dictionary, src: Dictionary) -> void:
	for k in src:
		into[k] = into.get(k, 0) + src[k]


func army_list() -> Array:
	return GameData.army_list(slots, big, per_slot)


## The hero's elites and champions that a hero of this level fields.
func _big_for(lv: int) -> Dictionary:
	var out := {}
	for id in hero.big:
		var from := GameData.ELITE_LEVEL if GameData.is_elite(id) else GameData.CHAMPION_LEVEL
		if lv >= from:
			out[id] = hero.big[id]
	return out


## Troop levels for the battle: in the quick fight they train with the hero (GameData.troop_levels); the
## campaign keeps its own (Campaign.troops).
func troop_levels() -> Dictionary:
	if campaign != null:
		return campaign.troop_levels(army.keys())
	return GameData.troop_levels(army.keys(), level)


## The army as a campaign step finds it (Chapters, "hero" steps): its core slots, units a slot, elites and
## champions, troop levels. Returns the elites and champions that joined: [[id, count]].
func set_army(s: Dictionary) -> Array:
	if s.has("slots"):
		slots = s["slots"].duplicate()
	if s.has("per_slot"):
		per_slot = int(s["per_slot"])
	var joined: Array = []
	if s.has("big"):
		for id in s["big"]:
			var more := int(s["big"][id]) - int(big.get(id, 0))
			if more > 0:
				joined.append([id, more])
		big = s["big"].duplicate()
	if s.has("troops") and campaign != null:
		campaign.raise_troops(s["troops"])
	_rebuild_army()
	return joined


## The hero gains n levels (up to GameData.MAX_LEVEL): HP grows (and heals by as much), and in the quick
## fight elites and the champion join when their level comes and troops train (the campaign's story brings
## them, set_army). Returns what changed, for the screen after the battle:
## {from, to, hp (gained), joined: [[id, count]], troops (core level now, 0 if unchanged)}.
func gain_levels(n: int) -> Dictionary:
	var from := level
	level = mini(GameData.MAX_LEVEL, level + n)
	var up := {"from": from, "to": level, "hp": 0, "joined": [], "troops": 0}
	if level == from:
		return up
	var new_max := GameData.hero_hp(level, hero.hp_scale)
	up["hp"] = maxi(0, new_max - max_hp)
	max_hp = maxi(max_hp, new_max)
	hp = mini(max_hp, hp + up["hp"])
	if campaign != null:
		return up
	var was := big
	big = _big_for(level)
	for id in big:
		if not was.has(id):
			up["joined"].append([id, big[id]])
	if GameData.troop_level(slots[0], level) != GameData.troop_level(slots[0], from):
		up["troops"] = GameData.troop_level(slots[0], level)
	_rebuild_army()
	return up


func army_size() -> int:
	return army_list().size()


func _rebuild_army() -> void:
	army = {}
	for uid in army_list():
		army[uid] = int(army.get(uid, 0)) + 1


## Muster: n more units in every core slot (slots stay the same size), within ARMY_CAP.
func can_muster(n: int = 1) -> bool:
	return army_size() + n * slots.size() <= ARMY_CAP


func muster(n: int = 1) -> void:
	if can_muster(n):
		per_slot += n
		_rebuild_army()


## Retrain: core slot i becomes troop uid (the same number of units).
func retrain(i: int, uid: String) -> void:
	slots[i] = uid
	_rebuild_army()


func heal(n: int) -> void:
	hp = mini(max_hp, hp + n)


func unit_offers(n: int) -> Array:
	var keys: Array = GameData.unit_ids()
	_shuffle(keys)
	return keys.slice(0, n)


## Talents to choose from when the hero gains a level: n at random from its pool, none it has.
func talent_offers(n: int = 2) -> Array:
	var keys: Array = GameData.talent_ids(hero_id).filter(func(k): return not talents.has(k))
	_shuffle(keys)
	return keys.slice(0, n)


func relic_offers(n: int) -> Array:
	return _item_offers("relic", n)


## Gear at an armourer: none the hero holds.
func gear_offers(n: int) -> Array:
	return _item_offers("gear", n)


func potion_offer() -> String:
	var keys: Array = GameData.item_ids("potion")
	return keys[rng.randi() % keys.size()]


func _item_offers(kind: String, n: int) -> Array:
	var keys: Array = GameData.item_ids(kind).filter(func(k): return not holds(k))
	_shuffle(keys)
	return keys.slice(0, n)


## Whether the hero wears it, has it on the belt or carries it in the pack.
func holds(id: String) -> bool:
	if equip.has(id):
		return true
	for e in pack:
		if e["id"] == id:
			return true
	return false


## The hero gets an item: worn (or belted) if it fits, else into the pack. Returns where it went: "worn",
## "belt" or "pack".
func take(id: String) -> String:
	var e := Equipment.entry(id)
	if equip.wear(e, level):
		return "belt" if GameData.item(id).kind == "potion" else "worn"
	pack.append(e)
	return "pack"


## Wear (or belt) the pack's item at i, if it fits. Returns why not, or "".
func wear_from_pack(i: int) -> String:
	var why := equip.why_not(pack[i]["id"], level)
	if why == "":
		equip.wear(pack.pop_at(i), level)
	return why


## Take off a worn item (relic or gear) into the pack.
func take_off(i: int) -> void:
	pack.append(equip.take_off(i))


## Take a potion off the belt into the pack.
func unbelt(i: int) -> void:
	pack.append(Equipment.entry(equip.belt.pop_at(i)))


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# ---------------------------------------------------------------- map

func generate_map() -> void:
	map = []
	for l in LAYERS:
		var n := 1 if l == LAYERS - 1 else rng.randi_range(2, 4)
		var layer: Array = []
		for i in n:
			layer.append({"type": "", "links": [],
				"pos": Vector2(360 + (i - (n - 1) / 2.0) * 160 + rng.randf_range(-20, 20), 1190 - l * 122)})
		map.append(layer)
	for l in LAYERS - 1:
		var cur: Array = map[l]
		var nxt: Array = map[l + 1]
		for i in cur.size():
			var j := int(round(float(i) / maxf(1, cur.size() - 1) * (nxt.size() - 1)))
			cur[i]["links"].append(j)
			if rng.randf() < 0.5:
				var j2 := clampi(j + (1 if rng.randf() < 0.5 else -1), 0, nxt.size() - 1)
				if not cur[i]["links"].has(j2):
					cur[i]["links"].append(j2)
		for j in nxt.size():
			var linked := false
			for node in cur:
				if node["links"].has(j):
					linked = true
			if not linked:
				var i := int(round(float(j) / maxf(1, nxt.size() - 1) * (cur.size() - 1)))
				cur[i]["links"].append(j)
	_assign_types()


## Places are rolled once the roads are in, so that no road leads from a place to another of the same
## kind (the user, 2026-12-05) and no path has more than MAX_BATTLES battles in a row.
func _assign_types() -> void:
	var streak := {} ## place -> battles in a row ending there, the most over every road in
	for l in map.size():
		for i in map[l].size():
			var banned: Array = []
			var run := 0
			for p in parents(l, i):
				var pt: String = map[p.x][p.y]["type"]
				if pt == "battle":
					run = maxi(run, streak[p])
				elif not banned.has(pt):
					banned.append(pt)
			if run >= MAX_BATTLES:
				banned.append("battle")
			var type := _roll_type(l, banned)
			map[l][i]["type"] = type
			streak[Vector2i(l, i)] = run + 1 if type == "battle" else 0


## The places in the layer before with a road to place i of layer l.
func parents(l: int, i: int) -> Array:
	var out: Array = []
	if l > 0:
		for k in map[l - 1].size():
			if map[l - 1][k]["links"].has(i):
				out.append(Vector2i(l - 1, k))
	return out


## A kind of place for layer l, never one of banned. The layer before the camp never rolls a camp. If
## every kind is banned, a battle.
func _roll_type(l: int, banned: Array = []) -> String:
	if l == 0:
		return "battle"
	if l == LAYERS - 1:
		return "boss"
	if l == LAYERS - 2:
		return "rest"
	var table := [["battle", 40], ["elite", 15 if l >= 2 else 0], ["recruit", 12], ["armourer", 8], ["rest", 10],
		["shrine", 15]]
	if l == LAYERS - 3:
		banned = banned + ["rest"]
	table = table.filter(func(e): return e[1] > 0 and not banned.has(e[0]))
	var total := 0
	for e in table:
		total += e[1]
	if total == 0:
		return "battle"
	var roll := rng.randi_range(1, total)
	for e in table:
		roll -= e[1]
		if roll <= 0:
			return e[0]
	return "battle"


func reachable() -> Array:
	var out: Array = []
	if pos.x < 0:
		for i in map[0].size():
			out.append(Vector2i(0, i))
	elif pos.x < map.size() - 1:
		for j in map[pos.x][pos.y]["links"]:
			out.append(Vector2i(pos.x + 1, j))
	return out


## The enemy at a place: an army with no leader in an ordinary battle (no passive, no ability; the user,
## 2026-12-09), an enemy hero at an elite place, the Grey Emperor at the keep.
func enemy_for(type: String, layer: int) -> Dictionary:
	var e := {"mods": {}, "ability": ""}
	var slots_: Array = []
	var elite := ""
	var champion := ""
	if type == "battle":
		var a: ArmyDef = GameData.armies()[rng.randi() % GameData.armies().size()]
		e["name"] = a.name
		slots_ = a.slots
		elite = a.elite
	else:
		var h: HeroDef = GameData.boss() if type == "boss" else GameData.enemy_heroes()[rng.randi() % GameData.enemy_heroes().size()]
		e = {"name": h.name, "mods": h.mods.duplicate(true), "ability": h.ability}
		slots_ = h.slots
		elite = h.elite
		champion = h.champion
	var lv := 1 + roundi(layer * ENEMY_LEVEL_PER_LAYER)
	var size: int = ENEMY_SIZE[type] + (0 if type == "boss" else layer)
	match type:
		"elite":
			lv += 1
		"boss":
			lv = BOSS_LEVEL
	lv = mini(lv, GameData.MAX_LEVEL)
	# core slots of the same size, like the player's (GameData.SLOTS)
	var army_: Array = GameData.army_list(slots_, {}, maxi(1, roundi(float(size) / slots_.size())))
	if lv >= GameData.ELITE_LEVEL: # Leadership, later
		for i in int({"elite": 2, "boss": 3}.get(type, 1)):
			army_.append(elite)
	if type != "battle" and lv >= GameData.CHAMPION_LEVEL:
		army_.append(champion)
	e["army"] = army_
	e["level"] = lv
	e["hp"] = GameData.hero_hp(lv, HP_SHARE[type])
	return e
