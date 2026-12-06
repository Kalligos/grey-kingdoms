extends Node
## Autoload: everything that persists across one roguelite run (hero, army, relics, map position, HP).

const LAYERS := 9
const MAX_BATTLES := 2 ## battles in a row on any path, at most
const ARMY_CAP := 36

var hero_id := ""
var hero: Dictionary = {}
var hp := 0
var max_hp := 0
var slots: Array = [] ## the army's core slots: a troop id each (GameData.SLOTS)
var per_slot := GameData.SLOT_SIZE ## units each slot gives (Muster raises it)
var big: Dictionary = {} ## elites and champions: id -> count
var army: Dictionary = {} ## unit_id -> count, rebuilt from the above
var relics: Array = []
var map: Array = [] ## Array of layers; each layer is an Array of node Dictionaries
var pos := Vector2i(-1, -1)
var rng := RandomNumberGenerator.new()
var slot := -1 ## the save slot this run lives in (SaveGame), -1 for none
## The screen the run is on, as plain data with every random pick made (see main.gd), so a saved run
## resumes on the same screen with the same choices. A battle adds its last checkpoint ("snapshot").
var stage: Dictionary = {}


func new_run(id: String, seed_value: int = 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
		seed(seed_value) # the AI's tie-breaking uses the global RNG
	hero_id = id
	hero = GameData.HEROES[id]
	max_hp = hero["max_hp"]
	hp = max_hp
	slots = hero["slots"].duplicate()
	per_slot = GameData.SLOT_SIZE
	big = hero["big"].duplicate()
	_rebuild_army()
	relics = []
	pos = Vector2i(-1, -1)
	stage = {}
	generate_map()


# ---------------------------------------------------------------- saving

## Everything a save needs (plain values; the hero and the army are rebuilt from hero_id and the slots).
func to_dict() -> Dictionary:
	return {"hero_id": hero_id, "hp": hp, "max_hp": max_hp, "slots": slots.duplicate(), "per_slot": per_slot,
		"big": big.duplicate(), "relics": relics.duplicate(), "map": map.duplicate(true), "pos": pos,
		"rng_seed": rng.seed, "rng_state": rng.state, "stage": stage.duplicate(true)}


func load_dict(d: Dictionary) -> void:
	hero_id = d["hero_id"]
	hero = GameData.HEROES[hero_id]
	hp = d["hp"]
	max_hp = d["max_hp"]
	slots = d["slots"].duplicate()
	per_slot = d["per_slot"]
	big = d["big"].duplicate()
	relics = d["relics"].duplicate()
	map = d["map"].duplicate(true)
	pos = d["pos"]
	rng.seed = d["rng_seed"]
	rng.state = d["rng_state"] # after the seed, which resets the state
	stage = d["stage"].duplicate(true)
	_rebuild_army()


## What the slot list shows: the hero, where the run stands and its army.
func save_meta() -> Dictionary:
	var where := "On the march"
	match str(stage.get("screen", "map")):
		"battle":
			where = {"elite": "Fighting an elite", "boss": "Storming the keep"}.get(stage.get("type"), "In battle")
		"units", "pick_slot", "relics":
			where = "Taking the spoils"
		"camp":
			where = "At camp"
		"shrine":
			where = "At a shrine"
	var ports: Array = []
	for uid in army:
		ports.append([uid, army[uid]])
	return {"hero": "%s %s" % [hero.get("name", ""), hero.get("title", "")], "where": where, "hp": hp,
		"max_hp": max_hp, "place": pos.x + 1, "places": LAYERS, "army": ports,
		"player": Profile.player_name(), "player_id": Profile.player_id()} # who played, for playtests


## Autosave into this run's slot (main.gd calls it whenever the run moves on, and at battle checkpoints).
func save() -> void:
	if slot >= 0 and not hero_id.is_empty():
		SaveGame.write(slot, save_meta(), to_dict())


# ---------------------------------------------------------------- run

func mods() -> Dictionary:
	var m := {}
	_add_mods(m, hero.get("mods", {}))
	for r in relics:
		_add_mods(m, GameData.RELICS[r]["mods"])
	return m


static func _add_mods(into: Dictionary, src: Dictionary) -> void:
	for k in src:
		into[k] = into.get(k, 0) + src[k]


func army_list() -> Array:
	return GameData.army_list(slots, big, per_slot)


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
	var keys: Array = GameData.UNITS.keys()
	_shuffle(keys)
	return keys.slice(0, n)


func relic_offers(n: int) -> Array:
	var keys: Array = GameData.RELICS.keys().filter(func(k): return not relics.has(k))
	_shuffle(keys)
	return keys.slice(0, n)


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
	var table := [["battle", 40], ["elite", 15 if l >= 2 else 0], ["recruit", 20], ["rest", 10], ["shrine", 15]]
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


func enemy_for(type: String, layer: int) -> Dictionary:
	var e: Dictionary
	if type == "boss":
		e = GameData.BOSS.duplicate(true)
	else:
		e = GameData.ENEMY_HEROES[rng.randi() % GameData.ENEMY_HEROES.size()].duplicate(true)
	var size := 12 + layer
	var hp_ := 10 + int(layer * 1.7) # in step with hero HP (see GameData.HEROES)
	match type:
		"elite":
			size = 16 + layer
			hp_ = 18 + int(layer * 1.7)
			e["name"] += " (Elite)"
		"boss":
			size = 26
			hp_ = 36
	# core slots of the same size, like the player's (GameData.SLOTS)
	var army_: Array = GameData.army_list(e["pool"], {}, maxi(1, roundi(float(size) / e["pool"].size())))
	var elites: int = {"elite": 2, "boss": 3}.get(type, 1 if layer >= 2 else 0) # Leadership, later
	for i in elites:
		army_.append(e["elite"])
	if type == "elite" or type == "boss":
		army_.append(e["champion"])
	e["army"] = army_
	e["hp"] = hp_
	return e
