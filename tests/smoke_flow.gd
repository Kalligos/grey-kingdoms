extends SceneTree
## Run: godot --headless --path . -s tests/smoke_flow.gd
## Drives a whole quick fight through the real screens (title -> save slot -> hero -> map -> battles ...),
## with the player's turns played by the AI, to catch runtime errors. On the way it suspends and resumes:
## once on the player's turn and once during the enemy's, checking the battle comes back as saved, and it
## opens and closes the pause menu. Saves go to user://test_saves.

var main: Node
var frames := 0
var battles := 0
var actions := 0
var phase := "title" ## title, slots, hero, play, then quit_ready / quit_enemy while testing resumes
var expect: Dictionary = {} ## the checkpoint a resumed battle must come back as
var resumes := 0
var failures := 0


func _initialize() -> void:
	SaveGame.dir = "user://test_saves"
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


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
		print("menu: ", title.replace("\n", " "), " | HP ", rs.hp)
		if title.begins_with("Records of the"):
			if phase == "title":
				check(SaveGame.latest() == -1, "no saves at the start")
				phase = "slots"
				press(cur, "Save slots")
			elif phase.begins_with("quit"):
				check(press(cur, "Continue"), "the title offers Continue after a suspend")
				phase = "resumed"
			else:
				return _end("back at the title")
		elif phase == "slots":
			phase = "hero"
			check(press(cur, "Slot 1: empty"), "slot 1 starts empty")
		elif phase == "hero":
			phase = "play"
			check(press(cur, "Oro"), "Oro can be chosen")
		elif title == "Defeat" or body.contains("march is won"):
			check(SaveGame.latest() == -1, "the end of a run frees its slot")
			btns[0].pressed.emit()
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
			main._pause() # the pause menu opens and closes
			check(cur.paused, "the pause menu pauses the battle")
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
	if frames > 60000:
		check(false, "the run finished within 60000 frames")
		return _end("timed out")
	if failures > 0:
		return _end("failed")
	return false


## Suspend: what was saved last is what Continue must bring back.
func _quit(rs: Node, why: String) -> void:
	var save := SaveGame.read(rs.slot)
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
	for i in SaveGame.SLOTS:
		SaveGame.erase(i)
	print("SMOKE PASSED" if failures == 0 else "%d SMOKE FAILURES" % failures)
	quit(1 if failures > 0 else 0)
	return true
