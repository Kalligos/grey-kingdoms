extends SceneTree
## Run: godot --headless --path . -s tests/smoke_campaign.gd
## Plays the campaign's Chapter 0 through the real screens (title -> save slot -> the campaign -> its cards,
## scenes, hero steps and battles -> the chapter's end), with the player's turns played by the AI, to catch
## runtime errors in the campaign's flow. On the way it:
## - suspends in the middle of a scene and checks Continue comes back to it;
## - loses the first battle on purpose and checks it is offered again (no game over);
## - checks the scene that cuts into a battle plays once, with the battle paused under it;
## - suspends a battle on the player's turn and checks it resumes as saved;
## - walks through the town, hears the scenes on the way and checks Rook keeps his spot;
## - plays the drills' solutions, after failing one on purpose;
## - checks the levels, elites, troop levels and gold the chapter gives;
## - walks the war road (Part Two), spends the war chest in the camps, and checks the War Bell is given and
##   that Hadrik's stand cuts into the last battle and destroys a charging banner;
## - plays Part Three: the Destrier and its drill, the Bannerless in the dark colours, Oswin's forge, the end.
## Saves go to user://test_saves and the profile to user://test_profile.cfg.

var main: Node
var frames := 0
var failures := 0
var phase := "title" ## title, slots, new, play; quit_scene / quit_battle while testing resumes
var scenes_seen: Array = [] ## scene ids played (cut-ins too)
var cut_ins := 0
var battles := 0
var lost_on_purpose := false
var retried := false
var also_lost := 0 ## battles the AI lost, not on purpose
var force_win := "" ## the battle lost so, won on its next try (from its third turn, after any cut-in)
var spar_tries := 0
var resumed_scene := false
var resumed_battle := false
var expect: Dictionary = {}
var talk_taps := 0
var walks: Array = [] ## the campaign steps walked
var wandered := false
var drills: Array = [] ## drill ids played
var drill_step := 0
var drill_failed := false
var drill_reset := false
var cut_in_ids: Array = [] ## the battles scenes cut into, one entry a scene
var last_battle := ""
var gold_before := 0 ## the war chest as the last battle began
var camp_pages: Dictionary = {} ## camp id -> its pages visited
var bought: Dictionary = {} ## "camp:page" -> true once something was tried there
var bought_any := 0
var stand_seen := false
var stand_checked := false
var foe_before := 0 ## the foe's charging banners as the stand's scene played
var dark_battles := 0
var dusk := false


func _initialize() -> void:
	SaveGame.dir = "user://test_saves"
	Profile.use("user://test_profile.cfg")
	Profile.erase()
	Profile.set_player_name("Smoke Tester") # no name to ask, no How to play
	Profile.set_value("settings", "speed", Profile.SPEEDS.size() - 1, true) # Fast
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func press(cur: Control, prefix: String) -> bool:
	var opts: Array = cur.get("_options")
	var btns: Array = cur.find_children("*", "Button", true, false)
	for i in opts.size():
		if str(opts[i][0]).begins_with(prefix):
			btns[i].pressed.emit()
			return true
	return false


## A tap on a talk scene: the line written out at once, or the next one.
func tap_talk(t: Node) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	t._unhandled_input(ev)


func is_talk(n: Node) -> bool:
	return n != null and n.get("side_of") != null


func press_event() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


## A walk through the town: once, a place with nothing to do (Rook keeps his spot); then the places with
## a scene, then the place the story wants. A tap while he walks gets him there at once.
func play_walk(cur: Node, rs: Node) -> void:
	if cur.get_meta("counted", false) == false:
		cur.set_meta("counted", true)
		var at_saved: String = str(rs.campaign.flags.get("at_" + str(cur.town), ""))
		if at_saved != "":
			check(cur.at == at_saved, "Rook stands where he was in the town (%s, %s)" % [cur.at, at_saved])
		if not walks.has(rs.campaign.step):
			walks.append(rs.campaign.step)
			print("walk to ", cur.target)
	if cur.going != "":
		cur._unhandled_input(press_event()) # there at once
		return
	if not wandered and cur.at != "square":
		wandered = true
		cur.walk_to("square")
		return
	if cur.at == "square" and cur.note_t > 0.0 and cur.target != "square":
		check(cur.note.begins_with("Nothing to do"), "a place with nothing to do says so")
		check(str(rs.campaign.flags.get("at_hollin", "")) == "square", "where Rook stands is kept")
		cur.note_t = 0.0
	cur.walk_to(cur.extras[0] if not cur.extras.is_empty() else cur.target)


## A drill: once, the wall drill's turn is ended with no wall (his charge gets through and it starts over);
## otherwise its solution (Chapters), one step whenever the player may act, then a tap once it is done.
func play_drill(cur: Node, rs: Node) -> void:
	var id: String = rs.stage.get("id", "")
	if cur.get_meta("counted", false) == false:
		cur.set_meta("counted", true)
		drills.append(id)
		drill_step = 0
		print("drill: ", id)
	if cur.resetting:
		drill_reset = true
		drill_step = 0
		return
	if cur.done:
		cur._unhandled_input(press_event())
		return
	if cur.turn != 0 or cur.busy or cur.over or cur.paused:
		return
	if id == "wall" and not drill_failed:
		drill_failed = true
		cur._on_end()
		return
	var sol: Array = Chapters.drill(0, id)["solution"]
	if drill_step >= sol.size():
		return
	var st: Array = sol[drill_step]
	drill_step += 1
	var me = cur.sides[0]
	match st[0]:
		"drag": cur._after_action(me.move(st[1], st[2]))
		"dismiss": cur._after_action(me.delete(st[1], st[2]))
		"tap": cur._on_left_button() if st[1] == "reinforce" else cur._on_end()


func _process(_d: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	var rs: Node = root.get_node("RunState")
	var cur = main.current
	if main.overlay != null:
		if is_talk(main.overlay): # a scene cutting into a battle
			if main.overlay.get_meta("counted", false) == false:
				main.overlay.set_meta("counted", true)
				cut_ins += 1
				check(cur.paused, "the battle waits under a scene that cuts in")
				cut_in_ids.append(str(rs.stage.get("campaign", "")))
				if rs.stage.get("campaign") == "mudhold":
					foe_before = _banners(cur.sides[1])
					stand_seen = true
			tap_talk(main.overlay)
		return false
	if is_talk(cur):
		var id: String = rs.stage.get("id", "")
		if cur.get_meta("counted", false) == false:
			cur.set_meta("counted", true)
			scenes_seen.append(id)
			print("scene: ", id)
		if phase == "resumed_scene":
			check(id == "yard" and cur.at == 0, "Continue comes back to the scene, from its start")
			resumed_scene = true
			phase = "play"
		tap_talk(cur)
		talk_taps += 1
		if id == "yard" and not resumed_scene and cur.at == 2 and phase == "play":
			print("suspending in a scene")
			phase = "quit_scene"
			main._title()
		return false
	if cur is Control:
		var btns: Array = cur.find_children("*", "Button", true, false)
		if btns.is_empty():
			return false
		var title: String = cur.get("_title")
		var body: String = cur.get("_body")
		print("menu: ", title.replace("\n", " "), " | ", body.left(60))
		if title.begins_with("Records of the"):
			match phase:
				"title":
					phase = "slots"
					check(press(cur, "Save slots"), "the title offers Save slots")
				"quit_scene":
					check(press(cur, "Continue") and true, "Continue after a suspend")
					phase = "resumed_scene"
				"quit_battle":
					check(press(cur, "Continue"), "Continue after a suspend in battle")
					phase = "resumed_battle"
				_:
					return _end("back at the title")
		elif phase == "slots":
			phase = "new"
			check(press(cur, "Slot 1: empty"), "slot 1 starts empty")
		elif phase == "new":
			phase = "play"
			check(press(cur, "The campaign"), "an empty slot offers the campaign")
			check(rs.campaign != null and rs.hero_id == "rook" and rs.level == 1 and rs.big.is_empty(),
				"the campaign starts with Rook at level 1, no elites or champions")
		elif title.begins_with("Part Two"):
			check(rs.level == 1 and battles >= 1, "Part One ends at level 1")
			btns[0].pressed.emit()
			check(str(SaveGame.meta(0).get("where", "")).begins_with("Part Two"), "the save shows the part")
		elif title.begins_with("Level") and rs.stage.get("next", {}).get("screen") == "advance" and rs.level == 3:
			check(rs.army.get("knight", 0) == 0 and rs.campaign.troop_level("spear") == 2,
				"Part Two brings level 3 and level 2 troops, the Knights still to come")
			btns[0].pressed.emit()
		elif title == "Your army grows" and rs.level == 7:
			check(rs.army.get("destrier", 0) == 1 and body.contains("Destrier joins"), "Sir Edric brings the Destrier")
			btns[0].pressed.emit()
		elif title == "Dusk":
			check(battles >= 10 and scenes_seen.has("last"), "the Dark Knight comes after both fights")
			dusk = true
			btns[0].pressed.emit()
		elif title == "Your army grows" and rs.level == 3:
			check(rs.army.get("knight", 0) == 2 and body.contains("Knights join"), "Sir Edric's two Knights join")
			btns[0].pressed.emit()
		elif title == "Victory!":
			var def: Dictionary = Chapters.battle(0, last_battle)
			var g := int(def.get("gold", 0))
			check(rs.campaign.gold == gold_before + g and (g == 0 or body.contains("%d gold" % g)),
				"the battle's gold goes into the war chest (%s)" % last_battle)
			if def.has("give"):
				var it: String = def["give"][0]
				check(rs.holds(it) and body.contains(GameData.item(it).name), "the %s is given" % it)
			btns[0].pressed.emit()
		elif rs.stage.get("screen") == "war_camp" and str(rs.stage.get("page", "")) == "":
			var cid := str(rs.stage.get("id", ""))
			var done: Array = camp_pages.get(cid, [])
			for pg in [["drill", "The drill-master"], ["potions", "The quartermaster"], ["gear", "The armourer"]]:
				if not done.has(pg[0]) and press(cur, pg[1]):
					camp_pages[cid] = done + [pg[0]]
					return false
			check(press(cur, "March on"), "a camp marches on")
		elif title in ["The drill-master", "The quartermaster", "The armourer"]:
			var key := "%s:%s" % [rs.stage.get("id", ""), rs.stage.get("page", "")]
			if bought.has(key):
				check(press(cur, "Back"), "a camp's page goes back")
			else:
				bought[key] = true
				var gold0: int = rs.campaign.gold
				var lv0: int = rs.campaign.troop_level("spear")
				btns[0].pressed.emit()
				if rs.campaign.gold < gold0:
					bought_any += 1
					if title == "The drill-master":
						check(rs.campaign.troop_level("spear") == lv0 + 1, "training raises the troop's level")
		elif title == "Retreat":
			check(lost_on_purpose, "the first retreat is the spar lost on purpose")
			check(rs.hp == rs.max_hp, "the retreat leaves the hero whole")
			if retried: # the AI playing Rook lost a battle: fought again, and won from its third turn
				also_lost += 1
				force_win = str(rs.stage.get("id", ""))
				print("lost %s, trying again" % force_win)
			retried = true
			check(press(cur, "Try again"), "a lost battle can be fought again")
		elif title == "End of Chapter 0":
			check(rs.level == 7 and rs.army.get("destrier", 0) == 1 and rs.campaign.troop_level("archer") >= 4
				and rs.campaign.troop_level("knight") == 3 and rs.campaign.troop_level("destrier") == 2,
				"Part Three: level 7, the champion, level 4 troops")
			check(str(SaveGame.meta(0).get("where", "")).ends_with("complete"), "the save shows the chapter complete")
			check(press(cur, "Back to title"), "the end leads back to the title")
			phase = "done"
		else:
			btns[0].pressed.emit()
	elif cur != null and cur.has_method("walk_to"):
		play_walk(cur, rs)
	elif cur != null and cur.get("beat") != null: # a drill
		play_drill(cur, rs)
	elif cur != null and cur.has_method("_on_end"):
		if cur.get_meta("counted", false) == false:
			cur.set_meta("counted", true)
			if phase != "resumed_battle":
				battles += 1
				last_battle = str(rs.stage.get("campaign"))
				gold_before = rs.campaign.gold
				check(cur.dark[1] == bool(Chapters.battle(0, last_battle).get("dark", false)),
					"the Bannerless, and only they, are drawn dark (%s)" % last_battle)
				if cur.dark[1]:
					dark_battles += 1
				print("battle %d: %s" % [battles, rs.stage.get("campaign")])
				if rs.stage.get("campaign") == "spar":
					spar_tries += 1
		if phase == "resumed_battle":
			var sides: Array = expect["sides"]
			check(var_to_str(cur.sides[0].to_dict()) == var_to_str(sides[0])
				and var_to_str(cur.sides[1].to_dict()) == var_to_str(sides[1]) and cur.turn == 0,
				"the campaign battle resumes as saved")
			resumed_battle = true
			phase = "play"
		if cur.turn == 0 and not cur.busy and not cur.over and not cur.paused:
			var id: String = rs.stage.get("campaign", "")
			if id == "mudhold" and stand_seen and not stand_checked:
				stand_checked = true
				check(_banners(cur.sides[1]) == foe_before - 1,
					"Hadrik's stand destroys a charging banner (%d, then %d)" % [foe_before, _banners(cur.sides[1])])
			if id == "spar" and not lost_on_purpose and cut_ins == 1:
				lost_on_purpose = true # after the scene cut in: lose, to see the retreat
				cur.sides[0].hp = 0
				cur._check_over()
				return false
			if id == force_win and cur.sides[0].side_turns >= 3:
				print("winning %s by force" % id)
				force_win = ""
				cur.sides[1].hp = 0
				cur._check_over()
				return false
			if id == "causeway" and not resumed_battle and phase == "play":
				var save := SaveGame.read(0)
				expect = save["data"]["stage"].get("snapshot", {})
				check(not expect.is_empty(), "a campaign battle has a checkpoint saved")
				phase = "quit_battle"
				main._title()
				return false
			var me = cur.sides[0]
			var a: Dictionary = BattleAI.choose(me, cur.sides[1], cur.actions)
			match a["type"]:
				"move": cur._after_action(me.move(a["a"], a["b"]))
				"delete": cur._after_action(me.delete(a["c"], a["i"]))
				"reinforce": cur._after_action({}, me.call_reinforcements())
				"ability": cur._on_ability()
				_: cur._on_end()
	if frames > 150000:
		check(false, "the chapter finished within 150000 frames")
		return _end("timed out")
	if failures > 0:
		return _end("failed")
	return false


func _banners(s: BattleSide) -> int:
	return s.pieces().filter(func(e): return e[1]["kind"] == "formation").size()


func _end(why: String) -> bool:
	print("chapter ended (%s) after %d battles, %d frames, scenes %s, %d cut-ins" % [why, battles, frames,
		str(scenes_seen), cut_ins])
	check(phase == "done", "the chapter reached its end")
	check(resumed_scene and resumed_battle, "both suspends were tested")
	check(retried, "the retreat was tested")
	check(cut_in_ids.count("spar") == spar_tries and spar_tries >= 2,
		"the spar's scene cut in once a try (%s, %d tries)" % [str(cut_in_ids), spar_tries])
	check(cut_in_ids.has("saltbridge"), "the satchel's scene cuts in at Saltbridge")
	check(stand_seen and stand_checked, "Hadrik's stand cut in at Mudhold")
	check(camp_pages.size() == 4 and bought_any >= 3, "four camps, and the war chest spent (%d purchases)" % bought_any)
	check(dark_battles >= 2 and dusk and scenes_seen.has("after") and scenes_seen.has("goodbye"),
		"Part Three: two fights against the Bannerless, then the Dark Knight and Wren")
	check(cut_in_ids.count("gate") + cut_in_ids.count("market") <= 1, "the champion tip cuts in once at most")
	check(also_lost <= 3, "the AI lost at most 3 battles (%d)" % also_lost)
	check(scenes_seen.has("ford") and scenes_seen.has("last"), "every part's scenes played")
	check(walks.size() == 16 and scenes_seen.has("cart") and scenes_seen.has("pike") and scenes_seen.has("leaving"),
		"sixteen walks, Hollin and the war road, with the scenes on the way (%d walks)" % walks.size())
	check(scenes_seen.has("farewell") and scenes_seen.has("home"), "Part Two ends with Hadrik's farewell and the homecoming")
	check(drills == ["march", "wall", "cascade", "link", "knights", "destrier"] and drill_failed and drill_reset,
		"the six drills, and a failed one starts over: %s" % str(drills))
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	Profile.erase()
	print("CAMPAIGN SMOKE PASSED" if failures == 0 else "%d CAMPAIGN SMOKE FAILURES" % failures)
	quit(1 if failures > 0 else 0)
	return true
