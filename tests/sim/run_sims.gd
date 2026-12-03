extends SceneTree
## AI-vs-AI battles under each matching rule, for balancing. The same seeds are used for every rule,
## cycling through all 9 player-hero / enemy-hero pairings. Both sides have 40 HP.
##   godot --headless --path . -s tests/sim/run_sims.gd -- [battles per rule] [rules, e.g. A,D]
## The default is 9 battles per rule. B almost never forms anything, so its battles run to the
## 300 side-turn cap and are slow.

const CONFIGS := [
	["A  colour only, sum of members (the rule before D)", "A", {}],
	["B  colour + type", "B", {}],
	["C  colour only, pure +25%", "C", {}],
	["D  game rules (empowered +25%)", "D", {}],
	["D  empowered +50%", "D", {"empowered_bonus": 0.25}],
]
const CAP := 300

var Side: GDScript


func _init() -> void:
	Side = load(get_script().resource_path.get_base_dir() + "/rule_variants.gd")
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 9
	var only: String = args[1] if args.size() > 1 else ""
	print("%d battles per rule" % n)
	for cfg in CONFIGS:
		if only != "" and not only.split(",").has(cfg[1]):
			continue
		var t0 := Time.get_ticks_msec()
		var st := {"battles": 0, "wins0": 0, "turns": 0, "capped": 0, "side_turns": 0, "dead": 0,
			"forms": 0, "power": 0, "walls": 0, "combos": 0, "strikes": 0, "hero_dmg": 0, "hero_hits": 0,
			"charge": {}, "rank": {}, "troop": {}}
		for g in n:
			_battle(g, cfg, st)
		_report(cfg[0], st, Time.get_ticks_msec() - t0)
	quit()


func _battle(seed_value: int, cfg: Array, st: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	seed(seed_value)
	var h: Dictionary = GameData.HEROES.values()[seed_value % 3]
	var army: Array = []
	for uid in h["army"]:
		for i in h["army"][uid]:
			army.append(uid)
	var e: Dictionary = GameData.ENEMY_HEROES[(seed_value / 3) % 3]
	var earmy: Array = []
	for i in 20:
		earmy.append(e["pool"][i % e["pool"].size()])
	var hmods: Dictionary = h["mods"].duplicate()
	hmods.merge(cfg[2])
	var emods: Dictionary = e["mods"].duplicate()
	emods.merge(cfg[2])
	var sides := [Side.new("P", hmods, army, 40, 40, rng, h["ability"]),
		Side.new("E", emods, earmy, 40, 40, rng, e["ability"])]
	for s in sides:
		s.rule = cfg[1]
	for s in sides:
		s.reinforce()
	var seen := [{}, {}]
	var made := [0, 0]
	_scan(sides, seen, st, made)
	var turn := 0
	for t in CAP:
		var me: BattleSide = sides[turn]
		var foe: BattleSide = sides[1 - turn]
		st["side_turns"] += 1
		made = [0, 0]
		for rd in me.tick_formations(1):
			_strike(me, foe, rd, st)
		_scan(sides, seen, st, made)
		if foe.hp <= 0:
			_finish(st, turn, t)
			return
		var actions: int = me.actions_per_turn()
		var guard := 0
		var ended := false
		while actions > 0 and not ended and guard < 40:
			guard += 1
			var a: Dictionary = BattleAI.choose(me, foe)
			match a["type"]:
				"move":
					actions -= 1
					var r: Dictionary = me.move(a["a"], a["b"])
					actions += r["bonus"]
					st["combos"] += r["bonus"]
				"delete":
					actions -= 1
					var r: Dictionary = me.delete(a["c"], a["i"])
					actions += r["bonus"]
					st["combos"] += r["bonus"]
				"reinforce":
					me.reinforce()
					actions -= me.reinforce_cost()
				"ability":
					var res: Dictionary = me.use_ability(foe)
					actions += int(res.get("actions", 0))
					for rd in res.get("ready", []):
						_strike(me, foe, rd, st)
				_:
					ended = true
			_scan(sides, seen, st, made)
			if foe.hp <= 0:
				_finish(st, turn, t)
				return
		if made[turn] == 0:
			st["dead"] += 1
		turn = 1 - turn
	st["capped"] += 1
	st["battles"] += 1
	st["turns"] += CAP


func _strike(me: BattleSide, foe: BattleSide, rd: Array, st: Dictionary) -> void:
	var res: Dictionary = me.strike(rd[0], rd[1], foe)
	if res.is_empty():
		return
	st["strikes"] += 1
	st["hero_dmg"] += res["hero_dmg"]
	if res["hero_dmg"] > 0:
		st["hero_hits"] += 1


## Count each new formation and wall once, when it first appears on either board.
func _scan(sides: Array, seen: Array, st: Dictionary, made: Array) -> void:
	for s in 2:
		for col in sides[s].columns:
			for p in col:
				var key := "%s%d" % [p["kind"], p["id"]]
				if p["kind"] == "unit" or seen[s].has(key):
					continue
				seen[s][key] = true
				if p["kind"] == "wall":
					st["walls"] += 1
					continue
				made[s] += 1
				st["forms"] += 1
				st["power"] += p["power"]
				_inc(st["charge"], p["turns"])
				_inc(st["rank"], p["rank"])
				_inc(st["troop"], p["troop"])


func _inc(d: Dictionary, k: Variant) -> void:
	d[k] = d.get(k, 0) + 1


func _finish(st: Dictionary, winner: int, t: int) -> void:
	st["battles"] += 1
	st["turns"] += t + 1
	if winner == 0:
		st["wins0"] += 1


func _pct(d: Dictionary, total: int) -> String:
	var keys := d.keys()
	keys.sort()
	var parts: Array = []
	for k in keys:
		parts.append("%s %d%%" % [str(k), roundi(100.0 * d[k] / maxf(1, total))])
	return ", ".join(parts)


func _report(label: String, st: Dictionary, ms: int) -> void:
	var b: int = st["battles"]
	var turns: float = st["side_turns"]
	var f: int = st["forms"]
	print("\n== %s  (%.0fs)" % [label, ms / 1000.0])
	print("  player-hero side wins %d%%   rounds per battle %.1f   capped at %d side-turns: %d" % [
		roundi(100.0 * st["wins0"] / b), st["turns"] / 2.0 / b, CAP, st["capped"]])
	print("  per side-turn: formations %.2f   strikes %.2f   hero damage %.1f   walls %.2f   combo actions %.2f" % [
		f / turns, st["strikes"] / turns, st["hero_dmg"] / turns, st["walls"] / turns, st["combos"] / turns])
	print("  side-turns with no new formation %d%%   avg formation power %.1f   strikes reaching the hero %d%%" % [
		roundi(100.0 * st["dead"] / turns), float(st["power"]) / maxf(1, f),
		roundi(100.0 * st["hero_hits"] / maxf(1, st["strikes"]))])
	print("  charge turns: %s" % _pct(st["charge"], f))
	print("  ranks: %s" % _pct(st["rank"], f))
	print("  troops: %s" % _pct(st["troop"], f))
