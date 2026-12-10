class_name Chapters
## The campaign's chapters (2026-12-10): each is a script of steps played in order, with the talk scenes and
## battles they name. Chapter 0 (Chapter0) is Rook's story, the tutorial. Every step is saved as it starts
## (main.gd, _campaign_step), so Continue picks up at the same step.
##
## Steps:
##   {"kind": "card", "title", "body", "part"}: a title card. "part" (optional) names the part of the chapter
##     the save slot shows from then on.
##   {"kind": "scene", "id"}: a talk scene from the chapter's "scenes".
##   {"kind": "hero", "level", "slots", "per_slot", "big", "troops"} (all optional): the hero as the story
##     finds them. Levels gained show the level screen (a talent pick for each); "big" sets the elites and
##     champions the hero leads (the campaign brings them by story, not by level); "troops" raises troop
##     types to at least these levels.
##   {"kind": "battle", "id"}: a battle from the chapter's "battles".
##   {"kind": "end"}: the chapter's last card.
##
## Scenes: {"place", "when", "top": [people], "bottom": [people], "titles": {person: title}, "lines":
## [[person, text]]}. The people on a side take turns in its portrait as they speak; the first listed shows
## first. "titles" overrides a person's usual title for the scene.
##
## Battles: {"label", "enemy", "gold", "levels", "lost", "events"}.
##   enemy: {"name", "slots", "per_slot", "big", "level", "hp_share", "ability", "mods", "troops"} (Campaign.enemy).
##   gold and levels: what winning gives. lost: the retreat card's text.
##   events: [{"turn", "scene"}]: the scene cuts in when the player's turn of that number begins (once).
## A lost battle is offered again (no game over in the campaign), and every battle starts at full HP.

const KINDS := ["card", "scene", "hero", "battle", "end"]

## Everyone who talks: a portrait (Portraits.WHO; "" for a placeholder until it is drawn), a name, the title
## under it and the pitch of their voice blips.
const PEOPLE := {
	"rook": {"portrait": "rook", "name": "Rook", "title": "Captain of the Grey Company", "pitch": 1.05},
	"rook_young": {"portrait": "", "name": "Rook", "title": "Sixteen, and keen", "pitch": 1.2},
	"hadrik": {"portrait": "hadrik", "name": "Hadrik", "title": "Your lieutenant", "pitch": 0.7},
	"maren": {"portrait": "", "name": "Maren", "title": "Rook's wife", "pitch": 1.3},
	"wren": {"portrait": "", "name": "Wren", "title": "Rook's child", "pitch": 1.6},
	"dark_knight": {"portrait": "", "name": "The Dark Knight", "title": "Who leads the Bannerless", "pitch": 0.45},
}


static func _chapter(ch: int) -> Dictionary:
	match ch:
		0:
			return Chapter0.DATA
	return {}


static func title(ch: int) -> String:
	return str(_chapter(ch).get("title", "Chapter %d" % ch))


## The hero the chapter follows.
static func hero_of(ch: int) -> String:
	return str(_chapter(ch).get("hero", ""))


static func steps(ch: int) -> Array:
	return _chapter(ch).get("steps", [])


static func scene(ch: int, id: String) -> Dictionary:
	return _chapter(ch).get("scenes", {}).get(id, {})


static func battle(ch: int, id: String) -> Dictionary:
	return _chapter(ch).get("battles", {}).get(id, {})


static func person(key: String) -> Dictionary:
	return PEOPLE.get(key, {})


## What is wrong with a chapter's script, one line each (the tests want none).
static func check(ch: int) -> Array:
	var out: Array = []
	var c := _chapter(ch)
	if c.is_empty():
		return ["no chapter %d" % ch]
	if not GameData.hero_ids(true).has(hero_of(ch)):
		out.append("unknown hero %s" % hero_of(ch))
	var level := 1
	var st: Array = steps(ch)
	for i in st.size():
		var s: Dictionary = st[i]
		var kind := str(s.get("kind", ""))
		var at := "step %d (%s)" % [i, kind]
		if not KINDS.has(kind):
			out.append(at + ": unknown kind")
		match kind:
			"card":
				if str(s.get("title", "")) == "":
					out.append(at + ": no title")
			"scene":
				if scene(ch, str(s.get("id", ""))).is_empty():
					out.append(at + ": no scene %s" % s.get("id", ""))
			"battle":
				if battle(ch, str(s.get("id", ""))).is_empty():
					out.append(at + ": no battle %s" % s.get("id", ""))
			"hero":
				var lv := int(s.get("level", level))
				if lv < level or lv > GameData.MAX_LEVEL:
					out.append(at + ": level %d after %d" % [lv, level])
				level = lv
				out.append_array(_check_army(at, s))
	if st.is_empty() or str(st.back().get("kind", "")) != "end":
		out.append("the last step isn't the end")
	for id in c.get("scenes", {}):
		out.append_array(_check_scene("scene %s" % id, c["scenes"][id]))
	for id in c.get("battles", {}):
		var b: Dictionary = c["battles"][id]
		var at := "battle %s" % id
		var e: Dictionary = b.get("enemy", {})
		if str(e.get("name", "")) == "":
			out.append(at + ": the enemy has no name")
		out.append_array(_check_army(at, e))
		if int(e.get("level", 1)) < 1 or int(e.get("level", 1)) > GameData.MAX_LEVEL:
			out.append(at + ": enemy level %s" % e.get("level"))
		if str(e.get("ability", "")) != "" and not GameData.ABILITIES.has(e["ability"]):
			out.append(at + ": unknown ability %s" % e["ability"])
		for ev in b.get("events", []):
			if scene(ch, str(ev.get("scene", ""))).is_empty() or int(ev.get("turn", 0)) < 1:
				out.append(at + ": bad event %s" % str(ev))
	return out


static func _check_army(at: String, a: Dictionary) -> Array:
	var out: Array = []
	if a.has("slots") and a["slots"].size() != GameData.SLOTS:
		out.append(at + ": %d core slots" % a["slots"].size())
	for u in a.get("slots", []):
		if not GameData.has_unit(u) or GameData.tier(u) != "unit":
			out.append(at + ": %s is not a core troop" % u)
	for u in a.get("big", {}):
		if not GameData.is_elite(u) and not GameData.is_champion(u):
			out.append(at + ": %s is not an elite or champion" % u)
	for u in a.get("troops", {}):
		if not GameData.has_unit(u) or int(a["troops"][u]) < 1 or int(a["troops"][u]) > GameData.MAX_UNIT_LEVEL:
			out.append(at + ": troop level %s" % u)
	return out


static func _check_scene(at: String, sc: Dictionary) -> Array:
	var out: Array = []
	var cast: Array = sc.get("top", []) + sc.get("bottom", [])
	if sc.get("top", []).is_empty() or sc.get("bottom", []).is_empty():
		out.append(at + ": someone must stand at the top and the bottom")
	for k in cast:
		var p := person(k)
		if p.is_empty():
			out.append(at + ": nobody called %s" % k)
		elif str(p["portrait"]) != "" and not Portraits.WHO.has(p["portrait"]):
			out.append(at + ": no portrait %s" % p["portrait"])
	if sc.get("lines", []).is_empty():
		out.append(at + ": no lines")
	for l in sc.get("lines", []):
		if not cast.has(l[0]):
			out.append(at + ": %s speaks but isn't in the scene" % l[0])
		if str(l[1]).strip_edges() == "":
			out.append(at + ": an empty line")
	return out
