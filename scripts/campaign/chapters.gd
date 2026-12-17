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
##   {"kind": "walk", "town", "to", "goal", "extras"}: Rook walks through a town (TownScreen, TownData) to the
##     place "to"; "goal" is the line over the map. "extras" {place: scene}: places on the way with a scene to
##     hear, once each (optional).
##   {"kind": "drill", "id"}: a drill from the chapter's "drills" (DrillBattle).
##   {"kind": "camp", "id"}: a camp from the chapter's "camps", where the war chest's gold buys troop training,
##     potions and gear (main.gd, _show_war_camp; the prices are Campaign's).
##   {"kind": "end"}: the chapter's last card.
##
## Scenes: {"place", "when", "top": [people], "bottom": [people], "titles": {person: title}, "lines":
## [[person, text]]}. The people on a side take turns in its portrait as they speak; the first listed shows
## first. "titles" overrides a person's usual title for the scene.
##
## Battles: {"label", "enemy", "gold", "levels", "give", "lost", "events", "dark"}.
##   dark: the enemy is drawn in the dark colours (Battle.dark): an army that flies no banner.
##   enemy: {"name", "slots", "per_slot", "big", "level", "hp_share", "ability", "mods", "troops"} (Campaign.enemy).
##   gold, levels and give (item ids): what winning gives. lost: the retreat card's text.
##   events: [{"scene", "when", "turn", "late", "once", "do"}]: the scene cuts in once, when the player may act:
##     "when" "turn" (the default): on the player's turn number "turn";
##     "foe_elite": from turn "turn" (1 if missing), once an enemy elite or champion is charging;
##     "foe_champion": the same, for an enemy champion only;
##     "foe_strikes": from turn "turn", once an enemy elite or champion will strike when the enemy's turn
##       starts, or, from turn "late" (if given), once any enemy banner is charging.
##     "once": true: once in the chapter (a later battle with it skips it once it was heard).
##     "do": what happens after the scene (EVENT_DOES): "stand" (Hadrik's): that banner is destroyed (Battle.stand).
## Camps: {"title", "body", "max_troop" (the drill-master trains core troops up to this level), "potions",
## "gear" (item ids on sale)}.
## A lost battle is offered again (no game over in the campaign), and every battle starts at full HP.
##
## Drills: a How to play page's board (Lessons.build: "player", "enemy", "reserve", "mods", "turns",
## "enemy_turns", "hp") with "title", "coach", "beats", "fail", "again", "turns" and "solution".
##   coach: who talks you through it (PEOPLE; Hadrik if missing).
##   beats: [{"text", "show", "until"}]: what the coach says (at most SAY_LINES lines of SAY_W pixels), marks
##     (DrillBattle: ["piece", column, index], ["to", column], ["col", column], ["foe"], ["button", name]) and
##     the event that moves on (DRILL_EVENTS). The last beat has no "until": the drill is done.
##   fail: an event that starts the drill over, with "again" said. turns: more of your turns than this (after
##     the first) and it starts over too.
##   solution: moves in a page's "steps" format that meet the goal (the tests play them on the rules).

const KINDS := ["card", "scene", "hero", "battle", "walk", "drill", "camp", "end"]
const EVENT_WHEN := ["turn", "foe_elite", "foe_champion", "foe_strikes"]
const EVENT_DOES := ["stand"]
const DRILL_EVENTS := ["formed", "wall", "cascade", "link", "reinforced", "end", "struck", "linked", "hurt", "blocked"]
const SAY_W := 126 ## the coach's lines, art pixels (DrillBattle.COACH)
const SAY_LINES := 4

## Everyone who talks: a portrait (Portraits.WHO; "" for a placeholder until it is drawn), a name, the title
## under it and the pitch of their voice blips.
const PEOPLE := {
	"rook": {"portrait": "rook", "name": "Rook", "title": "Captain of the Grey Company", "pitch": 1.05},
	"rook_young": {"portrait": "", "name": "Rook", "title": "Sixteen, and keen", "pitch": 1.2},
	"hadrik": {"portrait": "hadrik", "name": "Hadrik", "title": "Your lieutenant", "pitch": 0.7},
	"maren": {"portrait": "", "name": "Maren", "title": "Rook's wife", "pitch": 1.3},
	"wren": {"portrait": "", "name": "Wren", "title": "Rook's child", "pitch": 1.6},
	"dark_knight": {"portrait": "dark_knight", "name": "The Dark Knight", "title": "Who leads the Bannerless", "pitch": 0.45},
	"maren_young": {"portrait": "", "name": "Maren", "title": "The baker's daughter", "pitch": 1.35},
	"oswin": {"portrait": "", "name": "Oswin", "title": "The smith", "pitch": 0.85},
	"bess": {"portrait": "", "name": "Old Bess", "title": "Keeps the Crooked Pike", "pitch": 1.1},
	"edric": {"portrait": "", "name": "Sir Edric", "title": "A knight of the duke's", "pitch": 0.95},
	"rusk": {"portrait": "", "name": "Captain Rusk", "title": "Captain of the Free Company", "pitch": 0.9},
	"gorran": {"portrait": "", "name": "Gorran Mudjaw", "title": "Chief of the Marsh Warband", "pitch": 0.55},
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


static func drill(ch: int, id: String) -> Dictionary:
	return _chapter(ch).get("drills", {}).get(id, {})


static func camp(ch: int, id: String) -> Dictionary:
	return _chapter(ch).get("camps", {}).get(id, {})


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
			"drill":
				if drill(ch, str(s.get("id", ""))).is_empty():
					out.append(at + ": no drill %s" % s.get("id", ""))
			"camp":
				if camp(ch, str(s.get("id", ""))).is_empty():
					out.append(at + ": no camp %s" % s.get("id", ""))
			"walk":
				out.append_array(_check_walk(ch, at, s))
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
			var when := str(ev.get("when", "turn"))
			if scene(ch, str(ev.get("scene", ""))).is_empty() or int(ev.get("turn", 1)) < 1 or not EVENT_WHEN.has(when) \
					or (when == "turn" and not ev.has("turn")) or (ev.has("do") and not EVENT_DOES.has(ev["do"])):
				out.append(at + ": bad event %s" % str(ev))
		for it in b.get("give", []):
			if not GameData.has_item(it):
				out.append(at + ": gives no such item %s" % it)
	for id in c.get("drills", {}):
		out.append_array(_check_drill("drill %s" % id, c["drills"][id]))
	for id in c.get("camps", {}):
		var cp: Dictionary = c["camps"][id]
		if str(cp.get("title", "")) == "" or int(cp.get("max_troop", 0)) < 1 or int(cp.get("max_troop", 0)) > GameData.MAX_UNIT_LEVEL:
			out.append("camp %s: a title and a max_troop of 1-%d" % [id, GameData.MAX_UNIT_LEVEL])
		for k in ["potions", "gear"]:
			for it in cp.get(k, []):
				if not GameData.has_item(it) or GameData.item(it).kind != ("potion" if k == "potions" else "gear"):
					out.append("camp %s: %s sells %s" % [id, k, it])
	return out


static func _check_walk(ch: int, at: String, s: Dictionary) -> Array:
	var out: Array = []
	var town: Dictionary = TownData.TOWNS.get(str(s.get("town", "")), {})
	if town.is_empty():
		return [at + ": no town %s" % s.get("town", "")]
	if not town["places"].has(str(s.get("to", ""))):
		out.append(at + ": no place %s" % s.get("to", ""))
	if PixelArt.text_width(str(s.get("goal", "")).to_upper()) > 172:
		out.append(at + ": the goal is too long")
	for k in s.get("extras", {}):
		if not town["places"].has(k) or k == s.get("to"):
			out.append(at + ": bad extra place %s" % k)
		if scene(ch, str(s["extras"][k])).is_empty():
			out.append(at + ": no scene %s" % s["extras"][k])
	return out


static func _check_drill(at: String, d: Dictionary) -> Array:
	var out: Array = []
	for k in ["title", "player", "enemy", "beats", "solution"]:
		if not d.has(k):
			out.append(at + ": no %s" % k)
	if not out.is_empty():
		return out
	if d["player"].size() != BattleSide.COLS or d["enemy"].size() != BattleSide.COLS:
		out.append(at + ": %d columns a board" % BattleSide.COLS)
	var beats: Array = d["beats"]
	for i in beats.size():
		var b: Dictionary = beats[i]
		if PixelArt.wrap(str(b.get("text", "")), SAY_W).size() > SAY_LINES or str(b.get("text", "")) == "":
			out.append(at + ": beat %d says too much (or nothing)" % i)
		if (i < beats.size() - 1) != b.has("until"):
			out.append(at + ": beat %d %s" % [i, "has no until" if i < beats.size() - 1 else "is last but waits"])
		if b.has("until") and not DRILL_EVENTS.has(b["until"]):
			out.append(at + ": beat %d waits for %s" % [i, b["until"]])
	if d.has("coach") and person(str(d["coach"])).is_empty():
		out.append(at + ": nobody called %s to coach" % d["coach"])
	if d.has("fail") and not DRILL_EVENTS.has(d["fail"]):
		out.append(at + ": fails on %s" % d["fail"])
	if PixelArt.wrap(str(d.get("again", "Again.")), SAY_W).size() > SAY_LINES:
		out.append(at + ": again says too much")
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
