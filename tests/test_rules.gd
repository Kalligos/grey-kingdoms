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
	check(f0["power"] == 3 and f0["turns"] == 3, "standard = the Spearman's ATK and charge")
	check(r["bonus"] == 0, "a plain match gives no bonus action")

	# Troop type: 2 alike = standard, 3 alike = empowered, all different = militia
	var fa := form(["archer", "brute", "archer"])
	check(fa["troop"] == "archer" and fa["power"] == 2 and fa["turns"] == 1, "2 archers + brute = fast archers")
	var fm := form(["spear", "archer", "brute"])
	check(fm["troop"] == "militia" and fm["rank"] == "neutral" and fm["power"] == 3 and fm["turns"] == 3,
		"3 different = militia")
	var fe := form(["mystic", "mystic", "mystic"])
	check(fe["rank"] == "empowered" and fe["power"] == 5 and fe["meter"] == 9,
		"empowered = ATK and meter +50% (4.5 rounds to 5)")
	check(form(["brute", "brute", "brute"])["power"] == 8, "empowered Brutes: 7.5 rounds to 8")
	check(form(["brute", "brute", "brute"], {"empowered_bonus": 0.25})["power"] == 9, "empowered_bonus mod")
	check(form(["brute", "brute", "brute"], {"power_bonus": 0.25})["power"] == 9, "power_bonus on top")
	check(form(["spear", "spear", "archer"], {"power_plus": 1})["power"] == 4, "power_plus adds a flat 1")
	check(fm["members"] == ["spear", "archer", "brute"], "members keep the real units")

	# Elites: 2 rows tall; they charge with the two units of their colour right behind them
	s = BattleSide.new("E", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("knight", 1), s.new_unit("spear", 1)]
	check(s.columns[0][0]["kind"] == "elite" and s.column_height(0) == 3, "an elite takes 2 rows")
	s.columns[1] = [s.new_unit("brute", 1)]
	r = s.move(1, 0)
	var ef: Dictionary = s.columns[0][0]
	check(r["formations"] == 1 and ef["kind"] == "formation" and ef.get("elite", false) and ef["height"] == 2,
		"elite + 2 units of its colour = a charging elite, still 2 rows tall")
	check(ef["troop"] == "knight" and ef["rank"] == "standard" and ef["power"] == GameData.ELITES["knight"]["atk"]
		and ef["turns"] == GameData.ELITES["knight"]["charge"], "it fights as the elite")
	check(ef["members"] == ["knight", "spear", "brute"], "the units that joined it are its members")
	var ke := form(["knight", "rider", "archer"])
	check(ke["rank"] == "empowered" and ke["power"] == 9, "backed by its own family (Riders): empowered")
	check(not form(["knight", "rider"]).has("power") and form(["warden", "spear", "spear", "spear"])["elite"],
		"one unit isn't enough; the elite takes the first two of a longer run")
	s = BattleSide.new("E", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("warden", 0), s.new_unit("spear", 0), s.new_unit("spear", 1)]
	s.resolve()
	check(s.columns[0][0]["kind"] == "elite", "a unit of another colour doesn't complete it")
	check(s.can_delete(0, 0), "elites can be dismissed")
	s.columns[0].resize(1) # just the Warden
	for k in 5:
		s.columns[1].append(s.new_unit("spear", k % 3))
	check(s.can_pick(0) and not s.can_move(0, 1) and s.can_move(0, 2), "an elite moves only where 2 rows are free")
	check(not s._would_match(0, 0) and not s._would_match(2, 0, "warden"), "placing an elite never matches")
	s.columns[0].append(s.new_unit("spear", 0))
	check(s._would_match(0, 0), "reinforce won't complete an elite by accident")
	s = BattleSide.new("E", {}, ["knight", "knight"], 10, 10, rng)
	for c in BattleSide.COLS:
		for k in 5:
			s.columns[c].append(s.new_unit("spear", (c + k) % 3))
	check(not s.can_reinforce(), "no room for an elite: nothing to reinforce")
	s.columns[3].pop_back()
	check(s.can_reinforce() and s.reinforce() == 1, "an elite goes where 2 rows are free")
	check(s.reserve.size() == 1 and s.columns[3].back()["kind"] == "elite", "the other one waits in the reserve")

	# Cascades: matches set off by a gap or by pieces sliding give +1 action each
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("spear", 0), s.new_unit("spear", 1), s.new_unit("spear", 0), s.new_unit("spear", 0)]
	r = s.delete(0, 1)
	check(r["formations"] == 1 and r["bonus"] == 1, "dismissing a unit that closes a match = +1 action")
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("spear", 1), s.new_unit("spear", 0), s.new_unit("spear", 0)]
	s.columns[1] = [s.new_unit("spear", 2), s.new_unit("spear", 1), s.new_unit("spear", 2), s.new_unit("spear", 1)]
	s.columns[2] = [s.new_unit("spear", 1), s.new_unit("spear", 2), s.new_unit("spear", 1), s.new_unit("spear", 1)]
	s.columns[3] = [s.new_unit("spear", 0)]
	r = s.move(3, 0) # the new formation sorts forward, pushing a crimson unit into a crimson row
	check(r["formations"] == 1 and r["walls"] == 3 and r["cascades"] == 1 and r["bonus"] == 1,
		"a wall made by the slide after a match = +1 action")

	# Walls merge with a wall in front of them, up to double a wall's strength
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s._make_wall(s.new_unit("spear", 0)), s._make_wall(s.new_unit("spear", 0))]
	s.resolve()
	check(s.columns[0].size() == 1 and s.columns[0][0]["hp"] == 2 * GameData.WALL_HP
		and s.columns[0][0].get("merged", false),
		"two walls merge into one double wall")
	check(s.columns[0][0]["members"].size() == 1 and s.reserve.size() == 1,
		"the merged-in wall's soldier returns to the reserve")
	s.columns[0].append(s._make_wall(s.new_unit("spear", 0)))
	s.resolve()
	check(s.columns[0].size() == 2, "a full double wall doesn't take a third")
	s.columns[0][0]["hp"] = 1
	s.resolve()
	check(s.columns[0].size() == 1 and s.columns[0][0]["hp"] == 1 + GameData.WALL_HP,
		"a damaged double wall tops up")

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
	check(s.columns[1][0]["hp"] == GameData.WALL_HP + GameData.UNITS["shield"]["wall"] + 1,
		"shield wall gets bonus HP + mod")

	# Linked charge: same-colour formations that become ready together gain LINK_BONUS per partner
	var ls := BattleSide.new("L", {}, [], 10, 10, rng)
	for c in 3:
		for k in 3:
			ls.columns[c].append(ls.new_unit("spear", 0 if c < 2 else 1))
	ls.resolve()
	check(ls.link_partners(ls.columns[0][0]) == 1, "same colour + same timer = linked")
	var p0: int = ls.columns[0][0]["power"]
	for c in 3:
		ls.columns[c][0]["turns"] = 1
	var ready := ls.tick_formations(1)
	check(ready.size() == 3, "all three ready")
	check(ls.columns[0][0].get("link", 0) == 2 and ls.columns[1][0]["link"] == 2, "two crimson banners link")
	check(ls.columns[0][0]["power"] == int(round(p0 * (1.0 + GameData.LINK_BONUS))), "link bonus applied")
	check(not ls.columns[2][0].has("link") and ls.columns[2][0]["power"] == p0, "a lone azure banner doesn't link")
	check(is_equal_approx(ls.link_bonus(3), GameData.LINK_BONUS + GameData.LINK_STEP), "bigger links grow a bit")

	# Every sound effect builds
	for sfx in Synth.SFX:
		check(Synth.sfx(sfx).data.size() > 0, "sound %s builds" % sfx)

	# Strike: power soaks through pieces then hits hero
	var atk := BattleSide.new("A", {}, [], 10, 10, rng)
	var def := BattleSide.new("D", {}, [], 20, 20, rng)
	atk.columns[2] = [atk.new_unit("brute", 0), atk.new_unit("brute", 0), atk.new_unit("brute", 0)]
	atk.resolve()
	def.columns[2] = [def.new_unit("spear", 1)] # 2 toughness
	var f: Dictionary = atk.columns[2][0]
	var log := atk.strike(2, f["id"], def)
	check(log["hero_dmg"] == 8 - 1, "leftover power hits hero (empowered Brutes 8, Spearman 1)")
	check(def.hp == 13, "hero HP reduced")
	check(atk.reserve.size() == 3 and def.reserve.size() == 1, "units return to reserve")

	# A strike's gap can cascade on the striker's own side
	atk = BattleSide.new("A", {}, [], 10, 10, rng)
	def = BattleSide.new("D", {}, [], 20, 20, rng)
	atk.columns[0] = [atk.new_unit("brute", 0), atk.new_unit("brute", 0), atk.new_unit("brute", 0),
		atk.new_unit("spear", 1)]
	atk.columns[1] = [atk.new_unit("spear", 1)]
	atk.columns[2] = [atk.new_unit("spear", 1)]
	atk.resolve()
	log = atk.strike(0, atk.columns[0][0]["id"], def)
	check(log["bonus"] == 1, "the unit behind slides into a row of walls = +1 action")

	# What a strike breaks leaves a gap that only closes when the struck side's turn starts
	atk = BattleSide.new("A", {}, [], 10, 10, rng)
	def = BattleSide.new("D", {}, [], 20, 20, rng)
	atk.columns[0] = [atk.new_unit("spear", 2), atk.new_unit("spear", 2), atk.new_unit("spear", 2)]
	atk.resolve()
	atk.columns[0][0]["power"] = GameData.UNITS["spear"]["hp"] # just enough to break the front unit
	def.columns[0] = [def.new_unit("spear", 1), def.new_unit("spear", 0)]
	def.columns[1] = [def.new_unit("spear", 0)]
	def.columns[2] = [def.new_unit("spear", 0)]
	def.resolve()
	log = atk.strike(0, atk.columns[0][0]["id"], def)
	check(log["kills"] == 1 and log["hero_dmg"] == 0, "the strike breaks only the front unit")
	check(def.gaps[0] == 1 and def.piece_index_at(0, 1) == 0, "the unit behind stays put")
	check(def.columns[1][0]["kind"] == "unit", "nothing matches on the struck side yet")
	r = def.settle()
	check(def.gaps[0] == 0 and r["walls"] == 3 and r["bonus"] == 1,
		"at the struck side's turn the gap closes: its match is a cascade, +1 action")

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
	earmy.append_array([e["elite"], e["elite"]])
	var sides := [BattleSide.new("P", h["mods"], army, 16, 16, rng, h["ability"]),
		BattleSide.new("E", e["mods"], earmy, 16, 16, rng, e["ability"])]
	for s in sides:
		s.reinforce()
	var turn := 0
	for t in 300:
		var me: BattleSide = sides[turn]
		var foe: BattleSide = sides[1 - turn]
		var ready := me.tick_formations(1)
		var cascades: int = me.settle()["bonus"] # the gaps the foe left close
		for rd in ready:
			cascades += int(me.strike(rd[0], rd[1], foe).get("bonus", 0))
		if foe.hp <= 0:
			return [turn, t]
		var actions := me.actions_per_turn() + cascades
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
						actions += int(me.strike(rd[0], rd[1], foe).get("bonus", 0))
				_:
					ended = true
			if foe.hp <= 0:
				return [turn, t]
		check(guard < 40, "AI turn terminates")
		turn = 1 - turn
	return [0, 999]
