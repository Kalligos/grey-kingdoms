extends SceneTree
## AI-vs-AI battles under each rule variant, for balancing. The same seeds are used for every config,
## cycling through all 9 player-hero / enemy-hero pairings. Both sides have HP hit points (or the
## third argument; "L" gives each side the hero HP of its level, GameData.hero_hp).
##   godot --headless --path . -s tests/sim/run_sims.gd -- [battles per config] [config keys, e.g. A,D] [hero HP]
##     [AI settings, e.g. discount=0.97,weight=1.5; from=90 starts at seed 90 (keep it a multiple of 9);
##     tidehold=N / bashhold=N: when the AI uses Turning Tide / Shield Bash (BattleSide.tide_hold, bash_hold);
##     hero=ilsa plays only the seeds where the player heroes' side is that hero (a third of them);
##     lv=5 plays every config at that hero level as the quick fight has it: troops trained with the hero,
##     elites from level 3 and the champion from 4 (GameData.troop_level)]
## The default is 9 battles per config, all configs. B almost never forms anything, so its battles
## run to the 300 side-turn cap and are slow. See rule_variants.gd for what the options mean.

## [key, label, rule, extra mods for both sides, variant fields, army options]
## Army options: "elites" / "champions" = how many of its signature elite / champion each side brings;
## "hero_level" (wall strength), "core_level" / "elite_level" / "champ_level" (troop stats), all 1 if missing
## (default: as in GameData, 2 and 1); "ai": which AI each side uses, "plan" (BattleAI, the game's) or
## "greedy" (greedy_ai.gd, the one-action AI it replaced), [player heroes' side, enemy side]; "hero_mods":
## {hero id: mods} replaces that hero's passive; "hero_slots" ({hero id: [3 troop ids]}) and "hero_ability"
## ({hero id: ability}) replace its core slots and ability; "hero_slot_counts" ({hero id: {troop: slots}})
## overrides what its empowered bonus counts. Every core slot gives GameData.SLOT_SIZE units,
## for the enemies too. "no_enemy_ability": the enemy heroes' side has none. "add_mods" ({hero id: mods})
## adds to that hero's passive. Every talent is a config too: "T_" + its id (T_masonry) adds its mods
## and plays only its hero's battles; compare it with D at the same lv= and hero=.
const CONFIGS := [
	["A", "A  colour only, sum of members (the rule before D)", "A", {}, {}],
	["B", "B  colour + type", "B", {}, {}],
	["C", "C  colour only, pure +25%", "C", {}, {}],
	["D", "D  game rules", "D", {}, {}],
	["EMP25", "D  empowered +25% more", "D", {"empowered_bonus": 0.25}, {}],
	["P75", "D  power x0.75", "D", {}, {"power_scale": 0.75}],
	["NOLINK", "D  no link bonus", "D", {"link_bonus": -0.25}, {}], # cancels GameData.LINK_BONUS
	["REST", "D  troops that struck rest 2 turns", "D", {}, {"rest_turns": 2}],
	["NOELITE", "D  no elites", "D", {}, {}, {"elites": 0}],
	["ELITE4", "D  4 elites a side", "D", {}, {}, {"elites": 4}],
	["NOCHAMP", "D  no champions", "D", {}, {}, {"champions": 0}],
	["CHFAM", "D  champions charge only with 4 of their family", "D", {}, {"champ_family": true}],
	["CHAMP2", "D  2 champions a side", "D", {}, {}, {"champions": 2}],
	["CHHP2", "D  champions have toughness 2 while they wait", "D", {}, {"champ_hp": 2}],
	["NOSKILL", "D  no unit skills", "D", {}, {"skills": false}],
	["FDBL", "D  fusion doubles the front banner", "D", {}, {"fusion": "double"}],
	["NOFUSE", "D  no fusion", "D", {}, {"fusion": "none"}],
	["BRUTE4", "D  Brutes ATK 4", "D", {}, {"atk_plus": {"brute": -1}}],
	["MAA4", "D  Men-at-arms ATK 4", "D", {}, {"atk_plus": {"man_at_arms": -1}}],
	# AI against AI: the player heroes' side wins about 2/3 with equal AIs, so play both seatings.
	["VS", "D  two-action AI (player heroes' side) vs the greedy one", "D", {}, {}, {"ai": ["plan", "greedy"]}],
	["SV", "D  greedy AI (player heroes' side) vs the two-action one", "D", {}, {}, {"ai": ["greedy", "plan"]}],
	["GG", "D  greedy AI on both sides", "D", {}, {}, {"ai": ["greedy", "greedy"]}],
	# Level checkpoints (campaign draft: elites join when cores are level 2-3, champions at 3-4). Pass
	# the hero HP to test as the third argument.
	["L1", "hero level 1: cores 1, no elites or champions", "D", {}, {},
		{"hero_level": 1, "core_level": 1, "elites": 0, "champions": 0}],
	["L3", "hero level 3: cores 2, elites 1, no champions", "D", {}, {},
		{"hero_level": 3, "core_level": 2, "elite_level": 1, "champions": 0}],
	["L5", "hero level 5: cores 3, elites 2, champions 1", "D", {}, {},
		{"hero_level": 5, "core_level": 3, "elite_level": 2, "champ_level": 1}],
	["L10", "hero level 10: cores 5, elites 5, champions 4", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4}],
	["L3E", "hero level 3, elites at 2/3 ATK", "D", {}, {"elite_scale": 0.67},
		{"hero_level": 3, "core_level": 2, "elite_level": 1, "champions": 0}],
	["L5E", "hero level 5, elites at 2/3 ATK", "D", {}, {"elite_scale": 0.67},
		{"hero_level": 5, "core_level": 3, "elite_level": 2, "champ_level": 1}],
	["L10E", "hero level 10, elites at 2/3 ATK", "D", {}, {"elite_scale": 0.67},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4}],
	# Ilsa's passive (walls +1 until 2026-12-05). Run with hero=ilsa; at level 1, walls +50% built the same walls.
	["IL0", "Ilsa: no passive", "D", {}, {}, {"hero_mods": {"ilsa": {}}}],
	["IL100", "Ilsa: walls +100%", "D", {}, {}, {"hero_mods": {"ilsa": {"wall_share": 1.0}}}],
	["ILM3", "Ilsa: walls +50%, merge up to triple", "D", {}, {},
		{"hero_mods": {"ilsa": {"wall_share": 0.5, "wall_merge": 1}}}],
	["ILPWR", "Ilsa: +25% power instead (Vesk's passive)", "D", {}, {},
		{"hero_mods": {"ilsa": {"power_bonus": 0.25}}}],
	["L10IL0", "hero level 10, Ilsa: no passive", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4, "hero_mods": {"ilsa": {}}}],
	["L10IL50", "hero level 10, Ilsa: walls +50%", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4,
		"hero_mods": {"ilsa": {"wall_share": 0.5}}}],
	["L10IL100", "hero level 10, Ilsa: walls +100%", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4,
		"hero_mods": {"ilsa": {"wall_share": 1.0}}}],
	["L10ILM3", "hero level 10, Ilsa: walls +50%, merge up to triple", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4,
		"hero_mods": {"ilsa": {"wall_share": 0.5, "wall_merge": 1}}}],
	# Walls that hit back (wall_thorns) and a weaker Vesk (2026-12-05). Run with hero=ilsa / hero=vesk.
	["ILT50", "Ilsa: walls hit back for 50% of what they take", "D", {}, {},
		{"hero_mods": {"ilsa": {"wall_thorns": 0.5}}}],
	["ILT100", "Ilsa: walls hit back for 100% of what they take", "D", {}, {},
		{"hero_mods": {"ilsa": {"wall_thorns": 1.0}}}],
	["ILT50W50", "Ilsa: walls +50% that hit back for 50%", "D", {}, {},
		{"hero_mods": {"ilsa": {"wall_share": 0.5, "wall_thorns": 0.5}}}],
	["VESK15", "Vesk: +15% power", "D", {}, {},
		{"hero_mods": {"vesk": {"power_bonus": 0.15}}}],
	["L10ILT50", "hero level 10, Ilsa: walls hit back for 50%", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4,
		"hero_mods": {"ilsa": {"wall_thorns": 0.5}}}],
	["L10ILT100", "hero level 10, Ilsa: walls hit back for 100%", "D", {}, {},
		{"hero_level": 10, "core_level": 5, "elite_level": 5, "champ_level": 4,
		"hero_mods": {"ilsa": {"wall_thorns": 1.0}}}],
	# Oro (2026-12-05): what each part of his kit is worth. Run with hero=oro.
	["OR0", "Oro: no passive", "D", {}, {}, {"hero_mods": {"oro": {}}}],
	["ORMET", "Oro: a tenth of the meter per strike only", "D", {}, {}, {"hero_mods": {"oro": {"meter_gain": 0.1}}}],
	["ORFREE", "Oro: free reinforce only", "D", {}, {}, {"hero_mods": {"oro": {"free_reinforce": 1}}}],
	["ORRALLY", "Oro: Rally instead of Turning Tide", "D", {}, {}, {"hero_ability": {"oro": "rally"}}],
	["ORFR2", "Oro: free reinforce once every 2 turns", "D", {}, {},
		{"hero_mods": {"oro": {"free_reinforce": 2, "meter_gain": 0.1}}}],
	["ORFR3", "Oro: free reinforce once every 3 turns", "D", {}, {},
		{"hero_mods": {"oro": {"free_reinforce": 3, "meter_gain": 0.1}}}],
	["ORFR1M", "Oro: free reinforce every turn, a tenth of the meter per strike", "D", {}, {},
		{"hero_mods": {"oro": {"free_reinforce": 1, "meter_gain": 0.1}}}],
	["ORMG2", "Oro: free reinforce every other turn, a fifth of the meter per strike", "D", {}, {},
		{"hero_mods": {"oro": {"free_reinforce": 2, "meter_gain": 0.2}}}],
	# The same troop in 2 or 3 core slots (its empowered bonus halves, or is off). Run with hero=oro.
	["ORAA", "Oro: Archers in 2 slots (and Mystics)", "D", {}, {},
		{"hero_slots": {"oro": ["archer", "archer", "mystic"]}}],
	["ORAAA", "Oro: Archers in all 3 slots", "D", {}, {}, {"hero_slots": {"oro": ["archer", "archer", "archer"]}}],
	["ORRRR", "Oro: Outriders in all 3 slots", "D", {}, {}, {"hero_slots": {"oro": ["rider", "rider", "rider"]}}],
	["ORMM", "Oro: Mystics in 2 slots (and Archers)", "D", {}, {}, {"hero_slots": {"oro": ["archer", "mystic", "mystic"]}}],
	["ORRM", "Oro: Outriders in 2 slots (and Mystics)", "D", {}, {}, {"hero_slots": {"oro": ["rider", "rider", "mystic"]}}],
	["ORAA0", "Oro: Archers in 2 slots, never empowered", "D", {}, {},
		{"hero_slots": {"oro": ["archer", "archer", "mystic"]}, "hero_slot_counts": {"oro": {"archer": 3, "mystic": 1}}}],
	["VBB", "Vesk: Brutes in 2 slots (and Archers)", "D", {}, {}, {"hero_slots": {"vesk": ["brute", "brute", "archer"]}}],
	["VAAA", "Vesk: Archers in all 3 slots", "D", {}, {}, {"hero_slots": {"vesk": ["archer", "archer", "archer"]}}],
	["IAAA", "Ilsa: Archers in all 3 slots", "D", {}, {}, {"hero_slots": {"ilsa": ["archer", "archer", "archer"]}}],
	["ISS", "Ilsa: Shieldbearers in 2 slots (and Archers)", "D", {}, {}, {"hero_slots": {"ilsa": ["shield", "shield", "archer"]}}],
	# Abilities (2026-12-07): what each is worth, against the same battles without it. Run with lv=N.
	["NOAB", "player heroes without their ability", "D", {}, {},
		{"hero_ability": {"ilsa": "", "vesk": "", "oro": ""}}],
	["NOABE", "enemy heroes without their ability", "D", {}, {}, {"no_enemy_ability": true}],
	["NOAB2", "no abilities on either side", "D", {}, {},
		{"hero_ability": {"ilsa": "", "vesk": "", "oro": ""}, "no_enemy_ability": true}],
	# Every player hero with the same ability, to compare the abilities on equal terms (against NOAB).
	["AB_BASH", "every player hero with Shield Bash", "D", {}, {},
		{"hero_ability": {"ilsa": "bash", "vesk": "bash", "oro": "bash"}}],
	["AB_FIRE", "every player hero with Firestorm", "D", {}, {},
		{"hero_ability": {"ilsa": "firestorm", "vesk": "firestorm", "oro": "firestorm"}}],
	["AB_TIDE", "every player hero with Turning Tide", "D", {}, {},
		{"hero_ability": {"ilsa": "tide", "vesk": "tide", "oro": "tide"}}],
	["AB_RALLY", "every player hero with Rally", "D", {}, {},
		{"hero_ability": {"ilsa": "rally", "vesk": "rally", "oro": "rally"}}],
	["AB_BULW", "every player hero with Bulwark", "D", {}, {},
		{"hero_ability": {"ilsa": "bulwark", "vesk": "bulwark", "oro": "bulwark"}}],
	["AB_FBRAND", "every player hero with Firebrand", "D", {}, {},
		{"hero_ability": {"ilsa": "firebrand", "vesk": "firebrand", "oro": "firebrand"}}],
]
const CAP := 300
const HP := 30

var Side: GDScript
var Greedy: GDScript
var hp := HP
var hp_by_level := false
var force_level := 0 ## lv=N


func _init() -> void:
	Side = load(get_script().resource_path.get_base_dir() + "/rule_variants.gd")
	Greedy = load(get_script().resource_path.get_base_dir() + "/greedy_ai.gd")
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 9
	var only: String = args[1] if args.size() > 1 else ""
	hp = int(args[2]) if args.size() > 2 else HP
	hp_by_level = args.size() > 2 and args[2] == "L"
	var first := 0
	var only_hero := -1 # hero=ilsa: only the battles where the player heroes' side is that hero
	if args.size() > 3: # BattleAI settings, e.g. discount=0.97,weight=1.5,beam=6,lethal=60
		for kv in args[3].split(","):
			var p := kv.split("=")
			match p[0]:
				"beam": BattleAI.beam = int(p[1])
				"weight": BattleAI.forecast_weight = float(p[1])
				"discount": BattleAI.discount = float(p[1])
				"lethal": BattleAI.lethal = float(p[1])
				"from": first = int(p[1])
				"hero": only_hero = GameData.hero_ids().find(p[1])
				"lv": force_level = int(p[1])
				"tidehold": BattleSide.tide_hold = int(p[1])
				"bashhold": BattleSide.bash_hold = float(p[1])
	print("%d battles per rule, %s HP per side, AI beam %d, weight %.2f, discount %.2f, lethal %.0f, tide hold %d, bash hold %.1f%s" % [
		n, "level" if hp_by_level else str(hp), BattleAI.beam, BattleAI.forecast_weight, BattleAI.discount,
		BattleAI.lethal, BattleSide.tide_hold, BattleSide.bash_hold, (", hero level %d" % force_level) if force_level > 0 else ""])
	var configs: Array = CONFIGS.duplicate()
	for hid in GameData.hero_ids():
		for tid in GameData.talent_ids(hid):
			var td := GameData.talent(tid)
			configs.append(["T_" + tid, "%s: %s (talent: %s)" % [GameData.hero(hid).name, td.name, td.desc], "D", {}, {},
				{"add_mods": {hid: td.mods}, "only_hero": hid}])
	for cfg in configs:
		if only != "" and not only.split(",").has(cfg[0]):
			continue
		var cfg_hero := only_hero
		if cfg.size() > 5 and cfg[5].has("only_hero"):
			cfg_hero = GameData.hero_ids().find(cfg[5]["only_hero"])
		var t0 := Time.get_ticks_msec()
		var st := {"battles": 0, "wins0": 0, "margin": 0.0, "margin2": 0.0, "turns": 0, "capped": 0, "side_turns": 0, "dead": 0,
			"forms": 0, "power": 0, "walls": 0, "combos": 0, "strikes": 0, "hero_dmg": 0, "hero_hits": 0,
			"linked": 0, "settle": 0, "elites": 0, "elite_emp": 0, "champs": 0, "champ_emp": 0, "champ_idle": 0,
			"champ_power": 0, "elite_broken": 0, "champ_broken": 0,
			"elite_strikes": 0, "elite_hero": 0, "champ_strikes": 0, "champ_hero": 0, "half_hits": 0,
			"repeat": 0, "last": ["", ""], "fusions": 0, "hero_w": {}, "hero_n": {}, "abilities": [0, 0],
			"charge": {}, "rank": {}, "troop": {}}
		for g in range(first, first + n):
			if cfg_hero >= 0 and g % 3 != cfg_hero:
				continue
			_battle(g, cfg, st)
		_report(cfg[1], st, Time.get_ticks_msec() - t0)
	quit()


func _battle(seed_value: int, cfg: Array, st: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	seed(seed_value)
	var opts: Dictionary = cfg[5] if cfg.size() > 5 else {}
	if force_level > 0:
		opts = opts.duplicate()
		opts.merge({"hero_level": force_level, "core_level": GameData.troop_level("spear", force_level),
			"elite_level": GameData.troop_level("warden", force_level),
			"champ_level": GameData.troop_level("castellan", force_level),
			"elites": 2 if force_level >= GameData.ELITE_LEVEL else 0,
			"champions": 1 if force_level >= GameData.CHAMPION_LEVEL else 0}, true)
	var ais: Array = opts.get("ai", ["plan", "plan"])
	var hkey: String = GameData.hero_ids()[seed_value % 3]
	var h := GameData.hero(hkey)
	var hslots: Array = (opts.get("hero_slots", {}) as Dictionary).get(hkey, h.slots)
	var hability: String = (opts.get("hero_ability", {}) as Dictionary).get(hkey, h.ability)
	var hbig: Dictionary = h.big.duplicate()
	for uid in hbig:
		if GameData.is_champion(uid):
			hbig[uid] = opts.get("champions", hbig[uid])
		if GameData.is_elite(uid):
			hbig[uid] = opts.get("elites", hbig[uid])
	var army: Array = GameData.army_list(hslots, hbig)
	var e: HeroDef = GameData.enemy_heroes()[(seed_value / 3) % 3]
	var earmy: Array = GameData.army_list(e.slots, {})
	for i in opts.get("champions", 1):
		earmy.append(e.champion)
	for i in opts.get("elites", 2):
		earmy.append(e.elite)
	var hmods: Dictionary = (opts.get("hero_mods", {}) as Dictionary).get(hkey, h.mods).duplicate()
	var add: Dictionary = (opts.get("add_mods", {}) as Dictionary).get(hkey, {})
	for k in add:
		hmods[k] = hmods.get(k, 0) + add[k]
	hmods.merge(cfg[3])
	var emods: Dictionary = e.mods.duplicate()
	emods.merge(cfg[3])
	var lvl: int = opts.get("hero_level", 1)
	var php := GameData.hero_hp(lvl, h.hp_scale) if hp_by_level else hp
	var ehp := GameData.hero_hp(lvl) if hp_by_level else hp
	var sides := [Side.new("P", hmods, army, php, php, rng, hability, lvl),
		Side.new("E", emods, earmy, ehp, ehp, rng, "" if opts.get("no_enemy_ability", false) else e.ability, lvl)]
	sides[0].slots = (opts.get("hero_slot_counts", {}) as Dictionary).get(hkey, GameData.slot_counts(hslots))
	for s in sides:
		s.rule = cfg[2]
		s.levels = _levels(opts)
		for field in cfg[4]:
			s.set(field, cfg[4][field])
	for s in sides:
		s.reinforce()
	st["last"] = ["", ""]
	var seen := [{}, {}]
	var made := [0, 0]
	_scan(sides, seen, st, made)
	var turn := 0
	for t in CAP:
		var me: BattleSide = sides[turn]
		var foe: BattleSide = sides[1 - turn]
		st["side_turns"] += 1
		made = [0, 0]
		var ready: Array = me.start_turn()
		var settled: Dictionary = me.settle() # the holes the foe left close
		for pc in me.pieces():
			if pc[1]["kind"] == "champion":
				st["champ_idle"] += 1
		var cascades: int = settled["bonus"]
		st["combos"] += cascades
		st["settle"] += cascades
		for rd in ready:
			if foe.hp <= 0 or me.hp <= 0:
				break
			cascades += _strike(me, foe, rd, st)
		_scan(sides, seen, st, made)
		if foe.hp <= 0 or me.hp <= 0: # a striker can fall to walls that hit back
			_finish(st, turn if foe.hp <= 0 else 1 - turn, t, sides, h.name)
			return
		var actions: int = me.actions_per_turn() + cascades
		var guard := 0
		var ended := false
		while actions > 0 and not ended and guard < 40:
			guard += 1
			var a: Dictionary = Greedy.choose(me, foe) if ais[turn] == "greedy" else BattleAI.choose(me, foe, actions)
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
					foe.burn_columns(r.get("burns", []))
				"reinforce":
					actions -= me.call_reinforcements()
				"ability":
					st["abilities"][turn] += 1
					var res: Dictionary = me.use_ability(foe)
					actions += int(res.get("actions", 0))
					for rd in res.get("ready", []):
						if foe.hp <= 0 or me.hp <= 0:
							break
						actions += _strike(me, foe, rd, st)
				_:
					ended = true
			_scan(sides, seen, st, made)
			if foe.hp <= 0 or me.hp <= 0:
				_finish(st, turn if foe.hp <= 0 else 1 - turn, t, sides, h.name)
				return
		if made[turn] == 0:
			st["dead"] += 1
		turn = 1 - turn
	st["capped"] += 1
	_tally(st, -1, sides, h.name)
	st["battles"] += 1
	st["turns"] += CAP
	var desc: Array = []
	for s in sides:
		var n := {"unit": 0, "elite": 0, "champion": 0, "wall": 0, "formation": 0, "in walls": 0}
		for pc in s.pieces():
			var p: Dictionary = pc[1]
			n[p["kind"]] += 1
			if p["kind"] == "wall":
				n["in walls"] += p["members"].size()
		desc.append("%s hp %d: %d units, %d elites, %d champions, %d walls (%d units in them), %d formations, reserve %d" % [
			s.name, s.hp, n["unit"], n["elite"], n["champion"], n["wall"], n["in walls"], n["formation"],
			s.reserve.size()])
	print("  stalled (seed %d): %s | %s" % [seed_value, desc[0], desc[1]])
	for s in sides:
		print(_board_text(s))


## A side's board, front row first: unit glyph + colour (S0), elite E, champion C (both halves), wall
## W + HP, formation F + turns, hole __, empty ..
func _board_text(s: BattleSide) -> String:
	var g := s._grid()
	var lines: Array = []
	for r in BattleSide.ROWS:
		var cells: Array = []
		for c in BattleSide.COLS:
			var p = g[c][r]
			if p == null:
				cells.append("..")
				continue
			match p["kind"]:
				"unit": cells.append("%s%d" % [GameData.unit(p["unit"]).glyph, p["color"]])
				"elite": cells.append("E%d" % p["color"])
				"champion": cells.append("C%d" % p["color"])
				"wall": cells.append("W%d" % p["hp"])
				_: cells.append("F%d" % p["turns"])
		lines.append("    " + " ".join(cells))
	return "  %s:\n%s" % [s.name, "\n".join(lines)]


## Returns the bonus actions from cascades on the striker's side.
func _strike(me: BattleSide, foe: BattleSide, rd: Array, st: Dictionary) -> int:
	var tier := ""
	for p in me.columns[rd[0]]:
		if p["id"] == rd[1]:
			if int(p.get("link", 0)) >= 2:
				st["linked"] += 1
			tier = "champ" if p.get("champion", false) else ("elite" if p.get("elite", false) else "")
	var big := {} # the foe's charging elites and champions, to count those broken before they strike
	for pc in foe.pieces():
		if pc[1]["kind"] == "formation" and pc[1].has("full"):
			big[pc[1]["id"]] = "champ" if pc[1].get("champion", false) else "elite"
	var res: Dictionary = me.strike(rd[0], rd[1], foe)
	if res.is_empty():
		return 0
	var met: Array = res["hits"].duplicate()
	for sd in res.get("sides", []):
		met.append_array(sd["hits"])
	for h in met:
		if h["kill"] and big.has(h["id"]):
			st[big[h["id"]] + "_broken"] += 1
	if tier != "":
		st[tier + "_strikes"] += 1
		st[tier + "_hero"] += res["hero_dmg"]
	if res["hero_dmg"] * 2 >= foe.max_hp:
		st["half_hits"] += 1
	st["strikes"] += 1
	st["hero_dmg"] += res["hero_dmg"]
	if res["hero_dmg"] > 0:
		st["hero_hits"] += 1
	st["combos"] += res["bonus"]
	return res["bonus"]


## Count each new formation and wall once, when it first appears on either board.
func _scan(sides: Array, seen: Array, st: Dictionary, made: Array) -> void:
	for s in 2:
		for col in sides[s].columns:
			for i in col.size():
				var p: Dictionary = col[i]
				var key := "%s%d" % [p["kind"], p["id"]]
				if BattleSide.is_idle(p) or p["kind"] == "hole" or seen[s].has(key):
					continue
				seen[s][key] = true
				if p["kind"] == "wall":
					st["walls"] += 1
					continue
				made[s] += 1
				st["forms"] += 1
				if p.get("champion", false):
					st["champs"] += 1
					st["champ_power"] += p.get("full", p["power"])
					if p["rank"] == "empowered":
						st["champ_emp"] += 1
				if p.get("elite", false):
					st["elites"] += 1
					if p["rank"] == "empowered":
						st["elite_emp"] += 1
				st["power"] += p.get("full", p["power"])
				_inc(st["charge"], p["turns"])
				_inc(st["rank"], p["rank"])
				_inc(st["troop"], p["troop"])
				if p["troop"] == st["last"][s]:
					st["repeat"] += 1
				st["last"][s] = p["troop"]


## Troop levels for every troop id from the army options.
func _levels(opts: Dictionary) -> Dictionary:
	var lv := {}
	for id in GameData.unit_ids():
		lv[id] = opts.get("core_level", 1)
	for id in GameData.unit_ids("elite"):
		lv[id] = opts.get("elite_level", 1)
	for id in GameData.unit_ids("champion"):
		lv[id] = opts.get("champ_level", 1)
	return lv


func _inc(d: Dictionary, k: Variant) -> void:
	d[k] = d.get(k, 0) + 1


func _finish(st: Dictionary, winner: int, t: int, sides: Array, hero: String) -> void:
	st["battles"] += 1
	st["turns"] += t + 1
	if winner == 0:
		st["wins0"] += 1
	# HP margin: the player heroes' side's HP left minus the enemy's, as shares of full HP (a finer measure
	# than wins when one side wins nearly every battle).
	var m: float = float(sides[0].hp) / sides[0].max_hp - float(sides[1].hp) / sides[1].max_hp
	st["margin"] += m
	st["margin2"] += m * m
	_tally(st, winner, sides, hero)


## Per battle: fusions on both sides, and the player hero's games and wins (winner -1: none).
func _tally(st: Dictionary, winner: int, sides: Array, hero: String) -> void:
	st["fusions"] += sides[0].fusions + sides[1].fusions
	st["hero_n"][hero] = st["hero_n"].get(hero, 0) + 1
	if winner == 0:
		st["hero_w"][hero] = st["hero_w"].get(hero, 0) + 1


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
	var mean: float = st["margin"] / b
	print("  HP margin %+.1f%% (+-%.1f)" % [100.0 * mean, 100.0 * sqrt(maxf(0.0, st["margin2"] / b - mean * mean) / b)])
	print("  per side-turn: formations %.2f   strikes %.2f   hero damage %.1f   walls %.2f   bonus actions %.2f (at turn start %.2f)" % [
		f / turns, st["strikes"] / turns, st["hero_dmg"] / turns, st["walls"] / turns, st["combos"] / turns,
		st["settle"] / turns])
	print("  side-turns with no new formation %d%%   avg formation power %.1f   strikes reaching the hero %d%%" % [
		roundi(100.0 * st["dead"] / turns), float(st["power"]) / maxf(1, f),
		roundi(100.0 * st["hero_hits"] / maxf(1, st["strikes"]))])
	print("  strikes that were linked %d%%   fusions per battle %.2f (%.1f%% of formations)   same troop as the side's previous formation %d%%" % [
		roundi(100.0 * st["linked"] / maxf(1, st["strikes"])), st["fusions"] / maxf(1, b),
		100.0 * st["fusions"] / maxf(1, f), roundi(100.0 * st["repeat"] / maxf(1, f))])
	var hw: Array = []
	for hero in st["hero_n"]:
		hw.append("%s %d%%" % [hero, roundi(100.0 * st["hero_w"].get(hero, 0) / maxf(1, st["hero_n"][hero]))])
	print("  player hero wins: %s   abilities per battle: player heroes %.1f, enemies %.1f" % [", ".join(hw),
		st["abilities"][0] / maxf(1, b), st["abilities"][1] / maxf(1, b)])
	print("  elite charges per side-turn %.2f (empowered %d%%)" % [st["elites"] / turns,
		roundi(100.0 * st["elite_emp"] / maxf(1, st["elites"]))])
	print("  champion charges per battle %.2f (empowered %d%%, avg power %.1f)   side-turns a champion stood idle per charge %.1f" % [
		st["champs"] / maxf(1, b), roundi(100.0 * st["champ_emp"] / maxf(1, st["champs"])),
		float(st["champ_power"]) / maxf(1, st["champs"]), st["champ_idle"] / maxf(1, st["champs"])])
	print("  elites: %d charged, %d%% broken before striking, %.1f hero damage per strike   champions: %d charged, %d%% broken, %.1f hero damage per strike" % [
		st["elites"], roundi(100.0 * st["elite_broken"] / maxf(1, st["elites"])),
		st["elite_hero"] / maxf(1, st["elite_strikes"]), st["champs"],
		roundi(100.0 * st["champ_broken"] / maxf(1, st["champs"])), st["champ_hero"] / maxf(1, st["champ_strikes"])])
	print("  strikes that took half a hero's HP or more: %.2f per battle" % [st["half_hits"] / maxf(1, b)])
	print("  charge turns: %s" % _pct(st["charge"], f))
	print("  ranks: %s" % _pct(st["rank"], f))
	print("  troops: %s" % _pct(st["troop"], f))
