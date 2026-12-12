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
	check(fe["rank"] == "empowered" and fe["power"] == 5 and is_equal_approx(fe["meter"], 0.1875),
		"empowered = ATK and Lore +50% (4.5 rounds to 5; an eighth of the meter becomes 3/16)")
	check(form(["brute", "brute", "brute"])["power"] == 8, "empowered Brutes: 7.5 rounds to 8")
	check(form(["brute", "brute", "brute"], {"empowered_bonus": 0.25})["power"] == 9, "empowered_bonus mod")
	check(form(["brute", "brute", "brute"], {"power_bonus": 0.25})["power"] == 9, "power_bonus on top")
	check(form(["spear", "spear", "archer"], {"power_plus": 1})["power"] == 4, "power_plus adds a flat 1")
	check(fm["members"] == ["spear", "archer", "brute"], "members keep the real units")
	# Core slots: each gives the same number of units; a troop in 2 slots gets half the empowered bonus,
	# in all 3 none (the user's rule, 2026-12-05)
	var al := GameData.army_list(["archer", "mystic", "rider"], {"knight": 2, "destrier": 1})
	check(al.size() == 3 * GameData.SLOT_SIZE + 3 and al.count("archer") == GameData.SLOT_SIZE
		and al.count("rider") == GameData.SLOT_SIZE and al.count("knight") == 2,
		"3 core slots of the same size, then the elites and the champion")
	check(GameData.slot_counts(["archer", "archer", "mystic"]) == {"archer": 2, "mystic": 1}, "slot counts")
	for hid in GameData.hero_ids():
		check(GameData.hero(hid).slots.size() == GameData.SLOTS, "%s fills 3 core slots" % hid)

	# Typed content definitions, built from GameData's tables
	check(GameData.unit_ids().size() == 7 and GameData.unit_ids("elite").size() == 3
		and GameData.unit_ids("champion").size() == 3, "7 core troops, 3 elites, 3 champions")
	check(GameData.unit("shield").wall == 0.5 and GameData.unit("spear").wall == 0.0
		and GameData.unit("knight").tier == "elite" and GameData.unit("ettin").skill == "two_heads",
		"units keep their stats and tier")
	check(GameData.hero("ilsa").full_name() == "Marshal Ilsa the Unbending" and GameData.hero("oro").mods["free_reinforce"] == 1,
		"heroes keep their names and passives")
	check(GameData.enemy_heroes().size() == 3 and GameData.boss().slots.size() == 4
		and GameData.enemy_heroes()[1].elite == "warden", "enemy heroes and the boss")
	var army_ok := func(a: ArmyDef) -> bool: return a.slots.size() == 3 and GameData.is_elite(a.elite) and a.name != ""
	check(GameData.armies().size() == 3 and GameData.armies().all(army_ok), "armies with no leader: 3 core slots and an elite")
	check(GameData.relic_ids().size() == 12 and GameData.item("whetstone").mods == {"power_bonus": 0.15},
		"relics are items with their mods")
	check(GameData.item_ids("gear").size() == 6 and GameData.item_ids("potion").size() == 6
		and GameData.item("barding").durability == GameData.GEAR_DURABILITY and GameData.item("firepot").affinity == 0,
		"gear wears out, potions take no affinity")
	for id in GameData.unit_ids() + GameData.unit_ids("elite") + GameData.unit_ids("champion"):
		var ud := GameData.unit(id)
		check(ud.name != "" and ud.atk > 0 and ud.charge > 0 and GameData.SKILLS.has(ud.skill),
			"%s is complete" % id)
	var f2 := form(["brute", "brute", "brute"], {}, {"brute": 2})
	check(f2["rank"] == "empowered" and f2["power"] == 6, "Brutes in 2 slots: +25% (6.25 rounds to 6)")
	var f3 := form(["brute", "brute", "brute"], {}, {"brute": 3})
	check(f3["rank"] == "standard" and f3["power"] == 5, "Brutes in all 3 slots: never empowered")
	check(is_equal_approx(form(["mystic", "mystic", "mystic"], {}, {"mystic": 2})["meter"], 0.15625),
		"the meter bonus halves too")
	check(form(["brute", "brute", "brute"], {}, {"mystic": 2})["power"] == 8, "only the doubled troop is affected")


	# Elites: 2 rows tall; they charge with the two units of their colour right behind them
	s = BattleSide.new("E", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("knight", 1), s.new_unit("spear", 1)]
	check(s.columns[0][0]["kind"] == "elite" and s.column_height(0) == 3, "an elite takes 2 rows")
	s.columns[1] = [s.new_unit("brute", 1)]
	r = s.move(1, 0)
	var ef: Dictionary = s.columns[0][0]
	check(r["formations"] == 1 and ef["kind"] == "formation" and ef.get("elite", false) and ef["height"] == 2,
		"elite + 2 units of its colour = a charging elite, still 2 rows tall")
	check(ef["troop"] == "knight" and ef["rank"] == "standard" and ef["full"] == GameData.unit("knight").atk
		and ef["power"] == roundi(GameData.unit("knight").atk * GameData.BIG_START)
		and ef["turns"] == GameData.unit("knight").charge, "it fights as the elite")
	check(ef["members"] == ["knight", "spear", "brute"], "the units that joined it are its members")
	var ke := form(["knight", "rider", "archer"])
	check(ke["rank"] == "standard" and ke["full"] == 12 and ke["power"] == 6,
		"backed by its own family (Riders): never empowered (12), starting at half")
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

	# Free reinforce: 1 = always free; N = free once every N turns
	s = BattleSide.new("R", {"free_reinforce": 2}, ["spear", "spear", "spear", "spear"], 10, 10, rng)
	s.start_turn()
	check(s.reinforce_cost() == 0 and s.call_reinforcements() == 0 and s.reinforce_cost() == 1,
		"free_reinforce 2: free, then it costs an action")
	s.start_turn()
	check(s.reinforce_cost() == 1, "...on the next turn too")
	s.start_turn()
	check(s.reinforce_cost() == 0 and s.clone().reinforce_cost() == 0, "...and free again 2 turns later (clones keep it)")
	s = BattleSide.new("R", {"free_reinforce": 1}, ["spear", "spear"], 10, 10, rng)
	s.start_turn()
	check(s.call_reinforcements() == 0 and s.reinforce_cost() == 0, "free_reinforce 1: always free")

	# Champions: 2 columns wide, 2 rows tall, at the same rows in both columns
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("spear", 1)]
	var ch := s.new_unit("castellan", 0)
	check(ch["kind"] == "champion" and BattleSide.is_wide(ch) and ch["height"] == 2, "a champion is 2x2")
	s._drop(ch, 0)
	check(s.heights().slice(0, 2) == [3, 3] and s.piece_index_at(1, 0) == -1 and s.piece_index_at(1, 1) == 0,
		"it lines up behind the taller column, leaving the shorter one's front row empty")
	s.columns[0].append_array([s.new_unit("spear", 0), s.new_unit("spear", 0)])
	s.columns[1].append(s.new_unit("shield", 0))
	r = s.resolve()
	check(r["formations"] == 0, "3 units behind it aren't enough")
	s.columns[2] = [s.new_unit("archer", 0)]
	r = s.move(2, 1)
	var cf: Dictionary = s.columns[0][0]
	check(r["formations"] == 1 and cf.get("champion", false) and is_same(cf, s.columns[1][0])
		and cf["width"] == 2 and cf["height"] == 2,
		"2 units of its colour behind each half: it charges, one 2x2 piece in both columns")
	check(cf["full"] == GameData.unit("castellan").atk and cf["rank"] == "standard"
		and cf["members"].size() == 5, "it fights as the champion")
	check(s.heights().slice(0, 3) == [3, 2, 0] and s.columns[0][1]["color"] == 1,
		"the 4 units joined the banner, and it charges in front of the idle Spearman")
	s.tick_formations(1)
	check(cf["turns"] == GameData.unit("castellan").charge - 1, "it ticks once, not once per column")
	var cfam := champ("castellan", ["spear", "shield", "shield", "spear"])
	check(cfam["rank"] == "standard" and cfam["full"] == 50 and cfam["power"] == 25,
		"4 of its own family: never empowered (50), starting at half")
	check(champ("castellan", ["spear", "spear", "spear"]).get("kind", "") == "champion", "3 units: still idle")

	# One pool of power down both columns, nearest piece first (left column first at equal rows)
	var ca := BattleSide.new("A", {}, [], 10, 10, rng)
	var cd := BattleSide.new("D", {}, [], 20, 20, rng)
	var et := ca.new_unit("ettin", 2)
	ca._drop(et, 3)
	for k in 2:
		ca.columns[3].append(ca.new_unit("brute", 2))
		ca.columns[4].append(ca.new_unit("mystic", 2))
	ca.resolve()
	check(ca.columns[3][0]["full"] == 60 and ca.columns[3][0]["power"] == 30, "an Ettin: 60, half at first")
	ca.columns[3][0]["power"] = 20
	ca.columns[3][0]["skill"] = "" # Two heads is tested with the skills
	var wall := cd._make_wall(cd.new_unit("spear", 0))
	var near := cd.new_unit("brute", 0)
	var far := cd.new_unit("spear", 1)
	cd.columns[3] = [wall, far]
	cd.columns[4] = [near]
	var clog := ca.strike(3, ca.columns[3][0]["id"], cd)
	check(clog["hits"].map(func(h): return h["id"]) == [wall["id"], near["id"], far["id"]] and clog["kills"] == 3,
		"it meets the wall, then the Brute beside it, then the unit behind")
	check(clog["hero_dmg"] == 20 - 2 - 2 - 1 and cd.hp == 5, "what is left hits the hero")
	check(ca.reserve.size() == 5, "all five return to the reserve")

	# Breaking a champion leaves holes in both its columns: what stood behind stays put until settle
	ca = BattleSide.new("A", {}, [], 10, 10, rng)
	cd = BattleSide.new("D", {}, [], 20, 20, rng)
	ca.columns[1] = [ca.new_unit("spear", 2), ca.new_unit("spear", 2), ca.new_unit("spear", 2)]
	ca.resolve()
	ca.columns[1][0]["power"] = GameData.unit("destrier").hp
	cd.columns[0] = [cd.new_unit("spear", 1)]
	cd._drop(cd.new_unit("destrier", 0), 0)
	cd.columns[1].append(cd.new_unit("spear", 2))
	clog = ca.strike(1, ca.columns[1][0]["id"], cd)
	check(clog["kills"] == 1 and clog["hero_dmg"] == 0 and cd.piece_index_at(1, 3) == 1
		and cd.columns[0][1]["kind"] == "hole", "holes in both columns; the unit behind it stays at row 3")
	check(cd.close_gaps() and cd.piece_index_at(1, 0) == 0, "they close when the struck side's turn starts")

	# Moving a champion: the half you hold lands on the column you drop it on
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	var mc := s.new_unit("castellan", 1)
	s._drop(mc, 2)
	s.columns[3].append(s.new_unit("spear", 0))
	check(not s.can_pick(2) and not s.can_move(2, 5) and s.columns[3].back()["kind"] == "unit",
		"a unit behind one half pins it")
	s.columns[3].pop_back()
	check(s.can_pick(3) and s.can_move(3, 6) and not s.can_move(3, 3), "free once it is at the back of both")
	s.move(3, 6)
	check(is_same(s.columns[5].back(), mc) and is_same(s.columns[6].back(), mc) and mc["col"] == 5
		and s.columns[2].is_empty() and s.columns[3].is_empty(), "held by its right half and dropped on 6: columns 5-6")
	for k in 5:
		s.columns[0].append(s.new_unit("spear", k % 3))
	check(not s.can_move(5, 0) and s.can_move(5, 1) and s.can_move(5, 6), "it needs 2 free rows in both columns")
	var sc := s.clone()
	check(is_same(sc.columns[5].back(), sc.columns[6].back()) and not is_same(sc.columns[5].back(), mc),
		"a clone shares its own copy of the champion between both columns")
	s.delete(6, 0)
	check(s.columns[5].is_empty() and s.columns[6].is_empty() and s.reserve == ["castellan"],
		"dismissing it clears both columns")

	# Walls, then charging banners, then idle pieces: both sort past an idle champion if both its
	# columns have room
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	s._drop(s.new_unit("ettin", 1), 0)
	for k in 3:
		s.columns[0].append(s.new_unit("spear", 0))
	r = s.resolve()
	check(r["formations"] == 1 and s.columns[0][0]["kind"] == "formation" and s.columns[0][1]["kind"] == "champion"
		and s.rows()[0][1] == 3 and s.rows()[1][0] == 3 and s.heights()[1] == 5,
		"a charging banner behind it moves in front of it (empty rows in front of it in its other column)")
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	s._drop(s.new_unit("ettin", 1), 0)
	for k in 3:
		s.columns[0].append(s.new_unit("spear", 0))
	s.columns[1].append_array([s.new_unit("spear", 2), s.new_unit("spear", 0)])
	r = s.resolve()
	check(r["formations"] == 1 and s.columns[0][0]["kind"] == "champion" and s.columns[0][1]["kind"] == "formation",
		"no room behind it in its other column: the charging banner stays behind it")
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	s._drop(s.new_unit("ettin", 1), 0)
	s.columns[0].append_array([s._make_wall(s.new_unit("spear", 0)), s._make_wall(s.new_unit("spear", 0))])
	s.columns[1].append(s._make_wall(s.new_unit("spear", 0)))
	s.resolve()
	check(s.columns[0][0]["kind"] == "wall" and s.columns[0][0]["hp"] == 4 and s.columns[1][0]["kind"] == "wall"
		and s.columns[0][1]["kind"] == "champion" and s.rows()[0][1] == 1 and s.rows()[1][1] == 1,
		"walls behind it move in front of it (and merge there)")
	s = BattleSide.new("C", {}, [], 10, 10, rng)
	s._drop(s.new_unit("ettin", 1), 0)
	s.columns[0].append_array([s._make_wall(s.new_unit("spear", 0)), s._make_wall(s.new_unit("spear", 0)),
		s.new_unit("spear", 0), s.new_unit("spear", 2)])
	for k in 4:
		s.columns[1].append(s.new_unit("spear", 1 + k % 2))
	s.resolve()
	check(s.columns[0][0]["kind"] == "champion" and s.columns[0][1]["kind"] == "wall" and s.columns[0][1]["hp"] == 4
		and s.heights()[1] == 6, "no room in its other column: the walls stay behind it, and merge there")
	s = BattleSide.new("C", {}, [], 10, 10, rng) # the user's game, 2026-12-06: it stopped behind a unit
	s.columns[1].append(s.new_unit("spear", 0))
	s._drop(s.new_unit("destrier", 2), 0)
	for c in 2:
		s.columns[c].append_array([s.new_unit("archer", 2), s.new_unit("rider", 2)])
	r = s.resolve()
	check(s.columns[0][0].get("champion", false) and s.columns[0][0]["kind"] == "formation"
		and is_same(s.columns[1][0], s.columns[0][0]) and s.rows()[0][0] == 0 and s.columns[1][1]["color"] == 0
		and s.rows()[1][1] == 2, "a charging champion moves in front of the idle unit in front of it")
	var champ_c: Dictionary = s.columns[0][0]
	var u0 := s.new_unit("spear", 0)
	for c in BattleSide.COLS:
		s.columns[c] = []
	s.columns[0] = [s._make_wall(s.new_unit("spear", 0)), s._make_wall(s.new_unit("spear", 1)),
		s._make_wall(s.new_unit("spear", 0)), champ_c]
	s.columns[1] = [u0, champ_c, s.new_unit("spear", 1)]
	s._sort_board()
	check(is_same(s.columns[1][0], u0) and s.rows()[1][1] == 3,
		"no room behind it: the idle unit stays in front")

	# Reinforce puts a champion as far forward as it fits, so there is room behind it
	s = BattleSide.new("C", {}, ["destrier"], 10, 10, rng)
	var hs := [4, 4, 1, 3, 0, 2, 5, 5]
	for c in BattleSide.COLS:
		for k in hs[c]:
			s.columns[c].append(s.new_unit("spear", (c + k) % 3))
	check(s.reinforce() == 1 and s.columns[4].back()["kind"] == "champion" and s.columns[4].back()["col"] == 4,
		"columns 4-5 (heights 0 and 2): it stands at row 2, with 2 rows free behind it")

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

	# Walls can be dismissed: the soldier returns to the reserve and what stood behind closes up
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s._make_wall(s.new_unit("spear", 0)), s.new_unit("spear", 1)]
	check(s.can_delete(0, 0), "a wall can be dismissed")
	s.delete(0, 0)
	check(s.columns[0].size() == 1 and s.columns[0][0]["kind"] == "unit" and s.reserve == ["spear"],
		"dismissing it frees its soldier and the unit behind moves up")

	# Walls grow with the hero's level: 2 at level 1, 7 at level 10 (the user's numbers)
	check(GameData.wall_hp(1) == 2 and GameData.wall_hp(GameData.MAX_LEVEL) == 7, "walls 2 -> 7")
	var steady := true
	for l in range(2, GameData.MAX_LEVEL + 1):
		steady = steady and GameData.wall_hp(l) >= GameData.wall_hp(l - 1) and GameData.wall_hp(l) - GameData.wall_hp(l - 1) <= 1
	check(steady, "never more than +1 a level")
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.level = 10
	check(s._make_wall(s.new_unit("spear", 0))["hp"] == 7 and s._make_wall(s.new_unit("shield", 0))["hp"] == 10,
		"a level 10 hero's walls (Shieldbearers +50%, rounded down)")

	# Troop levels: flat steps per tier (GameData.GROWTH)
	check(GameData.stat("spear", "atk", 5) == 7.0 and GameData.stat("spear", "hp", 5) == 2.0
		and GameData.stat("spear", "hp", 4) == 1.0, "a level 5 Spearman: ATK 3 -> 7, toughness 1 -> 2 (at level 5)")
	check(GameData.stat("castellan", "atk", 4) == 71.0 and GameData.stat("warden", "hp", 3) == 5.0,
		"champions +7 ATK a level, elites +0.5 toughness")
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.levels = {"spear": 3, "archer": 3}
	check(form_on(s, ["spear", "spear", "archer"])["power"] == 5, "a level 3 Spearman formation hits for 5")
	check(form_on(s, ["spear", "archer", "brute"])["power"] == 4, "militia grows with its members' average level (3,3,1 -> 2)")
	check(s.new_unit("spear", 0)["hp"] == 1 and s.clone().levels == s.levels, "levels are cloned")

	# Elites and champions start at half power and grow evenly to full by the time they strike
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	var wf := form_on(s, ["warden", "archer", "archer"])
	var seen_p: Array = []
	for k in 4:
		s.tick_formations(1)
		seen_p.append(wf["power"])
	check(wf["full"] == 13 and seen_p == [9, 10, 12, 13] and wf["turns"] == 0,
		"Warden: 7 (6.5 rounds up), then 9, 10, 12, 13 as it strikes")
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	wf = form_on(s, ["warden", "archer", "archer"])
	BattleSide.damage(wf, 3)
	for k in 4:
		s.tick_formations(1)
	check(wf["power"] == 10, "damage taken while charging is lost for good (13 - 3)")
	var hitter := BattleSide.new("H", {}, [], 10, 10, rng)
	hitter.columns[0] = [hitter.new_unit("brute", 0), hitter.new_unit("brute", 0), hitter.new_unit("brute", 0)]
	hitter.resolve()
	s = BattleSide.new("A", {}, [], 10, 10, rng)
	s.columns[0] = [s.new_unit("warden", 1), s.new_unit("archer", 1), s.new_unit("archer", 1)]
	s.resolve()
	s.columns[0][0]["skill"] = "" # without Brace (tested with the skills)
	clog = hitter.strike(0, hitter.columns[0][0]["id"], s)
	check(clog["kills"] == 1 and s.columns[0][0]["kind"] == "hole" and clog["hero_dmg"] == 1,
		"empowered Brutes (8) break a fresh Warden (7) and hit the hero for 1")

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
	check(s.columns[1][0]["hp"] == 4,
		"a Shieldbearer's wall: (2 + 1 from the mod) x 1.5, rounded down")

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

	# What a strike breaks leaves a hole that only closes when the struck side's turn starts
	atk = BattleSide.new("A", {}, [], 10, 10, rng)
	def = BattleSide.new("D", {}, [], 20, 20, rng)
	atk.columns[0] = [atk.new_unit("spear", 2), atk.new_unit("spear", 2), atk.new_unit("spear", 2)]
	atk.resolve()
	atk.columns[0][0]["power"] = GameData.unit("spear").hp # just enough to break the front unit
	def.columns[0] = [def.new_unit("spear", 1), def.new_unit("spear", 0)]
	def.columns[1] = [def.new_unit("spear", 0)]
	def.columns[2] = [def.new_unit("spear", 0)]
	def.resolve()
	log = atk.strike(0, atk.columns[0][0]["id"], def)
	check(log["kills"] == 1 and log["hero_dmg"] == 0, "the strike breaks only the front unit")
	check(def.columns[0][0]["kind"] == "hole" and def.piece_index_at(0, 1) == 1, "the unit behind stays put")
	check(def.columns[1][0]["kind"] == "unit", "nothing matches on the struck side yet")
	r = def.settle()
	check(def.piece_index_at(0, 0) == 0 and r["walls"] == 3 and r["bonus"] == 1,
		"at the struck side's turn the hole closes: its match is a cascade, +1 action")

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

	# Unit skills (GameData.SKILLS)
	var ka := BattleSide.new("K", {}, [], 30, 30, rng)
	var kd := BattleSide.new("D", {}, [], 30, 30, rng)
	var bn := form_on(ka, ["spear", "spear", "archer"]) # Spearmen, power 3
	check(bn["skill"] == "pikes", "a banner fights with its troop's skill")
	check(form_on(BattleSide.new("M", {}, [], 9, 9, rng), ["spear", "archer", "brute"])["skill"] == "",
		"militia has no skill")
	var tgt := form_on(kd, ["brute", "brute", "spear"])
	tgt["power"] = 6
	var sr := ka.strike(0, bn["id"], kd)
	check(sr["kills"] == 1 and sr["hits"][0]["cost"] == 3 and sr["hero_dmg"] == 0,
		"Pikes: 3 power breaks a charging banner of 6")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd.columns[0] = [kd._make_wall(kd.new_unit("spear", 1)), kd.new_unit("spear", 2)]
	bn = form_on(ka, ["archer", "archer", "spear"]) # power 2
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hits"].size() == 1 and sr["hits"][0]["kill"] and sr["hero_dmg"] == 1
		and kd.columns[0][0]["hp"] == 2, "Volley: Archers fly over the wall, break the unit, hit the hero")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd.columns[0] = [kd._make_wall(kd.new_unit("spear", 1))]
	kd.columns[0][0]["hp"] = 4
	bn = form_on(ka, ["brute", "brute", "spear"]) # power 5
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hits"][0]["cost"] == 2 and sr["hero_dmg"] == 3, "Smash: a wall of 4 costs a Brute banner 2")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd.columns[0] = [kd.new_unit("warden", 1), kd._make_wall(kd.new_unit("spear", 1))]
	bn = form_on(ka, ["man_at_arms", "man_at_arms", "spear"]) # power 5
	check(bn["skill"] == "poleaxe", "Men-at-arms fight with Poleaxe")
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hits"][0]["cost"] == 2 and sr["hits"][1]["cost"] == 2 and sr["hero_dmg"] == 1,
		"Poleaxe: an idle Warden (4) costs 2, the wall behind it the full 2")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	bn = form_on(ka, ["rider", "rider", "spear"]) # power 4
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hero_dmg"] == 6 and kd.hp == 24, "Pursuit: Outriders that reach the hero deal 50% more (4 -> 6)")
	var ward := form_on(kd, ["warden", "archer", "archer"]) # standard Warden, 7 growing to 13
	bn = form_on(ka, ["spear", "archer", "brute"]) # militia, power 3
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hits"][0]["dmg"] == 1 and ward["power"] == 6 and sr["hero_dmg"] == 0,
		"Brace: a charging Warden takes half (3 power deals 1)")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd.columns[0] = [kd._make_wall(kd.new_unit("spear", 1))]
	kd.columns[0][0]["hp"] = 4
	bn = form_on(ka, ["knight", "spear", "brute"]) # a Knight at 6 of 12
	sr = ka.strike(0, bn["id"], kd)
	check(sr["hits"][0]["cost"] == 2 and sr["hero_dmg"] == 4, "Lance: double damage to the first piece")
	var wode := form_on(kd, ["wodewose", "spear", "spear"]) # 8 growing to 16 over 4 turns
	wode["power"] = 3 # it took 5
	kd.tick_formations(1)
	check(wode["power"] == 7, "Regrowth: grows to 10 - 5 and heals 1/8 of 16 = 2 of the damage")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	s.columns[2] = [s._make_wall(s.new_unit("spear", 1))]
	s._drop(s.new_unit("castellan", 0), 0)
	for k in [0, 0, 1, 1]:
		s.columns[k].append(s.new_unit("spear", 0))
	s.resolve()
	check(s.columns[0][0]["kind"] == "formation" and s.columns[2][0]["hp"] == 3,
		"Fortify: when the Castellan starts charging, every wall gains 50% (2 -> 3)")
	ka = BattleSide.new("K", {}, [], 30, 30, rng)
	ka._drop(ka.new_unit("ettin", 0), 2)
	for k in [2, 2, 3, 3]:
		ka.columns[k].append(ka.new_unit("spear", 0))
	ka.resolve()
	var ettin: Dictionary = ka.columns[2][0]
	ettin["power"] = 40
	kd = BattleSide.new("D", {}, [], 100, 100, rng)
	kd.columns[1] = [kd._make_wall(kd.new_unit("spear", 1))]
	sr = ka.strike(2, ettin["id"], kd)
	check(sr["sides"].size() == 2 and sr["hero_main"] == 40 and sr["hero_dmg"] == 40 + 8 + 10
		and kd.columns[1][0]["kind"] == "hole", "Two heads: 10 down each side column (a wall soaks 2)")

	# An idle piece that is hit always falls; its toughness is only what it takes off the charge
	ka = BattleSide.new("K", {}, [], 30, 30, rng)
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd._drop(kd.new_unit("castellan", 1), 0)
	kd.columns[0].append(kd.new_unit("spear", 2))
	bn = form_on(ka, ["archer", "archer", "spear"]) # power 2
	sr = ka.strike(0, bn["id"], kd)
	check(sr["kills"] == 1 and sr["hits"].size() == 1 and kd.columns[0][0]["kind"] == "hole"
		and kd.columns[1][0]["kind"] == "hole" and kd.columns[0][1]["kind"] == "unit" and sr["hero_dmg"] == 0,
		"Archers (2) fell an idle Castellan (12) and stop there")
	kd = BattleSide.new("D", {}, [], 30, 30, rng)
	kd.columns[0] = [kd._make_wall(kd.new_unit("spear", 1))]
	kd.columns[0][0]["hp"] = 4
	bn = form_on(ka, ["spear", "spear", "archer"]) # power 3
	sr = ka.strike(0, bn["id"], kd)
	check(sr["kills"] == 0 and kd.columns[0][0]["hp"] == 1, "a wall only loses what a weaker hit deals (4 - 3)")
	kd = BattleSide.new("D", {"wall_thorns": 0.5}, [], 30, 30, rng)
	kd.columns[0] = [kd._make_wall(kd.new_unit("spear", 1))] # 2
	bn = form_on(ka, ["spear", "spear", "archer"]) # power 3
	sr = ka.strike(0, bn["id"], kd)
	check(sr["thorns"] == 1 and ka.hp == 29 and sr["hero_dmg"] == 1,
		"wall_thorns 50%: the wall took 2, so the striking hero takes 1")

	# Effect hooks: a mod key switches on an effect, and each hook fires where it should
	Effects.register("hook_log", HookLog)
	check(Effects.make("power_plus") == null and Effects.make("wall_thorns") != null,
		"plain number mods make no effect; rule mods do")
	var ha := BattleSide.new("HA", {"hook_log": 1, "power_plus": 1}, [], 30, 30, rng)
	var hd := BattleSide.new("HD", {"hook_log": 1}, ["spear", "spear"], 30, 30, rng)
	check(ha.effects.size() == 1 and ha.effects[0].key == "hook_log" and int(ha.mod("power_plus")) == 1,
		"a side gets an effect for its rule mod and keeps its numbers")
	ha.start_turn()
	var hf := form_on(ha, ["spear", "spear", "archer"]) # power 3 + 1
	for c in 3:
		hd.columns[c] = [hd.new_unit("archer", 1)]
	hd.resolve() # three walls of 2
	ha.strike(0, hf["id"], hd) # breaks the wall in column 0, 2 power reaches the hero
	hd.delete(1, 0)
	hd.call_reinforcements()
	check(ha.state["log"] == ["on_turn_start", "on_formation", "on_strike"],
		"the striker's hooks: turn start, formation, strike (%s)" % [ha.state["log"]])
	check(hd.state["log"] == ["on_wall", "on_wall", "on_wall", "on_lost", "on_struck", "on_dismiss",
		"reinforce_cost", "on_reinforce"], "the struck side's hooks: walls, lost, struck, dismiss, reinforce (%s)"
		% [hd.state["log"]])
	var hc := hd.clone()
	hc.state["log"].append("x")
	var hr := BattleSide.from_dict(hd.to_dict(), rng)
	check(hc.effects.size() == 1 and hd.state["log"].size() == 8 and hr.effects.size() == 1
		and hr.state["log"] == hd.state["log"], "clones and saves keep the effects and their own copy of the state")

	# Fusion: a new core banner right behind a charging core banner of its colour fuses into it
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	var front := form_on(s, ["spear", "spear", "spear"]) # empowered: 5, 3 turns
	s.tick_formations(1)
	s.columns[0].append_array([s.new_unit("archer", 0), s.new_unit("archer", 0)])
	s.columns[1] = [s.new_unit("brute", 0)]
	r = s.move(1, 0)
	check(r["fusions"] == 1 and s.columns[0].size() == 1 and front["power"] == 7 and front["turns"] == 2
		and front["skill"] == "pikes" and front["members"].size() == 6 and s.fusions == 1,
		"fusion: the front banner gains the new banner's power (5 + 2 Archers = 7) but keeps its timer and skill, and the rows behind it free up")
	var fev: Array = r["events"].filter(func(e): return e["type"] == "fusion")
	check(fev.size() == 1 and fev[0]["into"] == front["id"] and fev[0]["gain"] == 2 and fev[0]["from"].size() == 3,
		"fusion: the view learns which units joined which banner")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	form_on(s, ["spear", "spear", "spear"])
	s.columns[0].append_array([s.new_unit("archer", 1), s.new_unit("archer", 1)])
	s.columns[1] = [s.new_unit("brute", 1)]
	check(s.move(1, 0)["fusions"] == 0 and s.columns[0].size() == 2, "another colour doesn't fuse")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	form_on(s, ["warden", "archer", "archer"])
	s.columns[0].append_array([s.new_unit("archer", 0), s.new_unit("archer", 0)])
	s.columns[1] = [s.new_unit("brute", 0)]
	check(s.move(1, 0)["fusions"] == 0, "a core banner doesn't fuse into an elite")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	front = form_on(s, ["warden", "archer", "archer"]) # standard Warden: 7 growing to 13 over 4 turns
	s.columns[0].append_array([s.new_unit("warden", 0), s.new_unit("archer", 0)])
	s.columns[1] = [s.new_unit("archer", 0)]
	r = s.move(1, 0)
	check(r["fusions"] == 1 and s.columns[0].size() == 1 and front["full"] == 26 and front["power"] == 14
		and front["turns"] == 4, "an elite fuses into an elite: 7 growing to 13 becomes 14 growing to 26")
	s.tick_formations(2)
	check(front["power"] == 20, "and it keeps growing evenly (halfway: 20)")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	s._drop(s.new_unit("castellan", 0), 0)
	for k in [0, 0, 1, 1]:
		s.columns[k].append(s.new_unit("archer", 0))
	s.resolve()
	front = s.columns[0][0] # standard Castellan: 25 growing to 50
	s._drop(s.new_unit("castellan", 0), 0)
	for k in [0, 0, 1]:
		s.columns[k].append(s.new_unit("archer", 0))
	s.columns[2] = [s.new_unit("archer", 0)]
	r = s.move(2, 1)
	check(r["fusions"] == 1 and s.columns[0].size() == 1 and s.columns[1].size() == 1 and front["full"] == 100
		and front["power"] == 50, "a champion fuses into a champion in the same columns: 25 -> 50, growing to 100")
	s = BattleSide.new("F", {}, [], 30, 30, rng)
	for k in 5:
		s.columns[0].append(s.new_unit("spear", 0))
	s.columns[1] = [s.new_unit("spear", 0)]
	r = s.move(1, 0)
	check(r["formations"] == 2 and r["fusions"] == 1 and s.columns[0].size() == 1
		and s.columns[0][0]["power"] == 10, "six of a colour in one move: two banners that fuse at once")

	# AI forecast: every charging banner strikes in turn order (the foe first), no further actions
	var me := BattleSide.new("M", {}, [], 30, 30, rng)
	var foe := BattleSide.new("F", {}, [], 30, 30, rng)
	var D := BattleAI.discount
	var mine := form_on(me, ["brute", "brute", "brute"]) # power 8
	mine["turns"] = 1
	check(is_equal_approx(BattleAI.forecast(me, foe, {}), 8 * D),
		"forecast: my banner hits the open hero after the foe's turn")
	var theirs := form_on(foe, ["spear", "spear", "archer"]) # power 3
	theirs["turns"] = 1
	check(is_equal_approx(BattleAI.forecast(me, foe, {}), 2 * D),
		"forecast: the foe strikes first and wears down my banner in its path (Pikes: 3 x2)")
	me = BattleSide.new("M", {}, [], 30, 30, rng)
	foe = BattleSide.new("F", {}, [], 30, 30, rng)
	form_on(foe, ["knight", "spear", "brute"]) # a standard Knight: 6 growing to 12 over 3 turns
	check(is_equal_approx(BattleAI.forecast(me, foe, {}), -12 * pow(D, 4)),
		"forecast: a charging elite hits at full power on the foe's third turn")
	var bonk := form_on(me, ["brute", "brute", "brute"])
	bonk["turns"] = 1
	check(is_equal_approx(BattleAI.forecast(me, foe, {}), 0.0),
		"forecast: 8 power striking before the Knight has grown past 8 breaks it")
	bonk["power"] = 7
	check(is_equal_approx(BattleAI.forecast(me, foe, {}), -5 * pow(D, 4)),
		"forecast: 7 power takes 7 off it for good (12 - 7)")
	me = BattleSide.new("M", {}, [], 30, 30, rng)
	me.hp = 6
	me.columns[4] = [me.new_unit("spear", 0)]
	me.columns[6] = [me.new_unit("archer", 1)]
	var threat := form_on(foe, ["spear", "spear", "archer"])
	threat["turns"] = 1
	threat["power"] = 6
	check(BattleAI.forecast(me, foe, {}) <= -BattleAI.lethal, "forecast: a strike that fells the hero")
	var act := BattleAI.choose(me, foe, 1)
	check(act["type"] == "move" and act["b"] == 0,
		"with one action left, the AI moves a unit in front of a strike that would fell its hero")

	# Run map: no road joins two places of the same kind, at most 2 battles in a row, every place typed
	var rs: Node = load("res://scripts/run_state.gd").new()
	var repeats := 0
	var long_runs := 0
	var untyped := 0
	var kinds := {}
	for map_seed in 200:
		rs.rng.seed = map_seed + 1
		rs.generate_map()
		var streak := {}
		for l in rs.map.size():
			for i in rs.map[l].size():
				var t: String = rs.map[l][i]["type"]
				kinds[t] = true
				if t == "":
					untyped += 1
				var run := 0
				for p in rs.parents(l, i):
					var pt: String = rs.map[p.x][p.y]["type"]
					if pt == t and t != "battle":
						repeats += 1
					run = maxi(run, streak[p])
				streak[Vector2i(l, i)] = run + 1 if t == "battle" else 0
				if streak[Vector2i(l, i)] > rs.MAX_BATTLES:
					long_runs += 1
	rs.free()
	check(untyped == 0, "every place on the map has a kind")
	check(repeats == 0, "no road joins two places of the same kind (%d found)" % repeats)
	check(long_runs == 0, "no path has more than 2 battles in a row (%d found)" % long_runs)
	check(kinds.size() == 7, "all seven kinds of place still turn up: %s" % [kinds.keys()])

	# Saves: a battle side survives the round trip, through a slot file too, and a champion stays one piece
	var sv := BattleSide.new("S", {"power_bonus": 0.2}, ["spear", "archer"], 20, 30, rng, "rally")
	sv._drop(sv.new_unit("castellan", 1), 2)
	for k in [2, 2, 3, 3]:
		sv.columns[k].append(sv.new_unit("archer", 1))
	sv.resolve()
	sv.columns[0] = [sv.new_unit("spear", 0), sv.new_unit("shield", 2)]
	sv.meter = 5
	sv.side_turns = 4
	var back := BattleSide.from_dict(sv.to_dict(), rng)
	check(var_to_str(back.to_dict()) == var_to_str(sv.to_dict()), "a battle side survives a save round trip")
	var wide: Dictionary = back.columns[2][0]
	check(wide["kind"] == "formation" and wide.get("champion", false)
		and is_same(wide, back.columns[3][BattleSide._index_of(back.columns[3], wide["id"])]),
		"a charging champion is still one piece in both its columns")
	SaveGame.dir = "user://test_saves"
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	check(SaveGame.latest() == -1, "no saves to begin with")
	check(SaveGame.write(1, {"hero": "T"}, {"side": sv.to_dict()}), "a slot is written")
	var rd := SaveGame.read(1)
	check(not rd.is_empty() and rd["meta"]["hero"] == "T" and SaveGame.latest() == 1
		and var_to_str(BattleSide.from_dict(rd["data"]["side"], rng).to_dict()) == var_to_str(sv.to_dict()),
		"and read back from its file")
	var rs2: Node = load("res://scripts/run_state.gd").new()
	rs2.new_run("vesk", 99)
	rs2.take("whetstone")
	rs2.take("spiked_pavises")
	check(rs2.take("war_drums") == "pack" and rs2.equip.worn.size() == 2 and rs2.equip.belt == ["healing_draught"],
		"a run starts with a Healing Draught; what doesn't fit goes in the pack")
	rs2.pos = Vector2i(2, 1)
	rs2.stage = {"screen": "units", "offers": ["rider", "mystic"]}
	var rs3: Node = load("res://scripts/run_state.gd").new()
	rs3.load_dict(rs2.to_dict())
	check(var_to_str(rs3.to_dict()) == var_to_str(rs2.to_dict()) and rs3.army == rs2.army
		and rs3.rng.randi() == rs2.rng.randi(), "a run survives a save round trip, its RNG too")
	rs2.free()
	rs3.free()
	SaveGame.erase(1)
	check(SaveGame.read(1).is_empty() and SaveGame.latest() == -1, "an erased slot is empty")

	# The player's profile: a cleaned name and an id, kept in its file
	Profile.use("user://test_profile.cfg")
	Profile.erase()
	check(not Profile.has_name() and Profile.player_id() == "", "no profile to begin with")
	check(Profile.clean_name("  Ann  de Vries! ") == "Ann de Vries", "a name keeps single spaces, drops the rest")
	check(Profile.clean_name("Bartholomew the Bold") == "Bartholomew th", "a name is cut at 14 characters")
	check(Profile.clean_name("Zoë") == "Zo", "letters the pixel font can't draw are dropped")
	Profile.set_player_name("Ann")
	var pid := Profile.player_id()
	Profile.set_player_name("Ann B")
	Profile.use("user://test_profile.cfg") # forget the cache: read it from the file
	check(Profile.player_name() == "Ann B" and Profile.player_id() == pid and pid.length() == 8,
		"the name and id are kept, and renaming keeps the id")
	Profile.erase()

	# Colour-blind modes: their own team colours and hatching, the textures redrawn
	var plain := PixelArt.unit_tex("spear", 0).get_image()
	for mode in Profile.COLORBLIND_NAMES.size():
		PixelArt.set_colors(0, mode)
		check(PixelArt.hatching == (mode > 0), "hatching is on in every colour-blind mode (%d)" % mode)
		for c in 3:
			var img := PixelArt.unit_tex("spear", c).get_image()
			check(img.get_pixel(2, 3).is_equal_approx(PixelArt.team(c)), "mode %d colour %d washes its tiles" % [mode, c])
			check(PixelArt.banner_tex(c) != null and PixelArt.light(c) != PixelArt.dark(c), "mode %d banners" % mode)
		if mode > 0:
			check(PixelArt.team(0) != PixelArt.TEAM[0] or PixelArt.team(2) != PixelArt.TEAM[2], "mode %d has its own colours" % mode)
	check(PixelArt.unit_tex("spear", 0).get_image().get_pixel(1, 1) != plain.get_pixel(1, 1), "a mode change redraws the tiles")
	PixelArt.set_colors(0, 0)
	check(PixelArt.unit_tex("spear", 0).get_image().get_data() == plain.get_data(), "off gives today's tiles back")

	# Palettes: chosen while colour-blind mode is off, three colours far apart; a mode replaces them
	check(PixelArt.PALETTES.size() == Profile.PALETTE_NAMES.size() and PixelArt.PALETTES[0] == PixelArt.TEAM,
		"a name per palette, today's colours first")
	for p in PixelArt.PALETTES.size():
		PixelArt.set_colors(p, 0)
		check(not PixelArt.hatching, "palette %d has no hatching" % p)
		for c in 3:
			check(PixelArt.team(c) == PixelArt.PALETTES[p][c], "palette %d colour %d" % [p, c])
			check(PixelArt.unit_tex("spear", c).get_image().get_pixel(2, 3).is_equal_approx(PixelArt.team(c)),
				"palette %d colour %d washes its tiles" % [p, c])
			var cc: Color = PixelArt.team(c)
			var other: Color = PixelArt.team((c + 1) % 3)
			check(Vector3(cc.r - other.r, cc.g - other.g, cc.b - other.b).length() > 0.3,
				"palette %d: colours %d and %d are far apart" % [p, c, (c + 1) % 3])
		PixelArt.set_colors(p, 3)
		check(PixelArt.hatching and PixelArt.team(1) == PixelArt.COLORBLIND[3][1], "colour-blind mode overrides palette %d" % p)
	PixelArt.set_colors(0, 0)

	# Hero levels: HP jumps when the elites (3) and the champion (4) join; troops train with the hero
	check(GameData.hero_hp(1) == 20 and GameData.hero_hp(3) == 40 and GameData.hero_hp(10) == 100
		and GameData.hero_hp(1, 1.05) == 21, "hero HP by level, times the hero's scale")
	for lv in range(2, GameData.MAX_LEVEL + 1):
		check(GameData.hero_hp(lv) > GameData.hero_hp(lv - 1), "HP grows at level %d" % lv)
	check(GameData.troop_level("spear", 1) == 1 and GameData.troop_level("spear", 3) == 2
		and GameData.troop_level("spear", 10) == 5, "cores train every 2 hero levels")
	check(GameData.troop_level("warden", 3) == 1 and GameData.troop_level("warden", 5) == 2
		and GameData.troop_level("castellan", 4) == 1 and GameData.troop_level("castellan", 10) == 4,
		"elites from level 3, champions from 4")
	var RS: GDScript = load("res://scripts/run_state.gd")
	var run: Node = RS.new()
	run.new_run("ilsa", 99)
	check(run.level == 1 and run.max_hp == 21 and run.hp == 21 and run.big.is_empty(),
		"a run starts at level 1, without elites or champion")
	run.hp = 10
	var up: Dictionary = run.gain_levels(2)
	check(run.level == 3 and run.max_hp == 42 and run.hp == 31 and up["hp"] == 21, "levelling heals by what HP grew")
	check(run.big.has("warden") and not run.big.has("castellan") and up["joined"] == [["warden", 2]]
		and up["troops"] == 2, "level 3: the Wardens join and the troops train")
	run.gain_levels(1)
	check(run.big.has("castellan") and run.army.has("castellan"), "level 4: the champion joins")
	var e1: Dictionary = run.enemy_for("battle", 0)
	var e6: Dictionary = run.enemy_for("elite", 6)
	var eb: Dictionary = run.enemy_for("boss", 8)
	check(e1["level"] == 1 and e1["hp"] == 10 and not e1["army"].any(func(u): return GameData.tier(u) != "unit"),
		"the first enemy: level 1, half a hero's HP, cores only")
	check(e1["ability"] == "" and e1["mods"].is_empty()
		and GameData.armies().any(func(a): return a.name == e1["name"]), "an ordinary battle: an army with no leader")
	check(e1["army"].size() == 21 and e1["army"].size() >= GameData.SLOTS * GameData.SLOT_SIZE,
		"never fewer troops than the player starts with")
	check(GameData.enemy_heroes().any(func(h): return h.name == e6["name"] and h.ability == e6["ability"])
		and e6["ability"] != "", "an elite place: an enemy hero, with its ability")
	check(e6["level"] > e1["level"] and e6["hp"] > e1["hp"] and e6["army"].any(func(u): return GameData.is_champion(u)),
		"enemies deeper in grow, and elites there bring a champion")
	check(eb["level"] == RS.BOSS_LEVEL and eb["hp"] == GameData.hero_hp(RS.BOSS_LEVEL), "the Grey Emperor")

	# Talents: two offered at random from the hero's own pool, none taken twice; their mods count
	var known := ["wall_share", "wall_mend", "wall_thorns", "ability_cost", "bash_share", "power_heavy",
		"power_fast", "power_special", "elite_charge_minus", "wall_meter", "power_bonus", "firestorm_bolts",
		"link_bonus", "dismiss_burn", "rage", "meter_on_hurt", "tide_turns", "tide_power", "start_meter",
		"meter_gain", "reinforce_meter", "tide_ebb", "tide_actions", "tide_walls", "charge_minus_heavy"]
	for hid in GameData.hero_ids():
		var pool := GameData.talent_ids(hid)
		check(pool.size() == 8, "%s has 8 talents" % hid)
		for t in pool:
			var td := GameData.talent(t)
			check(td.name != "" and td.desc != "" and not td.mods.is_empty()
				and td.mods.keys().all(func(k): return known.has(k)), "talent %s: a name, a text and known mods" % t)
	var offers: Array = run.talent_offers()
	check(offers.size() == 2 and offers[0] != offers[1]
		and offers.all(func(t): return GameData.talent(t).hero == "ilsa"), "two of the hero's own talents")
	run.talents.append("iron_thorns")
	var seen := {}
	for i in 30:
		for t in run.talent_offers():
			seen[t] = true
	check(not seen.has("iron_thorns") and seen.size() == 7, "a talent taken isn't offered again")
	check(is_equal_approx(float(run.mods()["wall_thorns"]), 0.75), "Iron Thorns adds to Ilsa's walls that hit back")
	var saved: Dictionary = run.to_dict()
	var run2: Node = RS.new()
	run2.load_dict(saved)
	check(run2.talents == ["iron_thorns"], "talents are saved")
	saved.erase("talents")
	run2.load_dict(saved)
	check(run2.talents.is_empty(), "a save from before talents has none")
	run2.free()
	run.free()

	# Abilities: the meter they need grows with their power and the level
	check(GameData.meter_max("rally", 1) < GameData.meter_max("bash", 1)
		and GameData.meter_max("bash", 1) < GameData.meter_max("firestorm", 1), "stronger abilities cost more")
	for ab in GameData.ABILITIES:
		check(GameData.meter_max(ab, 10) > GameData.meter_max(ab, 1) * 3, "%s costs more at level 10" % ab)
	check(GameData.ability_power("firestorm", 1) == 5 and GameData.ability_power("firestorm", 10) == 25,
		"Firestorm grows with level")
	var ra := BattleSide.new("I", {}, [], 20, 20, rng, "bash")
	ra.meter = 99
	check(ra.meter == 99 and ra.can_use_ability(), "a full meter")
	ra.gain_meter(1)
	check(ra.meter == ra.meter_max(), "the meter stops at its size")
	var wa := ra._new_wall([])
	var wb := ra._new_wall([])
	wb["hp"] = 4
	ra.columns[0] = [wa]
	ra.columns[3] = [wb, ra.new_unit("spear", 0)]
	check(not BattleSide.new("I", {}, [], 20, 20, rng, "bash").ability_useful() and ra.ability_useful(),
		"Shield Bash is worth using with two walls")
	var bf := BattleSide.new("T", {}, [], 20, 20, rng)
	check(ra.bash_worth(bf) == 6.0 and ra.ability_useful(bf), "the AI bashes an open board: worth its damage to the hero")
	var bf_f := form_on(bf, ["spear", "spear", "spear"])
	var bf_p: int = bf_f["power"]
	check(ra.bash_worth(bf) == 6.0 and bf_f["power"] == bf_p and bf.hp == 20,
		"power off a charging banner counts in full, tried on copies")
	bf.columns[3] = [bf.new_unit("archer", 1)]
	check(ra.bash_worth(bf) == 2.0 and not ra.ability_useful(bf), "an idle unit knocked back to the reserve counts nothing")
	var bf_w := bf._new_wall([])
	bf_w["hp"] = 6
	bf.columns[3] = [bf_w]
	check(ra.bash_worth(bf) == 4.0 and not ra.ability_useful(bf), "strength off a wall counts half")
	bf.columns[3] = []
	bf.hp = 4
	check(ra.bash_worth(bf) == INF and ra.ability_useful(bf), "a bash that fells the hero is always worth it")
	var bash_was := BattleSide.bash_hold
	BattleSide.bash_hold = 0.0
	bf.columns[0] = [bf.new_unit("spear", 0)]
	bf.columns[3] = [bf.new_unit("spear", 0)]
	bf.hp = 20
	check(ra.ability_useful(bf), "bash hold 0: any two walls, the rule before")
	BattleSide.bash_hold = bash_was
	check(not ra.ability_useful(bf), "and the hold saves it")
	var rt := BattleSide.new("T", {}, [], 20, 20, rng)
	var rw := rt._new_wall([])
	rw["hp"] = 6
	rt.columns[3] = [rw]
	var rr := ra.use_ability(rt)
	check(ra.meter == 0, "using the ability empties the meter")
	check(rr["bolts"].size() == 2 and rt.hp == 20 - GameData.wall_hp(1) and rw["hp"] == 2,
		"Shield Bash: each wall strikes the first piece in its column, or the hero, for its strength")
	check(ra.columns[0] == [wa] and ra.columns[3][0] == wb and wb["hp"] == 4, "and the walls stand")
	var fs := BattleSide.new("V", {}, [], 20, 20, rng, "firestorm")
	var ft := BattleSide.new("T", {}, [], 20, 20, rng)
	ft.columns[0] = [ft.new_unit("spear", 0)]
	var fw := ft._new_wall([])
	fw["hp"] = 9
	ft.columns[1] = [fw]
	var fr := fs.use_ability(ft)
	check(fr["bolts"].size() == 2 and ft.hp == 20, "Firestorm falls only on columns with pieces, never the hero")
	check(ft.columns[0][0]["kind"] == "hole" and ft.columns[1][0]["hp"] == 4,
		"a burnt unit is destroyed, a wall loses 5")
	var ft2 := BattleSide.new("T", {}, [], 20, 20, rng)
	for c in 7:
		ft2.columns[c] = [ft2.new_unit("spear", 0)]
	fs.meter = fs.meter_max()
	var cols_hit := {}
	for bl in fs.use_ability(ft2)["bolts"]:
		cols_hit[bl["col"]] = true
	check(cols_hit.size() == GameData.FIRESTORM_BOLTS and not cols_hit.has(7), "5 bolts on 5 different columns")
	var td := BattleSide.new("O", {}, [], 20, 20, rng, "tide")
	td.columns[0] = [td.new_unit("archer", 0)]
	var tf := form_on(td, ["rider", "rider", "rider"])
	check(tf["turns"] == 3, "a rider banner charges for 3")
	check(not td.ability_useful(), "the AI saves Turning Tide for more than one core banner")
	var td2 := BattleSide.new("O", {}, [], 20, 20, rng, "tide")
	form_on(td2, ["rider", "rider", "rider"])
	td2.columns[4] = [td2.new_unit("archer", 1), td2.new_unit("archer", 1), td2.new_unit("archer", 1)]
	td2.resolve()
	check(not td2.ability_useful(), "a 3-turn banner is out of its reach")
	td2.columns[6] = [td2.new_unit("archer", 2), td2.new_unit("archer", 2), td2.new_unit("archer", 2)]
	td2.resolve()
	check(td2.ability_useful(), "two banners it sends in at once are worth it")
	var td3 := BattleSide.new("O", {}, [], 20, 20, rng, "tide")
	td3.columns[2] = [td3.new_unit("knight", 2), td3.new_unit("rider", 2), td3.new_unit("rider", 2)]
	td3.resolve()
	var td3f: Dictionary = td3.columns[2][0]
	td3f["turns"] = GameData.TIDE_TURNS + 1
	var td3_far := td3.ability_useful()
	td3f["turns"] = GameData.TIDE_TURNS
	check(td3f["kind"] == "formation" and td3f.has("full") and not td3_far and td3.ability_useful(),
		"so is a charging elite it sends in")
	td.use_ability(BattleSide.new("F", {}, [], 20, 20, rng))
	check(tf["turns"] == 1, "Turning Tide: 2 turns nearer")
	var bw := BattleSide.new("A", {}, [], 20, 20, rng, "bulwark", 10)
	var bwall := bw._new_wall([])
	bw.columns[0] = [bwall]
	bw.use_ability(BattleSide.new("F", {}, [], 20, 20, rng))
	check(bwall["hp"] == 10 and GameData.wall_hp(10) == 7, "Bulwark: a level-10 wall of 7 grows by half")
	var ly := BattleSide.new("M", {}, [], 20, 20, rng, "bash", 5)
	var lyf := form_on(ly, ["mystic", "mystic", "archer"])
	check(is_equal_approx(lyf["meter"], 0.125), "a Mystic banner carries an eighth of the meter")
	var lfoe := BattleSide.new("F", {}, [], 20, 20, rng)
	lyf["turns"] = 0
	var lr := ly.strike(0, lyf["id"], lfoe)
	check(ly.meter == lr["dealt"] + roundi(0.125 * ly.meter_max()), "Lore: the damage plus an eighth of the meter")
	check(ly.meter_max() == roundi(GameData.ABILITIES["bash"]["cost"] * GameData.HERO_HP[5] * 2),
		"every meter is twice its ability's cost in HP (slower all around)")

	# Talents in battle (GameData.TALENT_DATA)
	check(BattleSide.new("I", {"ability_cost": -0.33}, [], 20, 20, rng, "bash", 5).meter_max()
		== GameData.meter_max("bash", 5, -0.33) and GameData.meter_max("bash", 5, -0.33) < GameData.meter_max("bash", 5),
		"Drilled Shields: a third less meter")
	var k_mend := BattleSide.new("I", {"wall_mend": 1}, [], 20, 20, rng)
	var k_mend_off := BattleSide.new("I", {}, [], 20, 20, rng)
	for k_s in [k_mend, k_mend_off]:
		k_s.columns[0] = [k_s._new_wall([])]
		k_s.columns[0][0]["max_hp"] = 5
		k_s.columns[0][0]["hp"] = 1
		k_s.start_turn()
	check(k_mend.columns[0][0]["hp"] == 5 and k_mend_off.columns[0][0]["hp"] == 1,
		"Mending Crews: walls are mended to full strength at the turn's start")
	var k_bash := BattleSide.new("I", {"bash_share": 0.5}, [], 20, 20, rng, "bash")
	k_bash.columns[0] = [k_bash._new_wall([])]
	k_bash.columns[1] = [k_bash._new_wall([])]
	k_bash.meter = k_bash.meter_max()
	var k_bash_foe := BattleSide.new("T", {}, [], 20, 20, rng)
	k_bash.use_ability(k_bash_foe)
	check(k_bash_foe.hp == 20 - 2 * int(GameData.wall_hp(1) * 1.5), "Battering Line: Shield Bash hits half as hard again")
	var k_fire := BattleSide.new("V", {"firestorm_bolts": 1}, [], 20, 20, rng, "firestorm")
	var k_fire_foe := BattleSide.new("T", {}, [], 20, 20, rng)
	for c in BattleSide.COLS:
		k_fire_foe.columns[c] = [k_fire_foe.new_unit("spear", 0)]
	k_fire.meter = k_fire.meter_max()
	check(k_fire.use_ability(k_fire_foe)["bolts"].size() == GameData.FIRESTORM_BOLTS + 1, "Wildfire: one bolt more")
	var k_tide := BattleSide.new("O", {"tide_turns": 1, "tide_power": 0.2}, [], 20, 20, rng, "tide")
	var k_tide_f := form_on(k_tide, ["rider", "rider", "rider"])
	var k_tide_p: int = k_tide_f["power"]
	k_tide.meter = k_tide.meter_max()
	var k_tide_r := k_tide.use_ability(BattleSide.new("F", {}, [], 20, 20, rng))
	check(k_tide_r["ready"].size() == 1 and k_tide_f["power"] == int(k_tide_p * 1.2),
		"Undertow and Riptide: the 3-turn banner strikes at once, 20% harder")
	var k_ebb := BattleSide.new("O", {"tide_ebb": 1, "tide_actions": 1, "tide_walls": 0.25}, [], 20, 20, rng, "tide", 3)
	k_ebb.columns[5] = [k_ebb._new_wall([])]
	var k_ebb_wall: int = k_ebb.columns[5][0]["hp"]
	var k_ebb_foe := BattleSide.new("F", {}, [], 20, 20, rng, "", 3)
	var k_ebb_f := form_on(k_ebb_foe, ["rider", "rider", "rider"])
	k_ebb_foe.columns[2] = [k_ebb_foe.new_unit("knight", 2), k_ebb_foe.new_unit("rider", 2), k_ebb_foe.new_unit("rider", 2)]
	k_ebb_foe.resolve()
	var k_ebb_e: Dictionary = k_ebb_foe.columns[2][0]
	var k_ebb_turns: int = k_ebb_e["turns"]
	k_ebb_e["turns"] -= 2 # two turns into its charge
	k_ebb_foe.tick_formations(0)
	var k_ebb_ramp: int = BattleSide.ramp_at(k_ebb_e, k_ebb_e["turns"])
	k_ebb_e["power"] = k_ebb_ramp
	check(not BattleSide.new("O", {}, [], 20, 20, rng, "tide").ability_useful(k_ebb_foe) and k_ebb.ability_useful(k_ebb_foe),
		"with Ebb Tide the AI also uses the Tide to hold back a charging elite")
	k_ebb.meter = k_ebb.meter_max()
	var k_ebb_r := k_ebb.use_ability(k_ebb_foe)
	check(k_ebb_f["turns"] == 4 and k_ebb_e["turns"] == k_ebb_turns - 1
		and k_ebb_e["power"] == k_ebb_ramp + BattleSide.ramp_at(k_ebb_e, k_ebb_turns - 1) - BattleSide.ramp_at(k_ebb_e, k_ebb_turns - 2)
		and k_ebb_e["power"] < k_ebb_ramp, "Ebb Tide: the enemy's banners fall back a turn, an elite losing what it grew")
	check(k_ebb_r["actions"] == 1, "Slack Water: one more action")
	check(k_ebb.columns[5][0]["hp"] == k_ebb_wall + maxi(1, int(k_ebb_wall * 0.25)), "Breakwater: walls a quarter stronger")
	check(form(["rider", "rider", "archer"], {"charge_minus_heavy": 1})["turns"] == 2
		and form(["archer", "archer", "rider"], {"charge_minus_heavy": 1})["turns"] == 1
		and form(["man_at_arms", "man_at_arms", "spear"], {"charge_minus_heavy": 1})["turns"] == 3,
		"Quick Rein: heavy troops a turn faster")
	check(form(["man_at_arms", "man_at_arms", "spear"], {"power_heavy": 0.2})["power"] == 6
		and form(["man_at_arms", "man_at_arms", "spear"])["power"] == 5, "Poleaxe Drill: heavy troops +20%")
	check(form(["archer", "archer", "spear"], {"power_fast": 0.25})["power"] == 3
		and form(["spear", "spear", "archer"], {"power_fast": 0.25})["power"] == 3, "Swift Arrows: the fast troop only")
	var k_rage := BattleSide.new("V", {"rage": 0.25}, [], 4, 10, rng)
	check(form_on(k_rage, ["brute", "brute", "spear"])["power"] == 6
		and form(["brute", "brute", "spear"], {"rage": 0.25})["power"] == 5, "Berserker: +25% below half HP only")
	check(form(["knight", "rider", "archer"], {"elite_charge_minus": 1})["turns"]
		== form(["knight", "rider", "archer"])["turns"] - 1, "Warden's Oath, Knight's Vow: elites a turn faster")
	var k_wall := BattleSide.new("I", {"wall_meter": 0.05}, [], 20, 20, rng, "bash", 5)
	for c in 3:
		k_wall.columns[c] = [k_wall.new_unit("spear", 1)]
	k_wall.resolve()
	check(k_wall.columns[0][0]["kind"] == "wall" and k_wall.meter == 3 * k_wall.meter_share(0.05)
		and k_wall.meter_share(0.05) >= 1, "Stonemason's Pay: each wall raised fills the meter")
	var k_wave := BattleSide.new("O", {"reinforce_meter": 0.05}, ["spear", "archer"], 20, 20, rng, "tide", 5)
	k_wave.call_reinforcements()
	check(k_wave.meter == k_wave.meter_share(0.05) and k_wave.meter > 0, "Second Wave: a reinforce fills the meter")
	k_wave.call_reinforcements()
	check(k_wave.meter == k_wave.meter_share(0.05), "but not when no one comes")
	var k_scar := BattleSide.new("V", {"meter_on_hurt": 0.5}, [], 20, 20, rng, "firestorm", 5)
	var k_scar_a := BattleSide.new("A", {}, [], 20, 20, rng)
	var k_scar_f := form_on(k_scar_a, ["spear", "spear", "spear"])
	k_scar_f["turns"] = 0
	var k_scar_r := k_scar_a.strike(0, k_scar_f["id"], k_scar)
	check(k_scar_r["hero_dmg"] > 0 and k_scar.meter == roundi(k_scar_r["hero_dmg"] * 0.5),
		"Scars: half the damage taken fills the meter")
	var k_burn := BattleSide.new("V", {"dismiss_burn": 0.1}, [], 30, 30, rng)
	k_burn.columns[2] = [k_burn.new_unit("spear", 0)]
	var k_burn_r := k_burn.delete(2, 0)
	check(k_burn_r["burns"] == [{"col": 2, "dmg": 3}], "Burning Ranks: a dismissed unit burns for a tenth of the full HP")
	var k_burn_foe := BattleSide.new("F", {}, [], 20, 20, rng)
	k_burn_foe.columns[2] = [k_burn_foe.new_unit("spear", 0)]
	check(k_burn_foe.burn_columns(k_burn_r["burns"]).size() == 1 and k_burn_foe.columns[2][0]["kind"] == "hole"
		and k_burn_foe.burn_columns([{"col": 5, "dmg": 3}]).is_empty() and k_burn_foe.hp == 20,
		"it destroys the first enemy piece in its column, and never hits the hero")
	k_burn.columns[3] = [k_burn._new_wall([])]
	check(not k_burn.delete(3, 0).has("burns"), "a dismissed wall doesn't explode")

	# A column and a row at once (the user's game, 2026-12-09): the banner and the walls both form
	var lt := BattleSide.new("L", {}, [], 20, 20, rng)
	lt.columns[2] = [lt.new_unit("spear", 0), lt.new_unit("spear", 2)]
	lt.columns[3] = [lt.new_unit("spear", 2), lt.new_unit("archer", 1), lt.new_unit("spear", 2), lt.new_unit("spear", 2)]
	lt.columns[4] = [lt.new_unit("spear", 0), lt.new_unit("spear", 2)]
	check(lt._find_matches()["ids"].is_empty(), "no match before the dismiss")
	var lt_r := lt.delete(3, 1)
	check(lt_r["formations"] == 1 and lt_r["walls"] == 3 and lt.columns[3][0]["kind"] == "wall"
		and lt.columns[3][1]["kind"] == "formation" and lt.columns[2][0]["kind"] == "wall"
		and lt.columns[4][0]["kind"] == "wall" and lt_r["bonus"] == 2,
		"a dismiss that lines up a column and a row: the banner and three walls, each a cascade")
	check(lt.columns[3][0]["members"].is_empty() and lt.units_on_board() + lt.reserve.size() == 8,
		"the shared unit's wall holds no soldier: the troop count stays the same")
	var lt2 := BattleSide.new("L", {}, [], 20, 20, rng)
	for c in [2, 3]:
		lt2.columns[c] = [lt2.new_unit("spear", 2), lt2.new_unit("spear", 2), lt2.new_unit("spear", 2)]
	check(lt2.resolve()["walls"] == 0, "two banners side by side make no walls")

	# How to play: every lesson's moves still show what its text says (Lessons, DemoBattle)
	var lz: Array = []
	for i in Lessons.PAGES.size():
		lz.append(play_lesson(i))
		check(lz[i]["ok"], "lesson %d: every step can be made" % i)
	check(lz[0]["formations"] == 0 and lz[0]["walls"] == 0 and lz[0]["actions"] == 0, "moving troops: 3 moves, no match")
	var ranks: Array = lz[1]["made"].map(func(f): return [f["troop"], f["rank"]])
	check(ranks == [["spear", "empowered"], ["archer", "standard"], ["militia", "neutral"]],
		"banners: empowered, standard and militia: %s" % str(ranks))
	check(lz[2]["strikes"].size() == 1 and lz[2]["strikes"][0]["kills"] == 2 and lz[2]["foe"].hp == 27,
		"the charge breaks two units and hits the hero for 3")
	check(lz[3]["walls"] == 3 and lz[3]["foe_strikes"].size() == 1 and lz[3]["foe_strikes"][0]["hits"][0]["wall"]
		and lz[3]["me"].hp == 30, "walls form and stop the enemy's charge")
	check(lz[4]["bonus"] == 1 and lz[4]["formations"] == 1, "dismissing sets off a cascade: +1 action")
	check(lz[5]["strikes"].size() == 2 and lz[5]["strikes"].all(func(r): return r["power"] > 0)
		and lz[5]["made"].all(func(f): return int(f.get("link", 0)) == 2), "two linked banners strike together")
	check(lz[6]["fusions"] == 1 and lz[6]["made"][0]["power"] == 10, "fusion: 5 + 5")
	check(lz[7]["made"].size() == 2 and lz[7]["made"][0].get("elite", false) and lz[7]["made"][1].get("champion", false)
		and lz[7]["made"][0]["power"] * 2 == lz[7]["made"][0]["full"], "an elite and a champion charge, at half power")
	check(lz[8]["placed"] > 0 and lz[8]["bashed"].size() == 3 and lz[8]["bashed"].all(func(b): return b["id"] != 0),
		"reinforce, then Shield Bash: each wall strikes the enemy piece in front of it")

	# Equipment (2026-12-10): slots open by level, worn items take affinity points, gear wears out
	var eq := Equipment.new()
	check(eq.wear(Equipment.entry("whetstone"), 1) and eq.why_not("mana_shard", 1) == "No relic slot free.",
		"level 1: one relic slot")
	check(eq.why_not("tempered_blades", 1).begins_with("Needs 2 affinity"), "3 affinity points at level 1")
	check(eq.wear(Equipment.entry("spiked_pavises"), 1) and eq.points_used() == 3, "and one gear slot")
	check(eq.why_not("war_drums", 3).begins_with("Needs") and eq.why_not("iron_banner", 3) == "",
		"level 3 opens a slot for either kind, within the affinity")
	for eq_pid in ["firepot", "haste", "smoke_pot"]:
		eq.wear(Equipment.entry(eq_pid), 1)
	check(eq.belt.size() == 3 and eq.why_not("spirit_tonic", 1) == "The belt is full.", "a belt of three potions")
	check(eq.wear(Equipment.entry("war_bell"), 5) and eq.mods() == {"power_bonus": 0.15, "wall_thorns": 0.25},
		"worn relics and gear add their mods")
	var eq_items := eq.battle_items()
	check(eq_items.size() == 4 and eq_items[3]["id"] == "war_bell", "the satchel: the belt's potions, then relic powers")
	eq_items[0]["used"] = true
	check(eq.after_battle(eq_items).is_empty() and eq.belt == ["haste", "smoke_pot"]
		and int(eq.worn[1]["left"]) == GameData.GEAR_DURABILITY - 1, "a potion used is gone; gear wears")
	eq.after_battle([])
	check(eq.after_battle([]) == ["Spiked Pavises"] and eq.worn.size() == 2, "gear breaks after its battles")
	check(var_to_str(Equipment.from_dict(eq.to_dict()).to_dict()) == var_to_str(eq.to_dict()), "equipment saves")

	# Potions and relic powers in battle (BattleSide.use_item): no action, once each
	var it := BattleSide.new("I", {}, [], 10, 20, rng, "bash", 5)
	var itf := BattleSide.new("T", {}, [], 30, 30, rng)
	for iid in ["healing_draught", "firepot", "haste", "smoke_pot", "masons_lime", "spirit_tonic", "war_bell",
			"lodestone", "masons_hammer", "horn_of_recall", "hourglass"]:
		it.items.append({"id": iid, "used": false})
	check(it.use_item(0, itf)["heal"] == 5 and it.hp == 15 and not it.can_use_item(0, itf), "Healing Draught: a quarter, once")
	itf.columns[2] = [itf.new_unit("spear", 0)]
	check(it.item_targets(1, itf) == [2], "Firepot: only columns with pieces")
	var it_fire := it.use_item(1, itf, 2)
	check(itf.columns[2][0]["kind"] == "hole" and itf.hp == 30
		and it_fire["bolts"][0]["dmg"] == roundi(0.25 * GameData.hero_hp(5)), "it burns the first piece for a quarter of the level's HP")
	check(it.use_item(2, itf)["actions"] == 2, "Draught of Haste: +2 actions")
	check(not it.can_use_item(3, itf), "Smoke Pot: nothing to hold back")
	var it_ff := form_on(itf, ["spear", "spear", "spear"])
	var it_turns: int = it_ff["turns"]
	it.use_item(3, itf)
	check(it_ff["turns"] == it_turns + 1, "Smoke Pot: the enemy's banners wait a turn longer")
	var it_w1 := it._new_wall([])
	var it_w2 := it._new_wall([])
	var it_base: int = it_w1["base"]
	it_w2["hp"] = it_base * 2 - 1
	it.columns[4] = [it_w1]
	it.columns[5] = [it_w2]
	it.use_item(4, itf)
	check(it_w1["hp"] == it_base + int(it_base * 0.5) and it_w2["hp"] == it_base * 2 and it.wall_cap(it_w2) == it_base * 2,
		"Mason's Lime: walls half again, never past what two walls merge to")
	it.use_item(5, itf)
	check(it.meter == it.meter_share(0.34), "Spirit Tonic: a third of the meter")
	var it_bf := form_on(it, ["archer", "archer", "archer"])
	check(it.item_targets(6, itf) == [it_bf["id"]], "War Bell: your charging banners")
	var it_bell := it.use_item(6, itf, it_bf["id"])
	check(it_bell["ready"] == [[0, it_bf["id"]]] and not it.strike(0, it_bf["id"], itf).is_empty(),
		"it strikes now")
	it.columns[3] = [it.new_unit("spear", 0), it.new_unit("archer", 1), it.new_unit("spear", 2)]
	var it_moved: int = it.columns[3][0]["id"]
	check(it.item_targets(7, itf).has([3, 0]) and it.lodestone_to(3, 0).has(6), "Lodestone: any idle unit, not just the back one")
	it.use_item(7, itf, [3, 0, 6])
	check(it.columns[6].back()["id"] == it_moved and it.columns[3].size() == 2, "it goes to the back of another column")
	it.use_item(8, itf, 7)
	check(it.columns[7].size() == 1 and it.columns[7][0]["kind"] == "wall" and it.columns[7][0]["members"].is_empty(),
		"Mason's Hammer: a wall with no soldier at the front of the column")
	it.reserve = ["spear", "spear"]
	var it_total := it.units_on_board() + it.reserve.size()
	var it_last := it._next_id
	it.use_item(9, itf)
	var it_old := 0
	for e in it.pieces():
		if BattleSide.is_idle(e[1]) and int(e[1]["id"]) <= it_last:
			it_old += 1
	check(it_old == 0 and it.units_on_board() + it.reserve.size() == it_total and it.units_on_board() > 0,
		"Horn of Recall: the idle units go back and fresh ones come")
	check(it.use_item(10, itf)["undo"] and it.items.all(func(x): return x["used"]), "the Hourglass: the battle takes it back")
	var it_saved := BattleSide.from_dict(it.to_dict(), rng)
	check(it_saved.items == it.items and it.clone().items == it.items, "the satchel is saved and cloned")
	var it_bard := BattleSide.new("I", {"big_start": 0.25}, [], 20, 20, rng)
	it_bard.columns[2] = [it_bard.new_unit("knight", 2), it_bard.new_unit("rider", 2), it_bard.new_unit("rider", 2)]
	it_bard.resolve()
	var it_bk: Dictionary = it_bard.columns[2][0]
	check(it_bk.has("full") and it_bk["start"] == roundi(int(it_bk["full"]) * 0.75), "Barding: elites start at three quarters")
	var it_flags := BattleSide.new("I", {"first_actions": 1}, [], 20, 20, rng)
	it_flags.start_turn()
	var it_first := it_flags.actions_per_turn()
	it_flags.start_turn()
	check(it_first == 4 and it_flags.actions_per_turn() == 3, "Signal Flags: +1 action on the first turn")

	# The campaign (2026-12-10): the chapter scripts hold together, and its progress saves
	for problem in Chapters.check(0):
		check(false, "Chapter 0: %s" % problem)
	check(Chapters.check(9) == ["no chapter 9"], "a chapter that doesn't exist is reported")
	# Its drills (DrillBattle): each solution, played on the rules, takes the coach through every beat
	for did in Chapter0.DATA["drills"]:
		var dd: Dictionary = Chapter0.DATA["drills"][did]
		var dz := play_page(dd["solution"], Lessons.build(dd, 31, ["Rook", "Hadrik"]))
		check(dz["ok"] and drill_beat(dd, dz["events"]) == dd["beats"].size() - 1,
			"drill %s: its solution meets the goal (%s)" % [did, ", ".join(dz["events"])])
	var dwall: Dictionary = Chapter0.DATA["drills"]["wall"]
	check(drill_beat(dwall, play_page([["tap", "end"]], Lessons.build(dwall, 31))["events"]) == -1,
		"the wall drill starts over if his charge gets through")
	var dmarch: Dictionary = Chapter0.DATA["drills"]["march"]
	check(drill_beat(dmarch, play_page([["drag", 4, 5], ["tap", "end"]], Lessons.build(dmarch, 31))["events"]) == 0,
		"a move that makes no banner doesn't move the march drill on")
	check(Chapters._check_drill("d", {"title": "", "player": [], "enemy": [], "solution": [],
		"beats": [{"text": "x", "until": "nope"}, {"text": "y", "until": "end"}]}).size() == 3,
		"a drill's boards and beats are checked")
	check(not GameData.hero_ids().has("rook") and GameData.hero_ids(true).has("rook"),
		"Rook is the campaign's: not offered in the quick fight")
	var cg := Campaign.new()
	check(cg.current().get("kind") == "card", "Chapter 0 opens on a title card")
	cg.step = 3
	cg.gold = 30
	cg.raise_troops({"spear": 2, "knight": 9})
	cg.raise_troops({"spear": 1})
	check(cg.troop_level("spear") == 2 and cg.troop_level("knight") == GameData.MAX_UNIT_LEVEL
		and cg.troop_level("archer") == 1, "troop levels only go up, within the cap, from 1")
	var cg2 := Campaign.from_dict(cg.to_dict())
	check(cg2.to_dict() == cg.to_dict() and cg2.current() == cg.current(), "the campaign's progress saves")
	cg.step = 999
	check(cg.current().is_empty(), "past the last step there is none")
	var ce := Campaign.enemy({"name": "E", "slots": ["spear", "brute", "archer"], "per_slot": 4, "big": {"wodewose": 1},
		"level": 3, "hp_share": 0.5, "troops": {"brute": 4}})
	check(ce["army"].size() == 13 and ce["army"].count("wodewose") == 1 and ce["hp"] == GameData.hero_hp(3, 0.5)
		and ce["levels"]["brute"] == 4 and ce["levels"]["spear"] == GameData.troop_level("spear", 3)
		and ce["ability"] == "", "a campaign enemy: its army, HP share and troop levels")
	var bad: Array = Chapters._check_scene("s", {"top": ["hadrik"], "bottom": ["nobody"], "lines": [["rook", ""]]})
	check(bad.size() == 3, "a scene with a stranger, a speaker not in it and an empty line: %s" % str(bad))

	# AI vs AI full battles terminate
	var wins := [0, 0]
	var total_turns := 0
	for game in 16:
		var res := sim(game)
		wins[res[0]] += 1
		total_turns += res[1]
		check(res[1] < 300, "game %d finished" % game)
	print("AI vs AI: side0 wins %d, side1 wins %d, avg turns %.1f" % [wins[0], wins[1], total_turns / 16.0])

	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	quit(1 if failures > 0 else 0)



## The beat a drill reaches on these events (-1: it started over).
func drill_beat(d: Dictionary, events: Array) -> int:
	var b := 0
	for e in events:
		b = Lessons.next_beat(d, b, e)
		if b < 0:
			break
	return b


func play_lesson(i: int) -> Dictionary:
	return play_page(Lessons.PAGES[i]["steps"], Lessons.sides(i))


## Plays a lesson's steps (or a drill's solution) on the rules alone, as its demo does through the view (an
## end of turn: the enemy's turn, in which it only strikes, then yours). "made": the banners the steps made,
## as they stand at the end (fused ones as the front banner). "events": what a drill hears (DrillBattle).
func play_page(steps: Array, sd: Array) -> Dictionary:
	var me: BattleSide = sd[0]
	var foe: BattleSide = sd[1]
	var out := {"me": me, "foe": foe, "ok": true, "formations": 0, "walls": 0, "bonus": 0, "fusions": 0,
		"strikes": [], "foe_strikes": [], "placed": 0, "extra": 0, "bashed": [], "made": [], "actions": me.actions_per_turn(),
		"events": []}
	var ids: Array = []
	var ev: Array = out["events"]
	for st in steps:
		var r := {}
		match st[0]:
			"drag":
				out["ok"] = out["ok"] and me.can_pick(st[1]) and me.can_move(st[1], st[2]) and out["actions"] > 0
				r = me.move(st[1], st[2])
				out["actions"] -= 1
			"dismiss":
				out["ok"] = out["ok"] and me.can_delete(st[1], st[2]) and out["actions"] > 0
				r = me.delete(st[1], st[2])
				out["actions"] -= 1
			"tap":
				match st[1]:
					"reinforce":
						if me.can_reinforce():
							ev.append("reinforced")
						var before := me.reserve.size()
						out["actions"] -= me.call_reinforcements()
						out["placed"] = before - me.reserve.size()
					"ability":
						out["ok"] = out["ok"] and me.can_use_ability()
						var ar := me.use_ability(foe)
						out["extra"] = int(ar.get("actions", 0))
						out["bashed"] = ar.get("bolts", [])
					"end":
						ev.append("end")
						var ready := foe.start_turn()
						foe.settle()
						var hp := me.hp
						for rd in ready:
							out["foe_strikes"].append(foe.strike(rd[0], rd[1], me))
						if not ready.is_empty():
							ev.append("hurt" if me.hp < hp else "blocked")
						me.settle()
						ready = me.start_turn()
						hp = foe.hp
						var link := false
						for rd in ready:
							for q in me.pieces():
								link = link or (q[1]["id"] == rd[1] and int(q[1].get("link", 0)) >= 2)
						for rd in ready:
							out["strikes"].append(me.strike(rd[0], rd[1], foe))
						if foe.hp < hp:
							ev.append("struck")
							if link:
								ev.append("linked")
		if int(r.get("formations", 0)) > 0:
			ev.append("formed")
		if int(r.get("walls", 0)) > 0:
			ev.append("wall")
		if int(r.get("cascades", 0)) > 0:
			ev.append("cascade")
		if not r.is_empty() and Lessons.linked(me):
			ev.append("link")
		out["formations"] += int(r.get("formations", 0))
		out["walls"] += int(r.get("walls", 0))
		out["bonus"] += int(r.get("bonus", 0))
		out["fusions"] += int(r.get("fusions", 0))
		for e in r.get("events", []): # the banner itself, while it stands (it is the same Dictionary later)
			var id_: int = e["into"] if e["type"] == "fusion" else e["id"]
			if e["type"] == "wall" or ids.has(id_):
				continue
			ids.append(id_)
			for q in me.pieces():
				if q[1]["id"] == id_:
					out["made"].append(q[1])
	return out


## The formation that three units (front to back, same colour) make.
func form(units: Array, mods: Dictionary = {}, slots: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var s := BattleSide.new("F", mods, [], 10, 10, rng)
	s.slots = slots
	for u in units:
		s.columns[0].append(s.new_unit(u, 0))
	s.resolve()
	return s.columns[0][0]


func sim(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	seed(seed_value)
	var h := GameData.hero(GameData.hero_ids()[seed_value % 3])
	var army: Array = GameData.army_list(h.slots, h.big)
	var e: HeroDef = GameData.enemy_heroes()[seed_value % 3]
	var earmy: Array = GameData.army_list(e.slots, {})
	earmy.append_array([e.elite, e.elite, e.champion])
	var sides := [BattleSide.new("P", h.mods, army, 30, 30, rng, h.ability),
		BattleSide.new("E", e.mods, earmy, 30, 30, rng, e.ability)]
	sides[0].slots = GameData.slot_counts(h.slots)
	for s in sides:
		s.reinforce()
	var turn := 0
	for t in 300:
		var me: BattleSide = sides[turn]
		var foe: BattleSide = sides[1 - turn]
		var ready := me.start_turn()
		var cascades: int = me.settle()["bonus"] # the holes the foe left close
		for rd in ready:
			if foe.hp <= 0 or me.hp <= 0:
				break
			cascades += int(me.strike(rd[0], rd[1], foe).get("bonus", 0))
		if not (board_ok(me) and board_ok(foe)):
			check(false, "boards stay consistent after strikes (game %d, side-turn %d)" % [seed_value, t])
			return [turn, t]
		if foe.hp <= 0 or me.hp <= 0: # a striker can fall to walls that hit back
			return [turn if foe.hp <= 0 else 1 - turn, t]
		var actions := me.actions_per_turn() + cascades
		var guard := 0
		var ended := false
		while actions > 0 and not ended and guard < 40:
			guard += 1
			var a := BattleAI.choose(me, foe, actions)
			match a["type"]:
				"move":
					actions -= 1
					actions += me.move(a["a"], a["b"])["bonus"]
				"delete":
					actions -= 1
					actions += me.delete(a["c"], a["i"])["bonus"]
				"reinforce":
					actions -= me.call_reinforcements()
				"ability":
					var res := me.use_ability(foe)
					actions += int(res.get("actions", 0))
					for rd in res.get("ready", []):
						if foe.hp <= 0 or me.hp <= 0:
							break
						actions += int(me.strike(rd[0], rd[1], foe).get("bonus", 0))
				_:
					ended = true
			if not (board_ok(me) and board_ok(foe)):
				check(false, "boards stay consistent (game %d, side-turn %d)" % [seed_value, t])
				return [turn, t]
			if foe.hp <= 0 or me.hp <= 0:
				return [turn if foe.hp <= 0 else 1 - turn, t]
		check(guard < 40, "AI turn terminates")
		turn = 1 - turn
	return [0, 999]


## A champion of colour 0 at columns 0-1 with these units behind it (2 behind the left half, then the
## right half); returns the piece at its place afterwards.
func champ(id: String, units: Array) -> Dictionary:
	var s := BattleSide.new("F", {}, [], 10, 10, RandomNumberGenerator.new())
	s._drop(s.new_unit(id, 0), 0)
	for i in units.size():
		s.columns[0 if i < 2 else 1].append(s.new_unit(units[i], 0))
	s.resolve()
	return s.columns[0][0]


## Every piece has a row, wide pieces are one Dictionary at the same rows in both their columns, and no
## column overflows.
func board_ok(s: BattleSide) -> bool:
	var rw := s.rows()
	for c in BattleSide.COLS:
		if rw[c].size() != s.columns[c].size():
			return false
		for i in s.columns[c].size():
			var p: Dictionary = s.columns[c][i]
			if not BattleSide.is_wide(p):
				continue
			var o: int = p["col"] + 1 if c == p["col"] else p["col"]
			if c != p["col"] and c != p["col"] + 1:
				return false
			var j := BattleSide._index_of(s.columns[o], p["id"])
			if j < 0 or not is_same(s.columns[o][j], p) or rw[o][j] != rw[c][i]:
				return false
	for h in s.heights():
		if h > BattleSide.ROWS:
			return false
	return true


## form() on a given side (its levels and mods): what stands in front of column 0 afterwards.
## A test effect that logs every hook it gets in side.state["log"].
class HookLog extends Effect:
	func hooks() -> Array:
		return ["on_turn_start", "reinforce_cost", "on_reinforce", "on_formation", "on_wall", "on_strike",
			"on_struck", "on_lost", "on_dismiss"]

	func _log(side, h: String) -> void:
		if not side.state.has("log"):
			side.state["log"] = []
		side.state["log"].append(h)

	func on_turn_start(side) -> void: _log(side, "on_turn_start")
	func reinforce_cost(side, cost: int) -> int:
		_log(side, "reinforce_cost")
		return cost
	func on_reinforce(side, _cost: int) -> void: _log(side, "on_reinforce")
	func on_formation(side, _f: Dictionary) -> void: _log(side, "on_formation")
	func on_wall(side, _w: Dictionary) -> void: _log(side, "on_wall")
	func on_strike(side, _foe, _r: Dictionary) -> void: _log(side, "on_strike")
	func on_struck(side, _attacker, _r: Dictionary) -> void: _log(side, "on_struck")
	func on_lost(side, _p: Dictionary) -> void: _log(side, "on_lost")
	func on_dismiss(side, _p: Dictionary) -> void: _log(side, "on_dismiss")


func form_on(s: BattleSide, units: Array) -> Dictionary:
	s.columns[0] = []
	for u in units:
		s.columns[0].append(s.new_unit(u, 0))
	s.resolve()
	return s.columns[0][0]
