extends SceneTree
## Run: godot --headless --path . -s tests/smoke_flow.gd
## Drives a whole quick fight through the real screens (title -> save slot -> hero -> map -> battles ...),
## with the player's turns played by the AI, to catch runtime errors. On the way it suspends and resumes:
## once on the player's turn and once during the enemy's, checking the battle comes back as saved, and it
## opens and closes the pause menu and settings. It starts with no profile, so it first writes a name. Saves go to
## user://test_saves and the profile to user://test_profile.cfg.

var main: Node
var frames := 0
var battles := 0
var actions := 0
var phase := "name" ## name, lessons (How to play), title, settings, title2, slots, mode, hero, play, then quit_ready / quit_enemy while testing resumes
var expect: Dictionary = {} ## the checkpoint a resumed battle must come back as
var resumes := 0
var lesson_frames := 0
var failures := 0
var talents_taken := 0


func _initialize() -> void:
	SaveGame.dir = "user://test_saves"
	Profile.use("user://test_profile.cfg")
	Profile.erase()
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


## How to play, shown after the name on first launch: the first page's demo plays a whole round, then
## Next through every page (each demo gets to start) to Done.
func _lesson_page(cur: Control, title: String) -> bool:
	lesson_frames += 1
	if phase == "lessons":
		check(title == Lessons.PAGES[0]["title"], "How to play opens after the name")
		phase = "lesson_wait"
		lesson_frames = 0
	if phase == "lesson_wait":
		var rounds: int = cur.get("_demo").rounds
		if rounds < 1 and lesson_frames < 20000:
			return false
		check(rounds >= 1, "the first demo plays to the end")
		phase = "lesson_next"
		lesson_frames = 0
	if lesson_frames < 30:
		return false
	lesson_frames = 0
	print("lesson: ", title)
	if press(cur, "Next"):
		return false
	check(press(cur, "Done"), "the last page has Done")
	phase = "title"
	return false


## Presses the menu option whose label starts with prefix.
func press(cur: Control, prefix: String) -> bool:
	var opts: Array = cur.get("_options")
	var btns: Array = cur.find_children("*", "Button", true, false)
	for i in opts.size():
		if str(opts[i][0]).begins_with(prefix):
			btns[i].pressed.emit()
			return true
	return false


func _process(_d: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	var cur = main.current
	var rs: Node = root.get_node("RunState")
	if main.overlay != null:
		return false
	if cur != null and cur.has_signal("node_selected"):
		var r: Array = rs.reachable()
		if r.is_empty():
			return _end("no place left to go")
		main._on_node(r[0])
	elif cur is Control:
		var btns: Array = cur.find_children("*", "Button", true, false)
		if btns.is_empty():
			return false
		var title: String = cur.get("_title")
		var body: String = cur.get("_body")
		if cur.get("_demo") != null:
			return _lesson_page(cur, title)
		print("menu: ", title.replace("\n", " "), " | HP ", rs.hp)
		if title == "Your name":
			check(phase == "name", "the name is asked only on first launch")
			var edit: LineEdit = cur.get("_field_tap")
			press(cur, "Done") # an empty name is refused
			check(main.current == cur, "an empty name is refused")
			edit.text = "  Smoke  Tester!"
			edit.text_changed.emit(edit.text)
			phase = "lessons"
			press(cur, "Done")
			check(Profile.player_name() == "Smoke Tester", "the name is cleaned and kept: " + Profile.player_name())
		elif title.begins_with("Records of the"):
			if phase == "title":
				check(SaveGame.latest() == -1, "no saves at the start")
				check(body.contains("Smoke Tester"), "the title shows who is playing")
				phase = "settings"
				check(press(cur, "Settings"), "the title offers Settings")
			elif phase == "title2":
				phase = "slots"
				press(cur, "Save slots")
			elif phase.begins_with("quit"):
				check(press(cur, "Continue"), "the title offers Continue after a suspend")
				phase = "resumed"
			else:
				return _end("back at the title")
		elif phase == "settings":
			var sl: Array = cur.get("_sliders")
			check(sl.size() == 5, "settings has music, effects, speed, palette and colour-blind")
			check(sl[3]["label"] == "Palette" and sl[3]["off"] == "", "the palette slider is on while colour-blind mode is off")
			sl[0]["cb"].call(0, true)
			sl[2]["cb"].call(5, true)
			sl[3]["cb"].call(5, true)
			check(not PixelArt.hatching and PixelArt.team(1) == PixelArt.PALETTES[4][1], "the palette slider sets the colours")
			sl[4]["cb"].call(1, true)
			check(PixelArt.hatching and PixelArt.team(1) == PixelArt.COLORBLIND[1][1], "the colour-blind slider sets its mode")
			check(sl[3]["off"] != "", "the palette slider is greyed out in colour-blind mode")
			Profile.use(Profile.path) # read back from the file
			check(Profile.volume("music") == 0 and Profile.anim_speed() == 1.7 and Profile.colorblind() == 1
				and Profile.palette() == 4, "settings are kept")
			sl[4]["cb"].call(0, true)
			check(not PixelArt.hatching and PixelArt.team(1) == PixelArt.PALETTES[4][1] and sl[3]["off"] == "",
				"colour-blind mode off gives the palette back")
			sl[3]["cb"].call(1, true)
			check(PixelArt.team(1) == PixelArt.TEAM[1], "Deep pigments")
			sl[0]["cb"].call(Profile.VOLUME_DEFAULT, true)
			sl[2]["cb"].call(3, true)
			phase = "title2"
			check(press(cur, "Back"), "settings has Back")
		elif phase == "slots":
			phase = "mode"
			check(press(cur, "Slot 1: empty"), "slot 1 starts empty")
		elif phase == "mode":
			phase = "hero"
			check(press(cur, "Quick fight"), "an empty slot offers a quick fight")
		elif phase == "hero":
			phase = "play"
			check(press(cur, "Oro"), "Oro can be chosen")
		elif title == "Defeat" or body.contains("march is won"):
			check(SaveGame.latest() == -1, "the end of a run frees its slot")
			btns[0].pressed.emit()
		elif title.begins_with("Level") and rs.talents.size() < GameData.talent_ids(rs.hero_id).size():
			var had: int = rs.talents.size()
			check(btns.size() == 2, "a new level offers two talents")
			btns[0].pressed.emit()
			check(rs.talents.size() == had + 1, "the talent tapped is taken")
			talents_taken += 1
		else:
			btns[0].pressed.emit()
	elif cur != null and cur.has_method("_on_end"):
		if cur.get_meta("counted", false) == false:
			cur.set_meta("counted", true)
			if phase != "resumed":
				battles += 1
		if phase == "resumed":
			_check_resumed(cur)
			phase = "play"
		if battles == 1 and resumes == 0 and cur.turn == 0 and not cur.busy and actions >= 4:
			main._pause() # the pause menu opens and closes, and settings open over the battle
			check(cur.paused, "the pause menu pauses the battle")
			main._settings(true)
			check(main.overlay != null and main.overlay.get("_title") == "Settings", "settings open from the pause menu")
			main._hero_page()
			check(main.overlay != null and main.overlay.get("_title") == rs.hero.full_name(), "the pause menu shows the hero")
			main._list_page("Talents", [])
			check(main.overlay.get("_body") == "None yet.", "and its talents")
			main._how_to(4, main._pause_menu, true)
			check(main.overlay != null and main.overlay.get("_title") == Lessons.PAGES[4]["title"] and cur.paused,
				"How to play opens over the paused battle")
			main._set_speed(4, true)
			check(cur.anim_speed == 1.3, "the speed setting reaches a paused battle")
			main._set_speed(3, true)
			main._set_colorblind(2, true, main.overlay) # kept on for the rest of the run: battles and map drawn hatched
			main._unpause()
			_quit(rs, "quit_ready")
			return false
		if battles == 1 and resumes == 1 and cur.turn == 1 and cur.busy and not cur.over:
			_quit(rs, "quit_enemy")
			return false
		if cur.turn == 0 and not cur.busy and not cur.over:
			var me = cur.sides[0]
			var a: Dictionary = BattleAI.choose(me, cur.sides[1], cur.actions)
			actions += 1
			match a["type"]:
				"move": cur._after_action(me.move(a["a"], a["b"]))
				"delete": cur._after_action(me.delete(a["c"], a["i"]))
				"reinforce": cur._after_action({}, me.call_reinforcements())
				"ability": cur._on_ability()
				_: cur._on_end()
	if frames > 120000: # long runs take up to ~60000
		check(false, "the run finished within 120000 frames")
		return _end("timed out")
	if failures > 0:
		return _end("failed")
	return false


## Suspend: what was saved last is what Continue must bring back.
func _quit(rs: Node, why: String) -> void:
	var save := SaveGame.read(rs.slot)
	check(save["meta"].get("player") == "Smoke Tester" and str(save["meta"].get("player_id", "")).length() == 8,
		"saves carry the player's name and id")
	expect = save["data"]["stage"].get("snapshot", {})
	check(not expect.is_empty(), "a battle in progress has a checkpoint saved")
	print("suspending (%s) at checkpoint: %s" % [why, expect.get("phase", "?")])
	resumes += 1
	phase = why
	main._title()


func _check_resumed(cur: Node) -> void:
	var sides: Array = expect["sides"]
	var same := var_to_str(cur.sides[0].to_dict()) == var_to_str(sides[0]) \
		and var_to_str(cur.sides[1].to_dict()) == var_to_str(sides[1])
	if expect["phase"] == "ready":
		check(same and cur.actions == int(expect["actions"]) and cur.turn == 0,
			"the battle resumes on the player's turn exactly as saved")
	else:
		check(cur.turn == int(expect["turn"]), "the battle resumes at the start of the saved turn")
	print("resumed (%s), HP %d vs %d" % [expect["phase"], cur.sides[0].hp, cur.sides[1].hp])


func _end(why: String) -> bool:
	print("run ended (%s) after %d battles, %d frames, %d resumes" % [why, battles, frames, resumes])
	check(resumes == 2, "both suspends were tested")
	print("talents taken: %d" % talents_taken)
	check(battles < 2 or talents_taken > 0, "a won battle brings a level and a talent")
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	Profile.erase()
	print("SMOKE PASSED" if failures == 0 else "%d SMOKE FAILURES" % failures)
	quit(1 if failures > 0 else 0)
	return true
