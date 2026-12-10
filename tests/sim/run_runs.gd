extends SceneTree
## Whole quick-fight runs, AI against AI, for balancing a run (hero levels, HP, enemy levels): the
## player's side plays with BattleAI, walks a random road and takes the spoils a plain player would
## (Muster when it can, else Bind wounds; the first relic, gear and talent offered; it never uses potions
## or relic powers, which only the player's touch does). Prints how many runs reach the boss
## and win, where the others fell, and the hero's level and HP along the way.
##   godot --headless --path . -s tests/sim/run_runs.gd -- [runs per hero] [first seed] [tidehold=N,bashhold=N]
## No screens, saves or animation: the same rules main.gd applies between battles (RunState, GameData).

const CAP := 300 ## side-turns before a battle counts as lost

var RS: GDScript


func _init() -> void:
	RS = load("res://scripts/run_state.gd")
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 10
	var first := int(args[1]) if args.size() > 1 else 1
	if args.size() > 2: # when the AI uses Turning Tide and Shield Bash (BattleSide.tide_hold, bash_hold)
		for kv in args[2].split(","):
			match kv.get_slice("=", 0):
				"tidehold": BattleSide.tide_hold = int(kv.get_slice("=", 1))
				"bashhold": BattleSide.bash_hold = float(kv.get_slice("=", 1))
	var t0 := Time.get_ticks_msec()
	for hero in GameData.hero_ids():
		var st := {"runs": 0, "won": 0, "died_at": {}, "level_at": {}, "hp_at": {}, "battles": 0,
			"fell_to": {}, "capped": 0}
		for k in n:
			_run(hero, first + k, st)
		_report(hero, st)
	print("\n%.0fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


func _run(hero: String, seed_value: int, st: Dictionary) -> void:
	var run: Node = RS.new()
	run.new_run(hero, seed_value)
	st["runs"] += 1
	while true:
		var next: Array = run.reachable()
		if next.is_empty():
			break
		var p: Vector2i = next[run.rng.randi() % next.size()]
		run.pos = p
		var type: String = run.map[p.x][p.y]["type"]
		_add(st["level_at"], p.x, run.level)
		_add(st["hp_at"], p.x, float(run.hp) / run.max_hp)
		match type:
			"battle", "elite", "boss":
				var e: Dictionary = run.enemy_for(type, p.x)
				st["battles"] += 1
				if not _fight(run, e, st):
					st["died_at"][p.x] = int(st["died_at"].get(p.x, 0)) + 1
					var key := "%s %s" % [type, e["name"]]
					st["fell_to"][key] = int(st["fell_to"].get(key, 0)) + 1
					break
				run.heal(roundi(float(run.mods().get("heal_after", 0.0)) * run.max_hp))
				run.equip.after_battle([]) # gear wears out
				if type == "boss":
					st["won"] += 1
					break
				var up: Dictionary = run.gain_levels(int(RS.LEVELS_FOR.get(type, 0)))
				for i in int(up["to"]) - int(up["from"]): # a talent each level: the first offered
					var tal: Array = run.talent_offers()
					if not tal.is_empty():
						run.talents.append(tal[0])
				for i in range(run.pack.size() - 1, -1, -1): # slots and affinity grow with the level
					run.wear_from_pack(i)
				if type == "elite" and not run.relic_offers(3).is_empty():
					run.take(run.relic_offers(3)[0])
				else:
					_spoils(run, 2 if type == "elite" else 1)
			"recruit":
				_spoils(run, 2)
			"rest":
				run.heal(int(run.max_hp * 0.35))
			"shrine":
				var offers: Array = run.relic_offers(2)
				if not offers.is_empty():
					run.take(offers[0])
			"armourer":
				var gear: Array = run.gear_offers(3)
				if not gear.is_empty():
					run.take(gear[0])
	run.free()


## Muster if there is room, else Bind wounds (main.gd).
func _spoils(run: Node, count: int) -> void:
	if run.can_muster(count):
		run.muster(count)
	else:
		run.heal(maxi(1, roundi(run.max_hp * 0.15)))


func _fight(run: Node, e: Dictionary, st: Dictionary) -> bool:
	var rng: RandomNumberGenerator = run.rng
	var me := BattleSide.new(run.hero.name, run.mods(), run.army_list(), run.hp, run.max_hp, rng,
		run.hero.ability, run.level)
	me.slots = GameData.slot_counts(run.slots)
	me.levels = run.troop_levels()
	var lv := int(e["level"])
	var foe := BattleSide.new(e["name"], e["mods"], e["army"], e["hp"], e["hp"], rng, e["ability"], lv)
	foe.levels = GameData.troop_levels(GameData.slot_counts(e["army"]).keys(), lv)
	me.reinforce()
	foe.reinforce()
	var sides := [me, foe]
	var turn := 0
	for t in CAP:
		var a: BattleSide = sides[turn]
		var b: BattleSide = sides[1 - turn]
		var ready: Array = a.start_turn()
		var actions: int = a.actions_per_turn() + int(a.settle()["bonus"])
		for rd in ready:
			if a.hp <= 0 or b.hp <= 0:
				break
			var res: Dictionary = a.strike(rd[0], rd[1], b)
			actions += int(res.get("bonus", 0))
		var guard := 0
		while actions > 0 and a.hp > 0 and b.hp > 0 and guard < 40:
			guard += 1
			var act: Dictionary = BattleAI.choose(a, b, actions)
			match act["type"]:
				"move":
					actions += int(a.move(act["a"], act["b"])["bonus"]) - 1
				"delete":
					var dr: Dictionary = a.delete(act["c"], act["i"])
					actions += int(dr["bonus"]) - 1
					b.burn_columns(dr.get("burns", []))
				"reinforce":
					actions -= a.call_reinforcements()
				"ability":
					var res: Dictionary = a.use_ability(b)
					actions += int(res.get("actions", 0))
					for rd in res.get("ready", []):
						if a.hp <= 0 or b.hp <= 0:
							break
						actions += int(a.strike(rd[0], rd[1], b).get("bonus", 0))
				_:
					break
		if me.hp <= 0 or foe.hp <= 0:
			run.hp = maxi(0, me.hp)
			return foe.hp <= 0 and me.hp > 0
		turn = 1 - turn
	st["capped"] += 1
	run.hp = me.hp
	return false


static func _add(d: Dictionary, k: Variant, v: float) -> void:
	if not d.has(k):
		d[k] = [0.0, 0]
	d[k][0] += v
	d[k][1] += 1


func _report(hero: String, st: Dictionary) -> void:
	var n: int = st["runs"]
	print("\n== %s: %d runs, won %d%%, %.1f battles a run, %d battles hit the turn cap" % [hero, n,
		roundi(100.0 * st["won"] / n), float(st["battles"]) / n, st["capped"]])
	var deaths: Array = []
	for l in range(RS.LAYERS):
		if st["died_at"].has(l):
			deaths.append("place %d: %d" % [l + 1, st["died_at"][l]])
	print("  fell at: %s" % (", ".join(deaths) if not deaths.is_empty() else "-"))
	var lv: Array = []
	for l in range(RS.LAYERS):
		if st["level_at"].has(l):
			var a: Array = st["level_at"][l]
			var h: Array = st["hp_at"][l]
			lv.append("%d: lv %.1f, hp %d%%" % [l + 1, a[0] / a[1], roundi(100.0 * h[0] / h[1])])
	print("  arriving at each place: %s" % ", ".join(lv))
	var fell: Array = []
	for k in st["fell_to"]:
		fell.append("%s %d" % [k, st["fell_to"][k]])
	print("  fell to: %s" % ", ".join(fell))
