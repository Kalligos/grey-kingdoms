extends SceneTree
## Run: godot --headless --path . -s tests/test_rules.gd

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	# Vertical match -> formation
	var s := BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("spear", 0), s.new_unit("spear", 0)]
	s.columns[1] = [s.new_unit("archer", 0)]
	var r := s.move(1, 0)
	check(r["formations"] == 1, "vertical match forms a formation")
	var f0: Dictionary = s.columns[0][0]
	check(f0["kind"] == "formation" and f0["troop"] == "spear" and f0["rank"] == "standard",
		"2 spears + 1 archer fight as standard spearmen")
	check(f0["power"] == 9 and f0["turns"] == 2, "standard = 3 x the troop's ATK, the troop's charge")

	# Troop type: 2 alike = standard, 3 alike = empowered, all different = militia
	var fa := form(["archer", "brute", "archer"])
	check(fa["troop"] == "archer" and fa["power"] == 6 and fa["turns"] == 1, "2 archers + brute = fast archers")
	var fm := form(["spear", "archer", "brute"])
	check(fm["troop"] == "militia" and fm["rank"] == "neutral" and fm["power"] == 9 and fm["turns"] == 2,
		"3 different = militia")
	var fe := form(["mystic", "mystic", "mystic"])
	check(fe["rank"] == "empowered" and fe["power"] == 11 and fe["meter"] == 9, "empowered = +25% power")
	check(form(["spear", "spear", "spear"], {"empowered_bonus": 0.25})["power"] == 14, "empowered_bonus mod adds up")
	check(form(["brute", "brute", "brute"], {"power_bonus": 0.25})["power"] == 23, "power_bonus stacks on top")
	check(fm["members"] == ["spear", "archer", "brute"], "members keep the real units")

	# Horizontal match -> walls, sorted to the front
	s = BattleSide.new("A", {"wall_hp": 1}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("spear", 1)]
	s.columns[1] = [s.new_unit("shield", 1)]
	s.columns[2] = [s.new_unit("spear", 2)]
	s.columns[3] = [s.new_unit("spear", 1)]
	r = s.move(3, 2)
	check(r["walls"] == 0, "no wall when row 0 doesn't line up")
	s.columns[2] = [s.new_unit("spear", 1)]
	r = s.resolve()
	check(r["walls"] == 3, "three in a row make walls")
	check(s.columns[1][0]["hp"] == 3 + 3 + 1, "shield wall gets bonus HP + mod")

	# Strike: power soaks through pieces then hits hero
	var atk := BattleSide.new("A", {}, [], 10, 10, rng)
	var def := BattleSide.new("D", {}, [], 20, 20, rng)
	atk.columns[2] = [atk.new_unit("brute", 0), atk.new_unit("brute", 0), atk.new_unit("brute", 0)]
	atk.resolve()
	def.columns[2] = [def.new_unit("spear", 1)] # 2 toughness
	var f: Dictionary = atk.columns[2][0]
	var log := atk.strike(2, f["id"], def)
	check(log["hero_dmg"] == 19 - 2, "leftover power hits hero (empowered brutes: 19)")
	check(def.hp == 3, "hero HP reduced")
	check(atk.reserve.size() == 3 and def.reserve.size() == 1, "units return to reserve")

	# Reinforce fills without accidental matches
	s = BattleSide.new("A", {}, ["spear", "spear", "archer", "archer", "brute", "brute"].duplicate() + ["spear"].duplicate(), 10, 10, rng)
	for i in 20:
		s.reserve.append(["spear", "archer", "shield"][i % 3])
	s.reinforce()
	var formed := 0
	for col in s.columns:
		for p in col:
			if p["kind"] != "unit":
				formed += 1
	check(formed == 0, "reinforce avoids matches")

	# AI vs AI full battles terminate
	var wins := [0, 0]
	var total_turns := 0
	for game in 30:
		var res := sim(game)
		wins[res[0]] += 1
		total_turns += res[1]
		check(res[1] < 300, "game %d finished" % game)
	print("AI vs AI: side0 wins %d, side1 wins %d, avg turns %.1f" % [wins[0], wins[1], total_turns / 30.0])

	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	quit(1 if failures > 0 else 0)


## The formation that three units (front to back, same colour) make.
func form(units: Array, mods: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var s := BattleSide.new("F", mods, [], 10, 10, rng)
	for u in units:
		s.columns[0].append(s.new_unit(u, 0))
	s.resolve()
	return s.columns[0][0]


func sim(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	seed(seed_value)
	var h: Dictionary = GameData.HEROES.values()[seed_value % 3]
	var army: Array = []
	for uid in h["army"]:
		for i in h["army"][uid]:
			army.append(uid)
	var e: Dictionary = GameData.ENEMY_HEROES[seed_value % 3]
	var earmy: Array = []
	for i in 20:
		earmy.append(e["pool"][i % e["pool"].size()])
	var sides := [BattleSide.new("P", h["mods"], army, 40, 40, rng, h["ability"]),
		BattleSide.new("E", e["mods"], earmy, 40, 40, rng, e["ability"])]
	for s in sides:
		s.reinforce()
	var turn := 0
	for t in 300:
		var me: BattleSide = sides[turn]
		var foe: BattleSide = sides[1 - turn]
		for rd in me.tick_formations(1):
			me.strike(rd[0], rd[1], foe)
		if foe.hp <= 0:
			return [turn, t]
		var actions := me.actions_per_turn()
		var guard := 0
		var ended := false
		while actions > 0 and not ended and guard < 40:
			guard += 1
			var a := BattleAI.choose(me, foe)
			match a["type"]:
				"move":
					actions -= 1
					actions += me.move(a["a"], a["b"])["bonus"]
				"delete":
					actions -= 1
					actions += me.delete(a["c"], a["i"])["bonus"]
				"reinforce":
					me.reinforce()
					actions -= me.reinforce_cost()
				"ability":
					var res := me.use_ability(foe)
					actions += int(res.get("actions", 0))
					for rd in res.get("ready", []):
						me.strike(rd[0], rd[1], foe)
				_:
					ended = true
			if foe.hp <= 0:
				return [turn, t]
		check(guard < 40, "AI turn terminates")
		turn = 1 - turn
	return [0, 999]
