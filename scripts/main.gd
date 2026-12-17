extends Node
## Top-level flow: title -> save slot -> the campaign (its chapter's steps: cards, scenes, the hero, battles;
## Chapters) or a quick fight (hero select -> map <-> (battle | event) -> reward -> ... -> boss).
##
## A run moves through stages (RunState.stage): plain data for the screen it is on, with every random pick
## already made (the enemy, the offers), so a saved run resumes on the same screen with the same choices.
## Every stage change autosaves the run's slot (_go), and a battle also saves at each checkpoint: the
## start of every turn and whenever the player may act (Battle.checkpoint). So the game can be closed at
## any moment and Continue picks up from the last checkpoint. The end of a run frees its slot.

const BattleScreen := preload("res://scripts/battle/battle.gd")
const DemoScreen := preload("res://scripts/battle/demo_battle.gd")
const DrillScreen := preload("res://scripts/battle/drill_battle.gd")
## Bind wounds heals this share of the hero's HP (it was 5 HP when heroes had about 30).
const WOUNDS_SHARE := 0.15
const ITEMS_PER_PAGE := 4 ## the equipment pages' plates

var current: Node = null
var overlay: Node = null ## the pause menu over a battle or the map


func _ready() -> void:
	PixelArt.set_colors(Profile.palette(), Profile.colorblind())
	if Profile.has_name():
		_title()
	else:
		_ask_name(_how_to.bind(0, _title)) # a new player sees How to play first


func _swap(n: Node) -> void:
	_close_overlay()
	if current:
		current.queue_free()
	current = n
	add_child(n)


## options: [label, description, callback, portraits ([unit id, count] pairs, optional)] (see MenuScreen).
func _menu(title: String, body: String, options: Array, art: String = "") -> void:
	Sound.music("camp")
	_swap(MenuScreen.new().setup(title, body, options, art))


# ---------------------------------------------------------------- title and save slots

func _title() -> void:
	RunState.slot = -1
	var opts: Array = []
	var last := SaveGame.latest()
	if last >= 0:
		var m := SaveGame.meta(last)
		opts.append(["Continue", "Slot %d: %s. %s" % [last + 1, m["hero"], _describe(m)], _resume.bind(last)])
	opts.append(["Save slots", "Start a new run, or carry on with another.", _slots])
	opts.append(["How to play", "", _how_to.bind(0, _title)])
	opts.append(["Settings", "", _settings])
	_menu("Records of the\nGrey Kingdoms",
		"A tactical column-battler prototype. Line up your troops into charging attacks and walls, march across a shattered land, and see how far one hero can get.\n\nPlaying as %s." % Profile.player_name(),
		opts, "banners")


## Asked on first launch: the name goes with every save, so playtest reports show who played.
func _ask_name(then: Callable) -> void:
	Sound.music("camp")
	var m := MenuScreen.new().setup("Your name", "Who leads the march? Your name is kept with your saves, so playtest reports can tell the players apart.",
		[["Done", "", _name_done.bind(then)]])
	m.with_field(Profile.player_name(), "Tap here to write your name", Profile.NAME_CHARS, Profile.NAME_MAX)
	_swap(m)


func _name_done(then: Callable) -> void:
	var n := Profile.clean_name(current.field_text)
	if n == "":
		return
	Profile.set_player_name(n)
	then.call()


## How to play (the user, 2026-12-06: a tutorial with animated examples): a page per lesson (Lessons),
## each with a demo that plays itself (DemoBattle). done: where Close on the first page and Done on the
## last lead. From the pause menu it opens over the battle or the map.
func _how_to(page: int, done: Callable, paused: bool = false) -> void:
	var pages := Lessons.PAGES
	var l: Dictionary = pages[page]
	var opts: Array = []
	if page + 1 < pages.size():
		opts.append(["Next: %s" % pages[page + 1]["title"], "", _how_to.bind(page + 1, done, paused)])
	else:
		opts.append(["Done", "", done])
	if page > 0:
		opts.append(["Back", "", _how_to.bind(page - 1, done, paused)])
	else:
		opts.append(["Close", "", done])
	var m := MenuScreen.new().setup(l["title"], l["body"], opts)
	m.with_demo(DemoScreen.new(page), l["view"]).with_note("%d/%d" % [page + 1, pages.size()])
	if paused:
		_show_overlay(m)
	else:
		Sound.music("camp")
		_swap(m)


## Volumes, animation speed, colour-blind mode and the player's name. From the pause menu it opens over
## the screen, without the name (that is changed from the title). The strip of troops at the top shows the
## team colours as they are set. The palette is greyed out while colour-blind mode is on.
func _settings(paused: bool = false) -> void:
	var opts: Array = []
	if not paused:
		opts.append(["Your name: %s" % Profile.player_name(), "Tap to change it.", _ask_name.bind(_settings)])
		var saved := _saved_slots()
		if not saved.is_empty():
			opts.append(["Erase all saves", "%d saved. It asks twice first." % saved.size(),
				_confirm_erase.bind(saved, 1, true)])
	opts.append(["Back", "", _pause_menu if paused else _title])
	var m := MenuScreen.new().setup("Settings", "", opts, "tiles")
	m.with_slider("Music", 0, Profile.VOLUME_STEPS, Profile.volume("music"), _set_volume.bind("music"))
	m.with_slider("Effects", 0, Profile.VOLUME_STEPS, Profile.volume("sfx"), _set_volume.bind("sfx"))
	m.with_slider("Animation speed", 1, Profile.SPEEDS.size(), Profile.speed_step() + 1, _set_speed,
		Profile.SPEED_NAMES)
	m.with_slider("Palette", 1, Profile.PALETTE_NAMES.size(), Profile.palette() + 1, _set_palette,
		Profile.PALETTE_NAMES)
	m.with_slider("Colour-blind", 0, Profile.COLORBLIND_NAMES.size() - 1, Profile.colorblind(),
		_set_colorblind.bind(m), Profile.COLORBLIND_NAMES)
	_palette_off(m)
	if paused:
		_show_overlay(m)
	else:
		Sound.music("camp")
		_swap(m)


## A slider moved: kept for good when the finger lifts.
func _set_volume(v: int, final: bool, key: String) -> void:
	Profile.set_value("settings", key, v, final)
	if key == "music":
		Sound.apply_music_volume()
	else:
		Sound.play("tap", 0.8)


func _set_speed(v: int, final: bool) -> void:
	Profile.set_value("settings", "speed", v - 1, final)
	if current != null and "anim_speed" in current: # a paused battle
		current.anim_speed = Profile.anim_speed()


func _set_palette(v: int, final: bool) -> void:
	Profile.set_value("settings", "palette", v - 1, final)
	_recolor()


func _set_colorblind(v: int, final: bool, m: MenuScreen) -> void:
	Profile.set_value("settings", "colorblind", v, final)
	_palette_off(m)
	_recolor()


func _palette_off(m: MenuScreen) -> void:
	m.slider_off("Palette", "Colour-blind mode" if Profile.colorblind() > 0 else "")


## Team colours redrawn at once, on this page's strip of troops and on the screen under the pause menu.
func _recolor() -> void:
	PixelArt.set_colors(Profile.palette(), Profile.colorblind())
	for n in [current, overlay]:
		if n != null and n is CanvasItem:
			n.queue_redraw()


## "In battle, place 4 of 9. Level 3, HP 22/40. Saved 5 min ago."; the campaign: "Part One: The Town. Level
## 1. Saved just now."
func _describe(m: Dictionary) -> String:
	if m.get("campaign", false):
		return "%s. Level %d. Saved %s." % [m["where"], m["level"], SaveGame.age(int(m.get("saved_at", 0)))]
	var lv := "Level %d, " % int(m["level"]) if m.has("level") else ""
	return "%s, place %d of %d. %sHP %d/%d. Saved %s." % [m["where"], maxi(1, int(m["place"])), m["places"],
		lv, m["hp"], m["max_hp"], SaveGame.age(int(m.get("saved_at", 0)))]


func _slots() -> void:
	var opts: Array = []
	for i in SaveGame.SLOTS:
		var m := SaveGame.meta(i)
		if m.is_empty():
			opts.append(["Slot %d: empty" % (i + 1), "Start the campaign or a quick fight here.", _new_in.bind(i)])
		else:
			opts.append(["Slot %d: %s" % [i + 1, m["hero"]], _describe(m), _slot_menu.bind(i), m.get("army", [])])
	opts.append(["Back", "", _title])
	_menu("Save slots", "", opts)


func _slot_menu(i: int) -> void:
	var m := SaveGame.meta(i)
	if m.is_empty():
		_slots()
		return
	_menu("Slot %d" % (i + 1), "%s. %s" % [m["hero"], _describe(m)], [
		["Continue", "", _resume.bind(i)],
		["Erase this save", "The %s is lost and the slot is free again." % ("campaign" if m.get("campaign", false) else "run"),
			_confirm_erase.bind([i], 1, false)],
		["Back", "", _slots]])


## The slots that hold a save.
func _saved_slots() -> Array:
	var out: Array = []
	for i in SaveGame.SLOTS:
		if not SaveGame.meta(i).is_empty():
			out.append(i)
	return out


## Erasing saves (one slot from its menu, or every save from the settings) asks twice (the user,
## 2026-12-10). The answer that erases is second on the first page and first on the other, so a double tap
## keeps the save.
func _confirm_erase(slots: Array, step: int, from_settings: bool) -> void:
	var one := slots.size() == 1
	var what := ("slot %d" % (slots[0] + 1)) if one else ("all %d saves" % slots.size())
	var back: Callable = _settings if from_settings else _slot_menu.bind(slots[0])
	if step == 1:
		var lines: Array = []
		for i in slots:
			var m := SaveGame.meta(i)
			lines.append("Slot %d: %s. %s" % [i + 1, m.get("hero", "?"), _describe(m)])
		_menu("Erase %s?" % what, "\n".join(lines) + "\n\nThis can't be undone.", [
			["Keep %s" % ("it" if one else "them"), "", back],
			["Erase %s" % ("it" if one else "them"), "", _confirm_erase.bind(slots, 2, from_settings)]])
	else:
		_menu("Are you sure?", "%s will be gone for good." % (what.left(1).to_upper() + what.substr(1)), [
			["Yes, erase %s" % what, "", _erase.bind(slots, from_settings)],
			["No, keep %s" % ("it" if one else "them"), "", back]])


## Erased: back to the slots (now empty), or to the settings.
func _erase(slots: Array, from_settings: bool) -> void:
	for i in slots:
		SaveGame.erase(i)
	if from_settings:
		_menu("Saves erased", "Every save slot is empty.", [["Back", "", _settings]])
	else:
		_slots()


## An empty slot: the campaign (the main game, from Chapter 0) or a quick fight.
func _new_in(i: int) -> void:
	_menu("Slot %d" % (i + 1), "What will you play?", [
		["The campaign", "Chapter 0: Rook's story, which teaches the game.", _start_campaign.bind(i)],
		["Quick fight", "One hero's march across a shattered land, to the Grey Emperor's keep.", _new_run_in.bind(i)],
		["Back", "", _slots]])


func _start_campaign(i: int) -> void:
	RunState.slot = i
	RunState.new_campaign(0, _url_seed())
	_campaign_step()


func _new_run_in(i: int) -> void:
	RunState.slot = i
	_hero_select()


func _resume(i: int) -> void:
	var save := SaveGame.read(i)
	if save.is_empty():
		_slots()
		return
	RunState.load_dict(save["data"])
	RunState.slot = i
	_show_stage()


func _hero_select() -> void:
	var opts: Array = []
	for id in GameData.hero_ids():
		var h := GameData.hero(id)
		var ab: Dictionary = GameData.ABILITIES[h.ability]
		var counts := GameData.slot_counts(h.slots)
		var army: Array = counts.keys().map(func(u): return [u, counts[u] * GameData.SLOT_SIZE])
		for b in h.big:
			army.append([b, h.big[b]])
		opts.append([h.full_name(),
			"HP %d. Passive: %s Ability - %s: %s" % [GameData.hero_hp(1, h.hp_scale), h.passive_desc, ab["name"],
				GameData.ability_desc(h.ability, 1)],
			_start_run.bind(id), army])
	opts.append(["Back", "", _slots])
	_menu("Choose your hero", "", opts)


func _start_run(id: String) -> void:
	if RunState.slot < 0:
		RunState.slot = 0
	RunState.new_run(id, _url_seed())
	_go({"screen": "map"})


# ---------------------------------------------------------------- pause

## The hero panel on the map and in battle opens this over the screen. Progress is already saved.
func _pause() -> void:
	if overlay != null:
		return
	if current.has_method("set_paused"):
		current.set_paused(true)
	_pause_menu()


func _pause_menu() -> void:
	_show_overlay(MenuScreen.new().setup("Paused", "Your progress is saved as you play.", [
		["Resume", "", _unpause],
		["Your hero", "Level, passive, ability, talents and equipment.", _hero_page],
		["How to play", "", _how_to.bind(0, _pause_menu, true)],
		["Settings", "", _settings.bind(true)],
		["Save and quit", "Back to the title. Continue from the same moment later.", _title]]))


## The hero of the run as it stands: level, HP, passive and ability, then its talents and equipment.
func _hero_page() -> void:
	var h := RunState.hero
	var ab: Dictionary = GameData.ABILITIES[h.ability]
	var body := "Level %d.\nPassive: %s\n%s: %s" % [RunState.level, h.passive_desc, ab["name"],
		GameData.ability_desc(h.ability, RunState.level)]
	var tal: Array = RunState.talents.map(func(t): return GameData.talent(t).name)
	var worn: Array = RunState.equip.worn.map(func(e): return GameData.item(e["id"]).name)
	_show_overlay(MenuScreen.new().setup(h.full_name(), body, [
		["Talents (%d)" % tal.size(), ", ".join(tal) if not tal.is_empty() else "One to pick at every level.",
			_list_page.bind("Talents", RunState.talents.map(func(t): return GameData.talent(t)))],
		["Equipment", ", ".join(worn) if not worn.is_empty() else "Nothing worn yet.", _equip_page],
		["Back", "", _pause_menu]]))


## What the hero wears and carries: the slots and affinity points, then the worn items, the belt and the
## pack, each a page. Out of battle a tap wears or takes off; in battle they can only be looked at.
func _equip_page() -> void:
	var q := RunState.equip
	var s := Equipment.slots_at(RunState.level)
	var either := "" if int(s["either"]) == 0 else ", %d for either" % s["either"]
	var body := "Level %d: %d relic slot, %d gear slot%s. Affinity: %d of %d used." % [RunState.level,
		s["relic"], s["gear"], either, q.points_used(), Equipment.points_at(RunState.level)]
	if _in_battle():
		body += " Change it after the battle."
	var names := func(ids: Array) -> String:
		return ", ".join(ids.map(func(id): return GameData.item(id).name)) if not ids.is_empty() else "Empty."
	_show_overlay(MenuScreen.new().setup("Equipment", body, [
		["Worn (%d)" % q.worn.size(), names.call(q.worn.map(func(e): return e["id"])), _items_page.bind("worn", 0)],
		["Belt (%d/%d)" % [q.belt.size(), Equipment.BELT], names.call(q.belt), _items_page.bind("belt", 0)],
		["Pack (%d)" % RunState.pack.size(), names.call(RunState.pack.map(func(e): return e["id"])),
			_items_page.bind("pack", 0)],
		["Back", "", _hero_page]]))



## The worn items, the belt or the pack, a plate each, ITEMS_PER_PAGE at a time.
func _items_page(which: String, from: int) -> void:
	var q := RunState.equip
	var ids: Array = {"worn": q.worn.map(func(e): return e["id"]), "belt": q.belt,
		"pack": RunState.pack.map(func(e): return e["id"])}[which]
	var entries: Array = {"worn": q.worn, "belt": q.belt.map(func(id): return {"id": id}), "pack": RunState.pack}[which]
	var opts: Array = []
	for i in range(from, mini(ids.size(), from + ITEMS_PER_PAGE)):
		var d := GameData.item(ids[i])
		var label := d.name
		if entries[i].has("left"):
			label += " (%d battle%s left)" % [entries[i]["left"], "" if int(entries[i]["left"]) == 1 else "s"]
		var desc := d.desc
		if d.kind != "potion":
			desc += " Affinity %d." % d.affinity
		var tap := _items_page.bind(which, from)
		if not _in_battle():
			match which:
				"worn":
					desc += " Tap to take it off."
					tap = _equip_change.bind(RunState.take_off.bind(i), which, from)
				"belt":
					desc += " Tap to put it in the pack."
					tap = _equip_change.bind(RunState.unbelt.bind(i), which, from)
				"pack":
					var why := q.why_not(ids[i], RunState.level)
					desc += (" " + why) if why != "" else (" Tap to put it on the belt." if d.kind == "potion" else " Tap to wear it.")
					tap = _equip_change.bind(RunState.wear_from_pack.bind(i), which, from)
		opts.append([label, desc, tap])
	if from + ITEMS_PER_PAGE < ids.size():
		opts.append(["More", "", _items_page.bind(which, from + ITEMS_PER_PAGE)])
	opts.append(["Back", "", _equip_page])
	var title: String = {"worn": "Worn", "belt": "Belt", "pack": "Pack"}[which]
	_show_overlay(MenuScreen.new().setup(title, "Nothing here." if ids.is_empty() else "", opts))


## Wears, takes off or moves an item (change), saves, and shows the page again.
func _equip_change(change: Callable, which: String, from: int) -> void:
	change.call()
	RunState.save()
	var n: int = {"worn": RunState.equip.worn.size(), "belt": RunState.equip.belt.size(), "pack": RunState.pack.size()}[which]
	_items_page(which, mini(from, maxi(0, (n - 1) / ITEMS_PER_PAGE * ITEMS_PER_PAGE)))


func _in_battle() -> bool:
	return str(RunState.stage.get("screen", "")) == "battle"


## Talents or relics, a line each: "Masonry: Walls are a quarter stronger."
func _list_page(title: String, defs: Array) -> void:
	var lines: Array = defs.map(func(d): return "%s: %s" % [d.name, d.desc])
	_show_overlay(MenuScreen.new().setup(title, "\n\n".join(lines) if not lines.is_empty() else "None yet.",
		[["Back", "", _hero_page]]))


func _show_overlay(m: Node) -> void:
	_close_overlay()
	overlay = m
	add_child(m)


func _unpause() -> void:
	_close_overlay()
	if current != null and current.has_method("set_paused"):
		current.set_paused(false)


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


# ---------------------------------------------------------------- stages

## Every screen of a run goes through here: the stage is saved, then shown.
func _go(stage: Dictionary) -> void:
	RunState.stage = stage
	if stage.get("screen") == "end":
		SaveGame.erase(RunState.slot) # the run is over: its slot is free again
	else:
		RunState.save()
	_show_stage()


func _show_stage() -> void:
	var st: Dictionary = RunState.stage
	match str(st.get("screen", "map")):
		"battle":
			_show_battle(st)
		"units":
			_show_units(st)
		"pick_slot":
			_show_pick_slot(st)
		"relics":
			_show_relics(st)
		"armourer":
			_show_armourer(st)
		"shrine":
			_show_shrine(st)
		"levelup":
			_show_levelup(st)
		"camp":
			var pot := ""
			if st.has("potion"):
				pot = " The cook brews you a %s%s." % [GameData.item(st["potion"]).name,
					" (in your pack: the belt is full)" if st.get("went") == "pack" else ""]
			_menu("Campfire", "Your company rests. You recover %d HP.%s" % [st["amount"], pot], [["March on", "", _march_on]])
		"end":
			_show_end(st)
		"card":
			_menu(st["title"], st["body"], [["Continue", "", _go.bind(st["next"])]], "banners")
		"scene":
			_show_scene(st)
		"walk":
			_show_walk(st)
		"drill":
			_show_drill(st)
		"war_camp":
			_show_war_camp(st)
		"advance":
			_campaign_next()
		"retreat":
			_show_retreat(st)
		"chapter_end":
			_menu(st["title"], st["body"], [["Back to title", "", _title]], "banners")
		_:
			_show_map()


func _march_on() -> void:
	_go({"screen": "map"})


func _show_map() -> void:
	Sound.music("camp")
	var m := MapScreen.new()
	m.node_selected.connect(_on_node)
	m.menu_requested.connect(_pause)
	_swap(m)


func _on_node(p: Vector2i) -> void:
	RunState.pos = p
	var type: String = RunState.map[p.x][p.y]["type"]
	match type:
		"battle", "elite", "boss":
			_go({"screen": "battle", "type": type, "enemy": RunState.enemy_for(type, p.x)})
		"recruit":
			_go(_units_stage("Recruiting Post", "Fresh volunteers gather under your banner.", 2))
		"rest":
			var amount := int(RunState.max_hp * 0.35)
			RunState.heal(amount)
			var pot := RunState.potion_offer()
			_go({"screen": "camp", "amount": amount, "potion": pot, "went": RunState.take(pot)})
		"armourer":
			_go({"screen": "armourer", "offers": RunState.gear_offers(3)})
		"shrine":
			_go({"screen": "shrine", "offers": RunState.relic_offers(2)})


## A battle starts fresh from its enemy, or resumes from its last checkpoint. A campaign battle names its
## setup in the chapter (Chapters) and starts at full HP.
func _show_battle(st: Dictionary) -> void:
	var b := BattleScreen.new()
	var camp := st.has("campaign")
	var def: Dictionary = Chapters.battle(RunState.campaign.chapter, st["campaign"]) if camp else {}
	var label: String = str(def.get("label", "Battle")) if camp else str(st["type"]).capitalize()
	b.dark[1] = bool(def.get("dark", false))
	var snap: Dictionary = st.get("snapshot", {})
	if snap.is_empty():
		var e: Dictionary = Campaign.enemy(def["enemy"]) if camp else st["enemy"]
		if camp:
			RunState.hp = RunState.max_hp
		var player := BattleSide.new(RunState.hero.name, RunState.mods(), RunState.army_list(),
			RunState.hp, RunState.max_hp, RunState.rng, RunState.hero.ability, RunState.level)
		player.items = RunState.equip.battle_items()
		player.slots = GameData.slot_counts(RunState.slots)
		player.levels = RunState.troop_levels()
		var elv := int(e.get("level", 1))
		var enemy := BattleSide.new(e["name"], e["mods"], e["army"], e["hp"], e["hp"], RunState.rng, e["ability"],
			elv)
		enemy.levels = e["levels"] if e.has("levels") else GameData.troop_levels(GameData.slot_counts(e["army"]).keys(), elv)
		b.setup(player, enemy, label)
	else:
		b.setup(BattleSide.from_dict(snap["sides"][0], RunState.rng),
			BattleSide.from_dict(snap["sides"][1], RunState.rng), label)
		b.resume = snap
	# Bound to this battle: one that was left (Save and quit) may still finish an animation before it is
	# freed, and must not save over the run or end it.
	if camp:
		b.finished.connect(_campaign_battle_done.bind(b))
		b.player_ready.connect(_on_player_ready.bind(b))
	else:
		b.finished.connect(_battle_done.bind(str(st["type"]), b))
	b.checkpoint.connect(_on_checkpoint.bind(b))
	b.menu_requested.connect(_pause)
	Sound.music("battle")
	_swap(b)


func _on_checkpoint(snap: Dictionary, b: Node) -> void:
	if b != current:
		return
	RunState.stage["snapshot"] = snap
	RunState.save()


func _battle_done(won: bool, hp_left: int, type: String, b: Node) -> void:
	if b != current:
		return
	RunState.hp = hp_left
	if not won:
		_go({"screen": "end", "won": false})
		return
	RunState.heal(roundi(float(RunState.mods().get("heal_after", 0.0)) * RunState.max_hp))
	var broke: Array = RunState.equip.after_battle(b.sides[0].items) # potions spent, gear worn
	if type == "boss":
		_go({"screen": "end", "won": true})
		return
	var spoils := _units_stage("Victory!", "Survivors of the field ask to join you.", 1, true)
	if type == "elite":
		var offers := RunState.relic_offers(3)
		if offers.is_empty():
			spoils = _units_stage("Elite defeated!", "Among the spoils you find something of power.", 2)
		else:
			spoils = {"screen": "relics", "title": "Elite defeated!",
				"body": "Among the spoils you find something of power.", "offers": offers}
	if not broke.is_empty():
		spoils["body"] += " Worn out: %s." % ", ".join(broke)
	var up := RunState.gain_levels(int(RunState.LEVELS_FOR.get(type, 0)))
	if up["to"] > up["from"]:
		_go({"screen": "levelup", "up": up, "next": spoils, "picks": up["to"] - up["from"],
			"offers": RunState.talent_offers()})
	else:
		_go(spoils)


## What a hero's new level brings: HP, stronger walls, elites or the champion joining, troops trained,
## and a talent to choose from two (one for each level gained; the offers are rolled with the stage).
func _show_levelup(st: Dictionary) -> void:
	var up: Dictionary = st["up"]
	var offers: Array = st.get("offers", [])
	var talents: Array = []
	for t in offers:
		var d := GameData.talent(t)
		talents.append([d.name, d.desc, _take_talent.bind(t, st)])
	if st.get("again", false): # the second level of two
		_menu("Level %d!" % up["to"], "Two levels: choose one more talent.", talents, "banners")
		return
	var lines: Array = ["%s reaches level %d." % [RunState.hero.name, up["to"]]]
	lines.append("HP +%d (now %d)." % [up["hp"], GameData.hero_hp(up["to"], RunState.hero.hp_scale)])
	if GameData.wall_hp(up["to"]) > GameData.wall_hp(up["from"]):
		lines.append("Walls are stronger: %d." % GameData.wall_hp(up["to"]))
	for j in up["joined"]:
		var n: String = GameData.unit(j[0]).name
		lines.append(("A %s joins your army." % n) if int(j[1]) == 1 else ("%d %ss join your army." % [j[1], n]))
	if int(up["troops"]) > 0:
		lines.append("Your troops train to level %d." % up["troops"])
	var ab: String = RunState.hero.ability
	if GameData.ability_power(ab, up["to"]) > GameData.ability_power(ab, up["from"]):
		lines.append("%s grows: %s" % [GameData.ABILITIES[ab]["name"], GameData.ability_desc(ab, up["to"])])
	if talents.is_empty(): # every talent taken
		_menu("Level %d!" % up["to"], " ".join(lines), [["Continue", "", _go.bind(st["next"]), up["joined"].duplicate()]],
			"banners")
		return
	lines.append("Choose a talent:")
	_menu("Level %d!" % up["to"], " ".join(lines), talents, "banners")


func _take_talent(t: String, st: Dictionary) -> void:
	RunState.talents.append(t)
	var nx: Dictionary = st.duplicate(true)
	nx["picks"] = int(st.get("picks", 1)) - 1
	nx["offers"] = RunState.talent_offers() if nx["picks"] > 0 else []
	nx["again"] = true
	_go(nx if not nx["offers"].is_empty() else st["next"])


func _show_end(st: Dictionary) -> void:
	if st.get("won", false):
		_menu("Victory!", "The Grey Emperor is broken. The march is won.", [["Back to title", "", _title]],
			"banners")
	else:
		_menu("Defeat", "Your banner falls. The run is over.", [["Back to title", "", _title]])


## Every core slot gives the same number of units (GameData.SLOTS), so troops join as a Muster (count
## more in every slot) or retrain one slot as a new troop. The offers are rolled here, once.
## An ordinary battle's spoils also offer a potion.
func _units_stage(title: String, body: String, count: int, potion: bool = false) -> Dictionary:
	return {"screen": "units", "title": title, "body": body, "count": count, "offers": RunState.unit_offers(2),
		"potion": RunState.potion_offer() if potion else ""}


func _show_units(st: Dictionary) -> void:
	var count: int = st["count"]
	var opts: Array = []
	if RunState.can_muster(count):
		opts.append(["Muster: +%d in every slot" % count,
			"%d more of each troop you lead." % count, _muster.bind(count),
			RunState.slots.map(func(u): return [u, 0])])
	for uid in st["offers"]:
		var d := GameData.unit(uid)
		var lv := GameData.troop_level(uid, RunState.level)
		opts.append(["Retrain a slot as %s" % d.name,
			"%s  (ATK %d, HP %d, charge %d)" % [d.desc, GameData.stat(uid, "atk", lv), GameData.stat(uid, "hp", lv),
				d.charge],
			_go.bind({"screen": "pick_slot", "uid": uid, "from": st}), [[uid, 0]]])
	if str(st.get("potion", "")) != "":
		var pd := GameData.item(st["potion"])
		opts.append(["Take a %s" % pd.name, pd.desc + (" (The belt is full: it goes in your pack.)"
			if RunState.equip.belt.size() >= Equipment.BELT else ""), _take_item.bind(st["potion"])])
	opts.append(["Bind wounds", "Heal %d HP instead." % _wounds(), _bind_wounds])
	_menu(st["title"], st["body"] + "  (Army %d / %d)" % [RunState.army_size(), RunState.ARMY_CAP], opts)


func _wounds() -> int:
	return maxi(1, roundi(RunState.max_hp * WOUNDS_SHARE))


func _bind_wounds() -> void:
	RunState.heal(_wounds())
	_march_on()


func _show_pick_slot(st: Dictionary) -> void:
	var uid: String = st["uid"]
	var opts: Array = []
	var name_ := GameData.unit(uid).name
	for i in RunState.slots.size():
		var old: String = RunState.slots[i]
		var after: Array = RunState.slots.duplicate()
		after[i] = uid
		var note := ""
		match after.count(uid):
			2: note = " In two slots, %s get only half the empowered bonus." % name_
			3: note = " In every slot, %s can't be empowered." % name_
		opts.append(["Replace your %s" % GameData.unit(old).name,
			"%d %s become %s.%s" % [RunState.per_slot, GameData.unit(old).name, name_, note],
			_retrain.bind(i, uid), [[old, RunState.per_slot]]])
	if st.has("from"):
		opts.append(["Back", "", _go.bind(st["from"])])
	_menu("Retrain", "Which troop makes way for the %s?" % name_, opts)


func _muster(count: int) -> void:
	RunState.muster(count)
	_march_on()


func _retrain(slot: int, uid: String) -> void:
	RunState.retrain(slot, uid)
	_march_on()


func _show_relics(st: Dictionary) -> void:
	var opts: Array = []
	for r in st["offers"]:
		var d := GameData.item(r)
		opts.append([d.name, d.desc, _take_relic.bind(r, 0)])
	_menu(st["title"], st["body"], opts)


## A relic is worn if a slot and the affinity allow, else it goes in the pack (Your hero, Equipment).
func _take_relic(r: String, cost: int) -> void:
	RunState.hp = maxi(1, RunState.hp - cost)
	RunState.take(r)
	_march_on()


func _take_item(id: String) -> void:
	RunState.take(id)
	_march_on()


func _show_armourer(st: Dictionary) -> void:
	var opts: Array = []
	for id in st["offers"]:
		var d := GameData.item(id)
		opts.append(["Take the %s" % d.name, "%s Lasts %d battles. Affinity %d." % [d.desc, d.durability, d.affinity],
			_take_item.bind(id)])
	opts.append(["Leave", "", _march_on])
	_menu("Armourer", "A smith by the road offers you one piece of kit. It wears out as you fight.", opts)


func _show_shrine(st: Dictionary) -> void:
	var opts: Array = []
	for r in st["offers"]:
		var d := GameData.item(r)
		opts.append(["Take the %s (costs 6 HP)" % d.name, d.desc, _take_relic.bind(r, 6)])
	opts.append(["Leave it be", "", _march_on])
	_menu("Forgotten Shrine", "An old altar hums. Its gifts are paid for in blood.", opts)


# ---------------------------------------------------------------- the campaign

## The campaign's current step (Chapters), as a stage: saved, then shown.
func _campaign_step() -> void:
	var c: Campaign = RunState.campaign
	var s := c.current()
	match str(s.get("kind", "end")):
		"card":
			if s.has("part"):
				c.part = s["part"]
			_go({"screen": "card", "title": s["title"], "body": s.get("body", ""), "next": {"screen": "advance"}})
		"scene":
			_go({"screen": "scene", "id": s["id"]})
		"walk":
			_go({"screen": "walk"})
		"drill":
			_go({"screen": "drill", "id": s["id"]})
		"camp":
			_go({"screen": "war_camp", "id": s["id"]})
		"hero":
			_hero_step(s)
		"battle":
			_go({"screen": "battle", "campaign": s["id"]})
		_:
			_go({"screen": "chapter_end", "title": s.get("title", "The end"), "body": s.get("body", "")})


## The step is done: on to the next. (Saved as an "advance" stage first, so a save made in between moves on
## once when it is loaded.)
func _campaign_next() -> void:
	RunState.campaign.step += 1
	_campaign_step()


## The hero as the story finds them: the army set, then the level screen if levels were gained (a talent
## pick for each), or a card if only the army grew. Every step starts at full HP.
func _hero_step(s: Dictionary) -> void:
	var raised := 0
	for id in s.get("troops", {}):
		if int(s["troops"][id]) > RunState.campaign.troop_level(id):
			raised = maxi(raised, int(s["troops"][id]))
	var joined: Array = RunState.set_army(s)
	var up: Dictionary = RunState.gain_levels(maxi(0, int(s.get("level", RunState.level)) - RunState.level))
	up["joined"] = joined
	up["troops"] = raised
	RunState.hp = RunState.max_hp
	var next := {"screen": "advance"}
	if up["to"] > up["from"]:
		_go({"screen": "levelup", "up": up, "next": next, "picks": up["to"] - up["from"],
			"offers": RunState.talent_offers()})
	elif not joined.is_empty() or raised > 0:
		var lines: Array = []
		for j in joined:
			var n: String = GameData.unit(j[0]).name
			lines.append(("A %s joins your army." % n) if int(j[1]) == 1 else ("%d %ss join your army." % [j[1], n]))
		if raised > 0:
			lines.append("Your troops train to level %d." % raised)
		_go({"screen": "card", "title": "Your army grows", "body": " ".join(lines), "next": next})
	else:
		_go(next)


## A talk scene, then the next step; one heard on a walk ("next") goes back to the walk.
func _show_scene(st: Dictionary) -> void:
	Sound.music("camp")
	var t := TalkScreen.new().setup(Chapters.scene(RunState.campaign.chapter, st["id"]))
	t.finished.connect(_go.bind(st.get("next", {"screen": "advance"})))
	_swap(t)


## A walk through a town (TownScreen) to the place the step names. Places on the way with a scene not yet
## heard show a speech mark; Rook keeps his spot in the town between walks (the "at_<town>" flag).
func _show_walk(_st: Dictionary) -> void:
	Sound.music("camp")
	var c: Campaign = RunState.campaign
	var s := c.current()
	var town := str(s["town"])
	var heard: Array = c.flags.get("heard", [])
	var extras: Array = []
	for k in s.get("extras", {}):
		if not heard.has(s["extras"][k]):
			extras.append(k)
	var w := TownScreen.new().setup(town, str(c.flags.get("at_" + town, "")), str(s["to"]), str(s.get("goal", "")),
		extras)
	w.arrived.connect(_on_arrived.bind(w))
	w.menu_requested.connect(_pause)
	_swap(w)


func _on_arrived(place: String, w: Node) -> void:
	if w != current:
		return
	var c: Campaign = RunState.campaign
	var s := c.current()
	var town := str(s["town"])
	c.flags["at_" + town] = TownData.TOWNS[town]["places"][place]["door"]
	if place == str(s["to"]):
		_go({"screen": "advance"})
		return
	var scene_id := str(s.get("extras", {}).get(place, ""))
	var heard: Array = c.flags.get("heard", [])
	if scene_id != "" and not heard.has(scene_id):
		c.flags["heard"] = heard + [scene_id]
		_go({"screen": "scene", "id": scene_id, "next": {"screen": "walk"}})
	else:
		RunState.save() # where he stands


## A camp on the war road (Chapters, "camp" steps): the war chest's gold buys troop training (a whole core
## troop type a level), potions and gear, a page each; then the Company marches on. A purchase is saved at
## once, and the stage keeps the page and a note of what was bought.
func _show_war_camp(st: Dictionary) -> void:
	var c: Campaign = RunState.campaign
	var def := Chapters.camp(c.chapter, str(st["id"]))
	var chest := "War chest: %d gold." % c.gold
	var note := (str(st["note"]) + " ") if st.has("note") else ""
	var page := str(st.get("page", ""))
	var home := {"screen": "war_camp", "id": st["id"]}
	var opts: Array = []
	match page:
		"drill":
			var seen := {}
			for id in RunState.slots:
				if seen.has(id):
					continue
				seen[id] = true
				var lv := c.troop_level(id)
				var name_ := _plural(GameData.unit(id).name)
				if lv >= int(def.get("max_troop", 1)):
					opts.append(["%s: level %d" % [name_, lv], "As far as the drill-master can take them here.",
						_go.bind(st), [[id, 0]]])
					continue
				var cost := Campaign.troop_price(lv + 1)
				var stats := "ATK %d to %d, HP %d to %d." % [int(GameData.stat(id, "atk", lv)), int(GameData.stat(id, "atk", lv + 1)),
					int(GameData.stat(id, "hp", lv)), int(GameData.stat(id, "hp", lv + 1))]
				opts.append(["Train %s to level %d: %d gold" % [name_, lv + 1, cost],
					stats if cost <= c.gold else "Not enough gold. " + stats, _buy_troop.bind(id, cost, st), [[id, 0]]])
			opts.append(["Back", "", _go.bind(home)])
			_menu("The drill-master", note + chest + " Training raises every soldier of a kind, in every battle to come.", opts)
		"potions", "gear":
			for id in def.get(page, []):
				var d := GameData.item(id)
				var cost := Campaign.item_price(id)
				var desc := d.desc + ((" Lasts %d battles. Affinity %d." % [d.durability, d.affinity]) if d.kind == "gear" else "")
				if d.kind == "gear" and RunState.holds(id):
					opts.append(["%s: yours" % d.name, desc, _go.bind(st)])
				elif cost > c.gold:
					opts.append(["%s: %d gold" % [d.name, cost], "Not enough gold. " + desc, _go.bind(st)])
				else:
					opts.append(["%s: %d gold" % [d.name, cost], desc, _buy_item.bind(id, cost, st)])
			opts.append(["Back", "", _go.bind(home)])
			if page == "potions":
				_menu("The quartermaster", note + chest + " Potions ride on your belt (3) and are used from the satchel in battle.", opts)
			else:
				_menu("The armourer", note + chest + " Gear is worn in a slot and wears out: each battle uses one of its lives.", opts)
		_:
			opts.append(["The drill-master", "Train a troop type: every soldier of it hits harder.",
				_go.bind({"screen": "war_camp", "id": st["id"], "page": "drill"})])
			if not def.get("potions", []).is_empty():
				opts.append(["The quartermaster", "Potions for your satchel.",
					_go.bind({"screen": "war_camp", "id": st["id"], "page": "potions"})])
			if not def.get("gear", []).is_empty():
				opts.append(["The armourer", "Gear for a captain, that wears out in battle.",
					_go.bind({"screen": "war_camp", "id": st["id"], "page": "gear"})])
			opts.append(["March on", "", _go.bind({"screen": "advance"})])
			_menu(str(def["title"]), note + str(def.get("body", "")) + " " + chest, opts, "banners")


func _buy_troop(id: String, cost: int, st: Dictionary) -> void:
	var c: Campaign = RunState.campaign
	if cost > c.gold:
		return
	c.gold -= cost
	c.raise_troops({id: c.troop_level(id) + 1})
	var nx := st.duplicate()
	nx["note"] = "The %s drill until dusk: level %d." % [_plural(GameData.unit(id).name), c.troop_level(id)]
	_go(nx)


func _buy_item(id: String, cost: int, st: Dictionary) -> void:
	var c: Campaign = RunState.campaign
	if cost > c.gold:
		return
	c.gold -= cost
	var nx := st.duplicate()
	nx["note"] = "You buy the %s.%s" % [GameData.item(id).name, _went(RunState.take(id))]
	_go(nx)


## Where an item the hero was given went (RunState.take), for the note after.
func _went(where: String) -> String:
	match where:
		"worn":
			return " You wear it."
		"belt":
			return " It goes on your belt."
	return " It goes in your pack (Your hero, from the pause menu)."


static func _plural(name_: String) -> String:
	return "Men-" + name_.trim_prefix("Man-") if name_.begins_with("Man-") else name_ + "s"


## A drill (DrillBattle): nothing in it is saved, so a resumed drill starts over.
func _show_drill(st: Dictionary) -> void:
	var d := DrillScreen.new(Chapters.drill(RunState.campaign.chapter, st["id"]))
	d.finished.connect(_drill_done.bind(d))
	d.menu_requested.connect(_pause)
	Sound.music("battle")
	_swap(d)


func _drill_done(_won: bool, _hp: int, d: Node) -> void:
	if d == current:
		_go({"screen": "advance"})


## Won: the gold and levels it gives, then on. Lost: no game over in the campaign; the company falls back and
## the battle is offered again, as if it hadn't been fought (potions used in it come back).
func _campaign_battle_done(won: bool, hp_left: int, b: Node) -> void:
	if b != current:
		return
	var id: String = RunState.stage["campaign"]
	var def := Chapters.battle(RunState.campaign.chapter, id)
	if not won:
		RunState.hp = RunState.max_hp
		_go({"screen": "retreat", "id": id})
		return
	RunState.hp = hp_left
	var broke: Array = RunState.equip.after_battle(b.sides[0].items)
	var next := {"screen": "advance"}
	var lv := int(def.get("levels", 0))
	if lv > 0:
		var up: Dictionary = RunState.gain_levels(lv)
		if up["to"] > up["from"]:
			next = {"screen": "levelup", "up": up, "next": next, "picks": up["to"] - up["from"],
				"offers": RunState.talent_offers()}
	var gold := int(def.get("gold", 0))
	var given: Array = def.get("give", [])
	if gold > 0 or not broke.is_empty() or not given.is_empty():
		RunState.campaign.gold += gold
		var body := ("The spoils come to %d gold (%d in the war chest)." % [gold, RunState.campaign.gold]) if gold > 0 else ""
		for it in given:
			body += " Among them: the %s. %s%s" % [GameData.item(it).name, GameData.item(it).desc, _went(RunState.take(it))]
		if not broke.is_empty():
			body += " Worn out: %s." % ", ".join(broke)
		next = {"screen": "card", "title": "Victory!", "body": body.strip_edges(), "next": next}
	_go(next)


func _show_retreat(st: Dictionary) -> void:
	var def := Chapters.battle(RunState.campaign.chapter, st["id"])
	_menu("Retreat", str(def.get("lost", "Your company falls back to regroup.")),
		[["Try again", "", _go.bind({"screen": "battle", "campaign": st["id"]})]])


## A scene that cuts into a campaign battle when the player's turn of its number begins, once (the stage
## keeps the ones "seen", so a resumed battle doesn't play it again). The battle waits under it.
func _on_player_ready(n: int, b: Node) -> void:
	if b != current or overlay != null:
		return
	var st: Dictionary = RunState.stage
	var evs: Array = Chapters.battle(RunState.campaign.chapter, st["campaign"]).get("events", [])
	var seen: Array = st.get("seen", [])
	var heard: Array = RunState.campaign.flags.get("heard", [])
	for i in evs.size():
		var ev: Dictionary = evs[i]
		if seen.has(i) or (ev.get("once", false) and heard.has(ev["scene"])) or not _event_due(ev, n, b.sides[1]):
			continue
		if ev.get("once", false): # heard in one battle, not cut into the next
			RunState.campaign.flags["heard"] = heard + [ev["scene"]]
		var does := str(ev.get("do", ""))
		if does == "": # a scene that does something is marked once it has: a save made under it plays it again
			seen.append(i)
			st["seen"] = seen
			RunState.save()
		b.set_paused(true)
		var t := TalkScreen.new().setup(Chapters.scene(RunState.campaign.chapter, ev["scene"]))
		t.finished.connect(_event_done.bind(b, i, does))
		_show_overlay(t)
		return


## Whether a battle's event (Chapters, "events") is due as the player's turn n begins, the foe as it stands.
func _event_due(ev: Dictionary, n: int, foe: BattleSide) -> bool:
	var from := int(ev.get("turn", 1))
	match str(ev.get("when", "turn")):
		"foe_elite":
			return n >= from and not foe.charging_soon(99, false).is_empty()
		"foe_champion":
			return n >= from and not foe.charging_soon(99, false, true).is_empty()
		"foe_strikes":
			return (n >= from and not foe.charging_soon(1, false).is_empty()) \
				or (ev.has("late") and n >= int(ev["late"]) and not foe.charging_soon(99, true).is_empty())
	return n == from


func _event_done(b: Node, i: int, does: String) -> void:
	_close_overlay()
	if b != current:
		return
	b.set_paused(false)
	if does == "stand":
		var st: Dictionary = RunState.stage
		st["seen"] = st.get("seen", []) + [i]
		b.stand("Hadrik stands in its way!")


## On the web build, "?seed=1234" in the URL makes a run repeatable (handy for bug reports).
func _url_seed() -> int:
	if not OS.has_feature("web"):
		return 0
	var q := str(JavaScriptBridge.eval("window.location.search", true))
	for part in q.trim_prefix("?").split("&"):
		if part.begins_with("seed="):
			return part.trim_prefix("seed=").to_int()
	return 0
