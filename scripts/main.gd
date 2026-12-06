extends Node
## Top-level flow: title -> hero select -> map <-> (battle | event) -> reward -> ... -> boss.

const BattleScreen := preload("res://scripts/battle/battle.gd")

var current: Node = null


func _ready() -> void:
	_title()


func _swap(n: Node) -> void:
	if current:
		current.queue_free()
	current = n
	add_child(n)


## options: [label, description, callback, portraits ([unit id, count] pairs, optional)] (see MenuScreen).
func _menu(title: String, body: String, options: Array, art: String = "") -> void:
	Sound.music("camp")
	_swap(MenuScreen.new().setup(title, body, options, art))


func _title() -> void:
	_menu("Records of the\nGrey Kingdoms",
		"A tactical column-battler prototype. Line up your troops into charging attacks and walls, march across a shattered land, and see how far one hero can get.",
		[["New Run", "", _hero_select]], "banners")


func _hero_select() -> void:
	var opts: Array = []
	for id in GameData.HEROES:
		var h: Dictionary = GameData.HEROES[id]
		var ab: Dictionary = GameData.ABILITIES[h["ability"]]
		var counts := GameData.slot_counts(h["slots"])
		var army: Array = counts.keys().map(func(u): return [u, counts[u] * GameData.SLOT_SIZE])
		for b in h["big"]:
			army.append([b, h["big"][b]])
		opts.append(["%s %s" % [h["name"], h["title"]],
			"HP %d. Passive: %s Ability - %s: %s" % [h["max_hp"], h["passive_desc"], ab["name"], ab["desc"]],
			_start_run.bind(id), army])
	_menu("Choose your hero", "", opts)


func _start_run(id: String) -> void:
	RunState.new_run(id, _url_seed())
	_show_map()


func _show_map() -> void:
	Sound.music("camp")
	var m := MapScreen.new()
	m.node_selected.connect(_on_node)
	_swap(m)


func _on_node(p: Vector2i) -> void:
	RunState.pos = p
	var type: String = RunState.map[p.x][p.y]["type"]
	match type:
		"battle", "elite", "boss":
			_battle(type, p.x)
		"recruit":
			_offer_units("Recruiting Post", "Fresh volunteers gather under your banner.", 2)
		"rest":
			var amount := int(RunState.max_hp * 0.35)
			RunState.heal(amount)
			_menu("Campfire", "Your company rests. You recover %d HP." % amount, [["March on", "", _show_map]])
		"shrine":
			_shrine()


func _battle(type: String, layer: int) -> void:
	var e := RunState.enemy_for(type, layer)
	var player := BattleSide.new(RunState.hero["name"], RunState.mods(), RunState.army_list(),
		RunState.hp, RunState.max_hp, RunState.rng, RunState.hero["ability"])
	player.slots = GameData.slot_counts(RunState.slots)
	var enemy := BattleSide.new(e["name"], e["mods"], e["army"], e["hp"], e["hp"], RunState.rng, e["ability"])
	var b := BattleScreen.new()
	b.setup(player, enemy, type.capitalize())
	b.finished.connect(func(won: bool, hp_left: int): _battle_done(type, won, hp_left))
	Sound.music("battle")
	_swap(b)


func _battle_done(type: String, won: bool, hp_left: int) -> void:
	RunState.hp = hp_left
	if not won:
		_menu("Defeat", "Your banner falls. The run is over.", [["Back to title", "", _title]])
		return
	RunState.heal(int(RunState.mods().get("heal_after", 0)))
	match type:
		"boss":
			_menu("Victory!", "The Grey Emperor is broken. The march is won.", [["Back to title", "", _title]],
				"banners")
		"elite":
			_offer_relics("Elite defeated!", "Among the spoils you find something of power.")
		_:
			_offer_units("Victory!", "Survivors of the field ask to join you.", 1)


## Every core slot gives the same number of units (GameData.SLOTS), so troops join as a Muster (count
## more in every slot) or retrain one slot as a new troop.
func _offer_units(title: String, body: String, count: int) -> void:
	var opts: Array = []
	if RunState.can_muster(count):
		opts.append(["Muster: +%d in every slot" % count,
			"%d more of each troop you lead." % count, _muster.bind(count),
			RunState.slots.map(func(u): return [u, 0])])
	for uid in RunState.unit_offers(2):
		var d: Dictionary = GameData.UNITS[uid]
		opts.append(["Retrain a slot as %s" % d["name"],
			"%s  (ATK %d, HP %d, charge %d)" % [d["desc"], d["atk"], d["hp"], d["charge"]],
			_pick_slot.bind(uid), [[uid, 0]]])
	opts.append(["Bind wounds", "Heal 5 HP instead.", func(): RunState.heal(5); _show_map()])
	_menu(title, body + "  (Army %d / %d)" % [RunState.army_size(), RunState.ARMY_CAP], opts)


func _pick_slot(uid: String) -> void:
	var opts: Array = []
	var name_: String = GameData.unit(uid)["name"]
	for i in RunState.slots.size():
		var old: String = RunState.slots[i]
		var after: Array = RunState.slots.duplicate()
		after[i] = uid
		var note := ""
		match after.count(uid):
			2: note = " In two slots, %s get only half the empowered bonus." % name_
			3: note = " In every slot, %s can't be empowered." % name_
		opts.append(["Replace your %s" % GameData.unit(old)["name"],
			"%d %s become %s.%s" % [RunState.per_slot, GameData.unit(old)["name"], name_, note],
			_retrain.bind(i, uid), [[old, RunState.per_slot]]])
	_menu("Retrain", "Which troop makes way for the %s?" % name_, opts)


func _muster(count: int) -> void:
	RunState.muster(count)
	_show_map()


func _retrain(slot: int, uid: String) -> void:
	RunState.retrain(slot, uid)
	_show_map()


func _offer_relics(title: String, body: String) -> void:
	var offers := RunState.relic_offers(3)
	if offers.is_empty():
		_offer_units(title, body, 2)
		return
	var opts: Array = []
	for r in offers:
		var d: Dictionary = GameData.RELICS[r]
		opts.append([d["name"], d["desc"], func(): RunState.relics.append(r); _show_map()])
	_menu(title, body, opts)


func _shrine() -> void:
	var offers := RunState.relic_offers(2)
	var opts: Array = []
	for r in offers:
		var d: Dictionary = GameData.RELICS[r]
		opts.append(["Take the %s (costs 6 HP)" % d["name"], d["desc"],
			func(): RunState.hp = maxi(1, RunState.hp - 6); RunState.relics.append(r); _show_map()])
	opts.append(["Leave it be", "", _show_map])
	_menu("Forgotten Shrine", "An old altar hums. Its gifts are paid for in blood.", opts)


## On the web build, "?seed=1234" in the URL makes a run repeatable (handy for bug reports).
func _url_seed() -> int:
	if not OS.has_feature("web"):
		return 0
	var q := str(JavaScriptBridge.eval("window.location.search", true))
	for part in q.trim_prefix("?").split("&"):
		if part.begins_with("seed="):
			return part.trim_prefix("seed=").to_int()
	return 0
