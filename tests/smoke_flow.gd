extends SceneTree
## Run: godot --headless --path . -s tests/smoke_flow.gd
## Drives title -> hero -> map -> battle with the player using the AI, to catch runtime errors.

var main: Node
var frames := 0
var battles := 0

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frames += 1
	var cur = main.current
	if frames == 5:
		main._start_run("oro")
	elif cur != null and cur.has_signal("node_selected"):
		var r: Array = root.get_node("RunState").reachable()
		if r.is_empty(): return true
		main._on_node(r[0])
	elif cur is Control and frames > 5:
		var btns: Array = cur.find_children("*", "Button", true, false)
		if btns.size() > 0:
			# The woodcut menus draw their text as pixel art, so read it from the screen itself.
			var title: String = cur.get("_title")
			var body: String = cur.get("_body")
			print("menu: ", title, " | HP ", root.get_node("RunState").hp)
			if title == "Defeat" or title.begins_with("Records of the") or body.contains("march is won"):
				print("run ended after %d battles, %d frames" % [battles, frames]); return true
			btns[0].pressed.emit()
	elif cur != null and cur.has_method("_on_end"):
		if cur.get_meta("counted", false) == false:
			cur.set_meta("counted", true); battles += 1
		if cur.turn == 0 and not cur.busy and not cur.over:
			var me = cur.sides[0]
			var a: Dictionary = BattleAI.choose(me, cur.sides[1], cur.actions)
			match a["type"]:
				"move": cur._after_action(me.move(a["a"], a["b"]))
				"delete": cur._after_action(me.delete(a["c"], a["i"]))
				"reinforce": cur._after_action({}, me.call_reinforcements())
				"ability": cur._on_ability()
				_: cur._on_end()
	return frames > 60000
