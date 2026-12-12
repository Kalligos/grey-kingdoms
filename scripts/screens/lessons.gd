class_name Lessons
extends RefCounted
## The How to play pages (the user, 2026-12-06: a tutorial with animated examples). Each page has a short
## text and a demo: a battle that plays itself (DemoBattle) with the real rules and the real battle view,
## a finger making the moves. This file says what each page shows: its text, which strips of the battle
## screen the demo shows, how both boards start and the finger's moves. It names no autoloads, so the
## rules tests can check that every lesson still does what its text says (test_rules.gd).
##
## Boards: one list per column, front first; "wall" is a wall, "spear0" is a Spearman of colour 0 (0 crimson, 1 azure,
## 2 verdant). A champion goes in its left column and takes the next one too. Matches on the starting
## boards form at once (a page can start with banners); "turns" and "enemy_turns" set their timers.
## Steps: ["drag", from column, to column] moves the back unit; ["dismiss", column, index] drags a piece
## onto the enemy's side; ["tap", "reinforce" | "ability" | "end"] presses a button; ["say", text] shows
## a caption in the status line; ["wait", ms].

## Strips of the 180x320 battle screen, [top, bottom] in art pixels, shown stacked.
const ENEMY_HERO := [1, 40] ## the enemy hero's panel, and the strip where the damage it takes shows
const CLASH := [105, 216] ## the enemy's two front rows, the status line and your three front rows
const CLASH4 := [105, 236] ## the same with your fourth row
const ROWS4 := [146, 236] ## the status line and your four front rows
const ROWS6 := [146, 276] ## the status line and your whole board
const BUTTONS := [298, 320] ## Reinforce, your hero's power, Satchel, End turn
const HERO := [276, 320] ## your hero's panel and the buttons

const PAGES := [
	{"title": "Moving troops",
		"body": "Your troops stand in columns facing the enemy. Drag the unit at the back of a column onto another column. Each move uses one of your 3 actions a turn (the gold pips).",
		"view": [ROWS4, BUTTONS],
		"player": [["spear0", "archer1"], ["rider2", "shield0"], ["mystic1"], ["brute2", "spear1"],
			["archer0", "rider1"], ["shield2"], ["mystic0", "brute1"], ["spear2"]],
		"enemy": [["rider1"], ["spear2", "archer0"], [], ["mystic2"], ["brute0", "spear1"], [], ["archer2"], ["shield1"]],
		"steps": [["drag", 4, 2], ["drag", 6, 5], ["drag", 7, 4]]},
	{"title": "Banners",
		"body": "Three units of one colour in a column form a banner, which charges when its timer runs out. Three of a kind fight harder (gold trim), two of a kind as that troop, three different as militia.",
		"view": [ROWS4],
		"mods": {"actions": 3},
		"player": [["spear0", "spear0"], ["archer1", "rider1"], ["spear2", "archer2"], ["brute0"],
			["shield1", "spear0"], ["mystic2", "archer1"], ["rider2"], ["shield0"]],
		"enemy": [[], [], [], [], [], [], [], []],
		"steps": [["drag", 4, 0], ["say", "Three Spearmen: empowered"], ["drag", 5, 1],
			["say", "Two Archers: archers"], ["drag", 6, 2], ["say", "All different: militia"]]},
	{"title": "The charge",
		"body": "Every timer counts down when your turn starts. At zero the banner charges up its column and breaks what stands in its way. The power it has left hits the enemy hero.",
		"view": [ENEMY_HERO, CLASH, BUTTONS],
		"player": [["archer1"], ["rider2", "mystic1"], [], ["spear0", "spear0", "spear0"], [], ["brute2"],
			["shield1", "archer0"], []],
		"turns": 1,
		"enemy": [["spear0"], [], ["brute1"], ["rider1", "spear2"], [], ["archer2", "mystic0"], [], ["rider0"]],
		"steps": [["tap", "end"]]},
	{"title": "Walls",
		"body": "Three units of one colour side by side in a row turn into walls. Walls move to the front and take the enemy's charges: a charge must break them before it reaches the troops behind.",
		"view": [CLASH, BUTTONS],
		"mods": {"actions": 3},
		"player": [["mystic2"], ["spear1"], ["spear0", "archer1"], ["rider2", "mystic1"], ["shield0"], [],
			["brute2", "archer1"], []],
		"enemy": [["spear0"], [], ["brute1"], ["shield2", "shield2", "rider2"], ["mystic0"], [], ["rider1"], []],
		"enemy_turns": 1, # not Archers: their Volley flies over walls
		"steps": [["drag", 6, 4], ["say", "Three in a row: walls"], ["wait", 500], ["tap", "end"]]},
	{"title": "Cascades",
		"body": "Drag a unit onto the enemy's side to dismiss it, and the units behind move up. Every match that sets off is a cascade: an extra action. Dismissed units return to your reserve.",
		"view": [CLASH4, BUTTONS],
		"player": [["rider2"], [], ["spear0", "archer1", "spear0", "spear0"], [], ["mystic1", "brute2"], [],
			["shield1"], []],
		"enemy": [[], ["spear1"], [], ["archer0"], [], ["brute2"], [], []],
		"steps": [["dismiss", 2, 1]]},
	{"title": "Linked charges",
		"body": "Banners of one colour that will strike on the same turn are linked: a chain instead of the hourglass. They charge together, and each hits 25% harder.",
		"view": [ENEMY_HERO, CLASH, BUTTONS],
		"mods": {"actions": 3},
		"player": [["spear0"], ["archer1", "archer1"], ["archer1", "mystic1"], ["rider2"], [],
			["shield0", "archer1"], ["brute2", "archer1"], []],
		"enemy": [[], ["spear0"], ["rider2"], [], ["mystic1"], [], ["brute0"], []],
		"steps": [["drag", 5, 1], ["drag", 6, 2], ["say", "Same colour, same timer: linked"], ["wait", 500],
			["tap", "end"]]},
	{"title": "Fusion",
		"body": "A new banner made right behind a charging banner of its colour fuses into it: the front banner keeps its timer and gains the new one's power. Rare, but worth setting up.",
		"view": [ROWS6],
		"mods": {"actions": 3},
		"player": [["archer1"], ["mystic2", "rider1"], [], ["spear0", "spear0", "spear0", "spear0", "spear0"], [],
			["rider2", "spear0"], ["brute1"], []],
		"enemy": [[], [], [], [], [], [], [], []],
		"steps": [["drag", 5, 3]]},
	{"title": "Big troops",
		"body": "Elites and champions charge when two units of their colour stand right behind them (a champion needs two behind each half). They start at half power and grow until they strike.",
		"view": [ROWS4],
		"mods": {"actions": 3},
		"player": [["spear1"], ["knight2", "rider2"], [], [], ["shield1", "archer2"],
			["destrier0", "spear0", "archer0"], ["rider0"], ["mystic0"]],
		"enemy": [[], [], [], [], [], [], [], []],
		"steps": [["drag", 4, 1], ["say", "An elite charges"], ["drag", 7, 6], ["say", "A champion charges"]]},
	{"title": "Your hero",
		"body": "Reinforce brings back units from your reserve. Strikes fill the bar under your hero; when it is full, tap your hero's power. Bring the enemy hero to 0 HP to win.",
		"view": [CLASH, HERO],
		"ability": "bash",
		"meter": "full",
		"reserve": ["spear", "spear", "archer", "archer", "rider", "mystic", "shield"],
		"player": [["spear1"], ["wall"], [], ["archer0", "rider2"], ["wall"], [], ["wall", "mystic1"], []],
		"enemy": [[], ["spear0"], [], [], ["brute1", "archer1"], [], ["rider2"], []],
		"steps": [["wait", 300], ["tap", "reinforce"], ["say", "Reinforcements"], ["tap", "ability"],
			["say", "Shield Bash"]]},
]


## The page's two sides, [yours, the enemy's], as its demo starts.
static func sides(i: int) -> Array:
	return build(PAGES[i], 1000 + i)


## The two sides, [yours, the enemy's], of a set board in a page's format (the campaign's drills use it too):
## "player", "enemy", "reserve", "mods", "ability", "meter", "turns", "enemy_turns", and "hp" ([yours, theirs],
## 30 each if missing).
static func build(page: Dictionary, seed_value: int, names: Array = ["Your hero", "The enemy"]) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var hp: Array = page.get("hp", [30, 30])
	var me := BattleSide.new(names[0], page.get("mods", {}), page.get("reserve", []), hp[0], hp[0], rng,
		page.get("ability", ""))
	var foe_rng := RandomNumberGenerator.new()
	foe_rng.seed = seed_value + 1000
	var foe := BattleSide.new(names[1], {}, [], hp[1], hp[1], foe_rng)
	_fill(me, page["player"])
	_fill(foe, page["enemy"])
	if page.get("meter", "") == "full":
		me.meter = me.meter_max()
	me.resolve()
	foe.resolve()
	for k in [["turns", me], ["enemy_turns", foe]]:
		if page.has(k[0]):
			for e in (k[1] as BattleSide).pieces():
				if e[1]["kind"] == "formation":
					e[1]["turns"] = int(page[k[0]])
	return [me, foe]


## Two banners of a side are linked, as the battle shows them: same colour, same timer (they will strike
## together).
static func linked(s: BattleSide) -> bool:
	var seen := {}
	for e in s.pieces():
		var p: Dictionary = e[1]
		if p["kind"] == "formation":
			var k := "%d:%d" % [p["color"], p["turns"]]
			if seen.has(k):
				return true
			seen[k] = true
	return false


## A drill's beat after an event (DrillBattle, Chapters): the next one if the event is the one the beat
## waits for, -1 if it is the drill's fail event, else the same beat.
static func next_beat(drill: Dictionary, beat: int, e: String) -> int:
	if e == str(drill.get("fail", "")):
		return -1
	var beats: Array = drill["beats"]
	return beat + 1 if beat < beats.size() - 1 and str(beats[beat].get("until", "")) == e else beat


static func _fill(s: BattleSide, cols: Array) -> void:
	for c in cols.size():
		for spec in cols[c]:
			if spec == "wall":
				s.columns[c].append(s._new_wall([]))
				continue
			var p := s.new_unit(str(spec).left(-1), int(str(spec).right(1)))
			if BattleSide.is_wide(p):
				s._drop(p, c)
			else:
				s.columns[c].append(p)
