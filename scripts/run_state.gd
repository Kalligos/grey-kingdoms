extends Node
## Autoload: everything that persists across one roguelite run (hero, army, relics, map position, HP).

const LAYERS := 9
const ARMY_CAP := 36

var hero_id := ""
var hero: Dictionary = {}
var hp := 0
var max_hp := 0
var army: Dictionary = {} ## unit_id -> count
var relics: Array = []
var map: Array = [] ## Array of layers; each layer is an Array of node Dictionaries
var pos := Vector2i(-1, -1)
var rng := RandomNumberGenerator.new()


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
	army = hero["army"].duplicate()
	relics = []
	pos = Vector2i(-1, -1)
	generate_map()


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
	var out: Array = []
	for uid in army:
		for i in army[uid]:
			out.append(uid)
	return out


func army_size() -> int:
	var n := 0
	for uid in army:
		n += army[uid]
	return n


func add_units(uid: String, n: int) -> void:
	army[uid] = army.get(uid, 0) + mini(n, maxi(0, ARMY_CAP - army_size()))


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
			layer.append({"type": _roll_type(l), "links": [],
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


func _roll_type(l: int) -> String:
	if l == 0:
		return "battle"
	if l == LAYERS - 1:
		return "boss"
	if l == LAYERS - 2:
		return "rest"
	var table := [["battle", 40], ["elite", 15 if l >= 2 else 0], ["recruit", 20], ["rest", 10], ["shrine", 15]]
	var total := 0
	for e in table:
		total += e[1]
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
	var army_: Array = []
	for i in size:
		army_.append(e["pool"][rng.randi() % e["pool"].size()])
	var elites: int = {"elite": 2, "boss": 3}.get(type, 1 if layer >= 2 else 0) # Leadership, later
	for i in elites:
		army_.append(e["elite"])
	if type == "elite" or type == "boss":
		army_.append(e["champion"])
	e["army"] = army_
	e["hp"] = hp_
	return e
