class_name PixelArt
extends RefCounted
## Woodcut pixel art for the battle screen: palette, sprites and pixel fonts, all defined in code
## (no image files) and baked into small cached textures.
##
## The battle screen is drawn on a 144x256 art-pixel grid, scaled SCALE times to the 720x1280
## design size. Style: black ink lines over colour washes, hatched shading, paper boards.
## Every sprite and both fonts are original.

const SCALE := 5

# ---------------------------------------------------------------- palette ("Deep pigments")
const INK := Color("#1b1611")
const PAPER := Color("#f6efdb")
const GOLD := Color("#d9b24f")
## Team washes: crimson (brazilwood), azure (ultramarine), verdant (malachite).
const TEAM := [Color("#b3323b"), Color("#3566b8"), Color("#2e8650")]
const BG := Color("#cbbd98")
const BOARD := [Color("#efe5c8"), Color("#e5d6b1")] ## player, enemy
const GRAIN := [Color("#ddd0aa"), Color("#d4c39b")]
const STONE := Color("#ece2c6")
const PANEL := Color("#f3ead0")
const RUBRIC := Color("#b4452f")
const HP := Color("#b4452f")
const HP_BG := Color("#d6c8a2")
const HP_TEXT := Color("#fbf5e4")
const METER := Color("#4f78ab")
const BTN_OFF := Color("#a7997a")
const NUM := Color("#fbf5e4")
const SELECT := Color("#b4452f")


static func light(c: int) -> Color:
	return (TEAM[c] as Color).lerp(PAPER, 0.35)


static func dark(c: int) -> Color:
	return (TEAM[c] as Color).lerp(INK, 0.3)


# ---------------------------------------------------------------- sprites
## Unit figures, 13x13, drawn at +1,+1 on a 15x15 tile (elites 13x29, champions 29x29).
## o ink outline, w cloth (team wash), m steel, g gold, s skin, d wood/leather, h horse coat.
const FIG := {
	"spear": [
		"..........m..",
		".....o...mmm.",
		"....omo...m..",
		"...ommmo..d..",
		"...ommmo..d..",
		"...osmso..d..",
		"....oso...d..",
		"oooowwwoo.d..",
		"oggowwwwwsd..",
		"ogmowwwwo.d..",
		".ogowwwwo.d..",
		"..o.owwwo.d..",
		"....oo.oo.d..",
	],
	"archer": [
		"..d..........",
		".dm...ooo..g.",
		".dm..odddo.g.",
		"d.m..osssodd.",
		"d.m...oso.dd.",
		"dswwwwwwwodd.",
		"d.m.owwwwodd.",
		"d.m.owwwwod..",
		".dm.owgwwo...",
		".dm.owwwwo...",
		"..d..owwo....",
		".....o..o....",
		"....oo..oo...",
	],
	"brute": [
		"..o.....o.dm.",
		"..om...mo.dmm",
		"...ommmo..dmm",
		"...osmso..dmm",
		"...odddo..dm.",
		".ooowwwoood..",
		"owwwwwwwwsd..",
		"owwwwwwwwod..",
		"owwmmmmwwod..",
		".owwwwwwwod..",
		"..owwowwo.d..",
		"..owo.owo.d..",
		".ooo..ooo.d..",
	],
	"shield": [
		".....ooo.....",
		"....ommmo....",
		"....osmso....",
		"..ooooooooo..",
		"..ogggggggo..",
		"..ogwwwwwgo..",
		"..ogwwmwwgo..",
		"..ogwmmmwgo..",
		"..ogwwmwwgo..",
		"..ogwwwwwgo..",
		"..ogggggggo..",
		"..ooooooooo..",
		"...oo...oo...",
	],
	"man_at_arms": [ # plate, a visored helm and a poleaxe
		"..........m..",
		"....ooo...mmm",
		"...ommmo.mmmm",
		"...ooooo..dmm",
		"...ommmo..d..",
		".oomwwwmood..",
		"ommmwwwmmsd..",
		"omowwgwwo.d..",
		"omowgggwo.d..",
		"omowwgwwo.d..",
		".o.ommmmo.d..",
		"...omomo..d..",
		"..ooo.ooo.d..",
	],
	"rider": [
		"...ooo.......",
		"..ommmo...oo.",
		"..osmso..ohho",
		"..owwwo..ohho",
		"..owwwo.oohho",
		"..owswo.ohhoo",
		"oooodoooohho.",
		"dohhdhhhhhho.",
		"dohhhhhhhhho.",
		"d.ohhhhhhho..",
		"..oo....oo...",
		"..oo....oo...",
		"..oo.....oo..",
	],
	"mystic": [
		"..........g..",
		".........gwg.",
		"..........g..",
		".....o....d..",
		"....odo...d..",
		"...odddo..d..",
		"...ossso..d..",
		"..owwwwwosd..",
		"..owwgwwo.d..",
		".owwwgwwwod..",
		".owwwgwwwod..",
		".owwwgwwwod..",
		".ooooooooood..",
	],
	# Elites: 13x29, drawn at +1,+1 on a 15x31 tile (2 cells).
	"warden": [ # armoured halberdier: great helm, crossed tabard, mail
		"...........m.",
		"...........m.",
		"........ommd.",
		".......ommmdo",
		".......ommmd.",
		"........oomd.",
		"....ooo....d.",
		"...ommmo...d.",
		"..ommmmmo..d.",
		"..ooooooo..d.",
		"..ommmmmo..d.",
		"...ommmo...d.",
		".ooooooooo.d.",
		"ommowwwommod.",
		"ommwwgwwmmsd.",
		".oowgggwoo.d.",
		"..owwgwwo..d.",
		"..owwgwwo..d.",
		"..owwwwwo..d.",
		"..ogggggo..d.",
		"..ommmmmo..d.",
		"..omomomo..d.",
		"..ommmmmo..d.",
		"...om.mo...d.",
		"...om.mo...d.",
		"...om.mo...d.",
		"...om.mo...d.",
		"..oom.moo..d.",
		"..ooo.ooo..d.",
	],
	"knight": [ # plumed helm, kite shield, lance with pennon
		".m...........",
		".dooo........",
		".dwwwo.g.....",
		".dwwo.ggg....",
		".doo...g.....",
		".d....ooo....",
		".d...ommmo...",
		".d...ommmo...",
		".d...ooooo...",
		".d...ommmo...",
		".d....ooo....",
		".d.oooooooooo",
		".d.owwwoggggo",
		".dswwwwogwwgo",
		".d.owwwogwwgo",
		".d.owwwogmmgo",
		".d.owwwogwwgo",
		".d.ogggogwwgo",
		".d.owwwogwwgo",
		".d.owwwogwwgo",
		".d.owwwwoggo.",
		".d..owwwwoo..",
		".d..ommmmo...",
		".d...om.mo...",
		".d...om.mo...",
		".d...om.mo...",
		".d...om.mo...",
		".d..oom.moo..",
		".d..ooo.ooo..",
	],
	"wodewose": [ # the shaggy wild man of the woods: leaf wreath, club, girdle of leaves
		".ooo.........",
		"odddo........",
		"odddo..g.g...",
		"odddo.ggggg..",
		".odo.owwwwwo.",
		".odo.osdsdso.",
		".odo.ossssso.",
		".odo.owsssow.",
		".odo..owwwo..",
		".odo.owwwwwo.",
		".odswwwwowwwo",
		".odowwowwwwwo",
		"..d.owwwwowso",
		"....owowwwwo.",
		"....owwwwowo.",
		"....owwowwwo.",
		"....owwwwwwo.",
		"....oggggggo.",
		"....owwowwwo.",
		"....owwwwowo.",
		".....owwwwo..",
		".....ow..wo..",
		".....ow..wo..",
		".....ow..wo..",
		".....ow..wo..",
		".....ow..wo..",
		".....ow..wo..",
		"....oss..sso.",
		"....ooo..ooo.",
	],
	"castellan": [ # plate, crowned great helm, tower shield, sword held high
		"........................m....",
		".............g.g.g.....omo...",
		"...........ogggggggo...omo...",
		"...........ommmmmmmo...omo...",
		"...........omooooomo...omo...",
		"...........ommomommo...omo...",
		"...........ommmmmmmo...omo...",
		"...oooooo...ommmmmo....omo...",
		"..owwwwwwo.ommmmmmmmo..omo...",
		".owwwwwwwwoommmmmmmmmo.omo...",
		".owwwggwwwowwwwwwwwmmmoomo...",
		".owwwggwwwowwwwwwwwommoomo...",
		".owggggggwowwwwgwwwommoomo...",
		".owggggggwowwwgggwwommoomo...",
		".owwwggwwwowwwwgwwwommoomo...",
		".owwwggwwwowwwwwwwwommggggg..",
		".owwwggwwwowwwwwwwwomsssso...",
		".owwwggwwwowwwwwwwwoooood....",
		".owwwggwwwoggggggggo....g....",
		".owwwggwwwowwwwwwwwo.........",
		".owwwggwwwowwwwwwwwo.........",
		".owwwwwwwwowwwwowwwo.........",
		"..owwwwwwo.ommmommmo.........",
		"...owwwwo..ommmommmo.........",
		"....owwo...ommmommmo.........",
		".....oo....ommmommmo.........",
		"...........ommmommmo.........",
		"..........oommmommmoo........",
		"..........ooooo.ooooo........",
	],
	"destrier": [ # a barded warhorse charging left, its rider with an upright lance
		"......................m......",
		"................g.....dwwww..",
		"..............ooooo...dwww...",
		"..............ommmo...dww....",
		".....oo.......oommo...d......",
		"....ommo......ommmo...d......",
		"...ommmmo......omo....d......",
		"..omommmwo....owwwwo..d......",
		".ommmmmwwwo..owwgwwwosd......",
		"ommmmmmwwwwo.owwgwwwwod......",
		"omommmowwwwwoowwwwwwo.d......",
		".oooooowwwwwwogggggggodoooo..",
		".....owwwwwwwwwomowwwwwwwwo..",
		"....owwwwwwwwwwomowwwwwwwwod.",
		"....owwwgwwwwwwomowwwwgwwwodd",
		"....owwgggwwwwwoooowwgggwwo.d",
		"....owwwgwwwwwwwwwwwwwgwwwo.d",
		"....owwwwwwwwwwwwwwwwwwwwwod.",
		"....ogggggggggggggggggggggo.d",
		"....ooooooooooooooooooooooo..",
		".......oho.oho....oho.oho....",
		".......oho.oho....oho.oho....",
		".......oho.oho....oho.oho....",
		"......oho..oho....oho..oho...",
		".....oho...oho....oho...oho..",
		".....oho...oho...oho....oho..",
		"....oho....oho...oho.....oho.",
		"....ooo....ooo...ooo.....ooo.",
		".............................",
	],
	"ettin": [ # the two-headed giant with a studded club
		"......ooooo.....ooooo...oooo.",
		".....odddddo...odddddo.ommmmo",
		".....oddsddo...oddsddo.omommo",
		".....osososo...osososo.ommmmo",
		".....ossssso...ossssso.omommo",
		".....osoooso...osogoso..oddo.",
		"......ossso.....ossso.....d..",
		"...oooosssooooooosssoooo..d..",
		"..owwwwwwwwwwwwwwwwwwwwwo.d..",
		".owwwwwwgwwwwwwwwwgwwwwwwod..",
		"osssowwwwwwwwwwwwwwwwwossod..",
		"osssowwwwwwwwwwwwwwwwwossod..",
		"osssowwwwwwwwgwwwwwwwwossod..",
		"osssowwwwwwwwwwwwwwwwwosssso.",
		"osssowwwwwwwwwwwwwwwwwoooooo.",
		"osssowwwwwwwwwwwwwwwwwo......",
		"osssowggggggggggggggggo......",
		"ossso.owwwwwwwwwwwwwwo.......",
		".ooo..owwwwwwwowwwwwwo.......",
		"......owwwwwwwowwwwwwo.......",
		"......oowowowoooowowoo.......",
		".......osssso..osssso........",
		".......osssso..osssso........",
		".......osssso..osssso........",
		".......osdsso..ossdso........",
		".......osssso..osssso........",
		"......ossssso..ossssso.......",
		".....osssssso..osssssso......",
		".....oooooooo..oooooooo......",
	],
}

## Banner charges, 9x10, fill only: an ink outline is added when baked. w paper, g gold, o ink.
const EMBLEM := {
	"spear": ["....w....", "....w....", "...www...", "...www...", "...www...",
		"....w....", "..ggggg..", "....g....", "....g....", "....g...."],
	"archer": [".ggg.....", ".w..g....", ".w...g...", "ww....g.w", "wwwwwwwww",
		"ww....g.w", ".w...g...", ".w..g....", ".ggg.....", "........."],
	"brute": ["....g....", "ww..g..ww", "www.g.www", "wwwwgwwww", "www.g.www",
		"ww..g..ww", "....g....", "....g....", "....g....", "...ggg..."],
	"shield": ["ww.www.ww", "wwwwwwwww", ".wwwwwww.", ".wwwowww.", ".wwwowww.",
		".wwwwwww.", ".wwoooww.", ".wwoooww.", ".wwoooww.", "wwwooowww"],
	"man_at_arms": ["....w....", "....w.ww.", ".w..wwwww", ".wwwwwwww", ".w..wwwww",
		"....g.ww.", "....g....", "....g....", "....g....", "...ggg..."],
	"rider": ["...w.w...", "...wwww..", "..wwwwww.", ".wwowwwww", "wwwwwwwww",
		"www..wwww", ".....wwww", "....wwwww", "...wwwwww", "ggggggggg"],
	"mystic": ["....g....", "....g....", "...ggg...", "ggggggggg", ".ggggggg.",
		"..ggggg..", "..gg.gg..", ".gg...gg.", ".g.....g.", "........."],
	"militia": ["w...w...w", "w...w...w", "w...w...w", "w...w...w", ".w..w..w.",
		"..wwwww..", "....g....", "....g....", "....g....", "....g...."],
	"warden": [".....w...", "..wwwg...", ".wwwwgw..", ".wwwwg...", "..wwwg...",
		".....g...", ".....g...", ".....g...", ".....g...", ".....g..."],
	"knight": ["....g....", "...ggg...", "..wwwww..", ".wwwwwww.", ".wwwwwww.",
		".ooooooo.", ".wwwowww.", ".wwwowww.", ".wwwwwww.", "..wwwww.."],
	"wodewose": ["...w.w...", "..wwwww..", ".wwowoww.", "..wwwww..", ".wwowoww.",
		"..wwwww..", "...ggg...", "....g....", "....g....", "...ggg..."],
	"castellan": ["g.g.g.g.g", "ggggggggg", "w.w.w.w.w", "wwwwwwwww", ".wwowoww.",
		".wwwwwww.", ".wwwwwww.", ".wwoooww.", ".wwoooww.", "wwwooowww"],
	"destrier": [".g.......", "..gw.w...", "...wwww..", "..wwwwww.", ".wwowwwww",
		"wwwwwwwww", "www.gwwww", "....gwwww", "...gwwwww", "..gggggg."],
	"ettin": [".ww...ww.", "wwww.wwww", "wowo.owow", "wwww.wwww", ".ww...ww.",
		"..wwwww..", ".wwwwwww.", "wwwwwwwww", "w.wwwww.w", "..ggggg.."],
}

const HOURGLASS := ["wwwww", ".w.w.", "..w..", ".w.w.", "wwwww"]
const CHAIN := ["www..", "w.w..", "wwwww", "..w.w", "..www"]

## Banner cloth: rows 1-40 are full width, then a swallowtail.
const TAIL := ["xxxxxxx.xxxxxxx", "xxxxxx...xxxxxx", ".xxxxx...xxxxx.", ".xxxx.....xxxx.",
	"..xxx.....xxx..", "..xx.......xx.."]
const BANNER_ROWS := 47 ## row 0 is the pole, 1-46 the cloth
## Elite banners are 2 cells tall and end in a point instead of a swallowtail.
const POINT := [".xxxxxxxxxxxxx.", "...xxxxxxxxx...", ".....xxxxx....."]
const ELITE_ROWS := 31 ## row 0 is the pole, 1-30 the cloth
## Champion banners are 2 cells wide and tall and end in three tails (a gonfalon).
const GONFALON := ["xxxxxxxxxx.xxxxxxxxx.xxxxxxxxxx", ".xxxxxxxx...xxxxxxx...xxxxxxxx.",
	"..xxxxxx.....xxxxx.....xxxxxx..", "...xxxx.......xxx.......xxxx...", "....xx.........x.........xx...."]

# ---------------------------------------------------------------- fonts (original 3x5 and 5x7)
const F3 := {
	"A": [".#.", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"], "D": ["##.", "#.#", "#.#", "#.#", "##."],
	"E": ["###", "#..", "##.", "#..", "###"], "F": ["###", "#..", "##.", "#..", "#.."],
	"G": [".##", "#..", "#.#", "#.#", ".##"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"], "J": ["..#", "..#", "..#", "#.#", ".#."],
	"K": ["#.#", "#.#", "##.", "#.#", "#.#"], "L": ["#..", "#..", "#..", "#..", "###"],
	"M": ["#.#", "###", "###", "#.#", "#.#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
	"O": [".#.", "#.#", "#.#", "#.#", ".#."], "P": ["##.", "#.#", "##.", "#..", "#.."],
	"Q": [".#.", "#.#", "#.#", "##.", ".##"], "R": ["##.", "#.#", "##.", "#.#", "#.#"],
	"S": [".##", "#..", ".#.", "..#", "##."], "T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
	"W": ["#.#", "#.#", "###", "###", "#.#"], "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."], "Z": ["###", "..#", ".#.", "#..", "###"],
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["##.", "..#", ".#.", "#..", "###"], "3": ["##.", "..#", ".#.", "..#", "##."],
	"4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "##."],
	"/": ["..#", "..#", ".#.", "#..", "#.."], "-": ["...", "...", "###", "...", "..."],
	"+": ["...", ".#.", "###", ".#.", "..."], ":": ["...", ".#.", "...", ".#.", "..."],
	".": ["...", "...", "...", "...", ".#."], "'": [".#.", ".#.", "...", "...", "..."],
	"!": [".#.", ".#.", ".#.", "...", ".#."], ",": ["...", "...", "...", ".#.", "#.."],
	"%": ["#.#", "..#", ".#.", "#..", "#.#"],
}
const F5 := {
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
	"1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
	"3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	"5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
	"7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
	"9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
	"-": [".....", ".....", ".....", "####.", ".....", ".....", "....."],
	"+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
}

static var _cache := {}


static func text_width(s: String, big: bool = false) -> int:
	return 0 if s.is_empty() else s.length() * (6 if big else 4) - 1


## White glyph texture (tint it when drawing), or its 1-px dilated outline. Null for blanks.
static func glyph(ch: String, big: bool, outline: bool = false) -> Texture2D:
	var key := "g%s%s%s" % [ch, "B" if big else "s", "O" if outline else ""]
	if _cache.has(key):
		return _cache[key]
	var font: Dictionary = F5 if big else F3
	var tex: Texture2D = null
	if font.has(ch):
		var rows: Array = font[ch]
		var gw: int = rows[0].length()
		var gh: int = rows.size()
		var pad := 1 if outline else 0
		var img := Image.create(gw + pad * 2, gh + pad * 2, false, Image.FORMAT_RGBA8)
		for j in gh:
			for i in gw:
				if rows[j][i] != "#":
					continue
				if outline:
					for dy in 3:
						for dx in 3:
							img.set_pixel(i + dx, j + dy, Color.WHITE)
				else:
					img.set_pixel(i, j, Color.WHITE)
		tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _fig_color(ch: String, wash: Color) -> Color:
	match ch:
		"o", "d":
			return INK
		"m", "s":
			return PAPER
		"g":
			return GOLD
	return wash ## w, h


## Exterior of a figure: background cells reachable from the sprite border (for hatching).
static func _outside(unit: String) -> PackedByteArray:
	var key := "out" + unit
	if _cache.has(key):
		return _cache[key]
	var rows: Array = FIG[unit]
	var w: int = rows[0].length()
	var h: int = rows.size()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array = []
	for x in w:
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		if seen[p.y * w + p.x] == 1 or rows[p.y][p.x] != ".":
			continue
		seen[p.y * w + p.x] = 1
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	_cache[key] = seen
	return seen


## Unit tile, 15x15 (15x31 for an elite, 31x31 for a champion): ink edge, team wash, hatched background,
## figure in the light wash. Elite tiles have gold studs in their corners; champion tiles also on the
## middle of each edge.
static func unit_tex(unit: String, color: int) -> Texture2D:
	var key := "u%s%d" % [unit, color]
	if _cache.has(key):
		return _cache[key]
	var team: Color = TEAM[color]
	var wash := light(color)
	var shade := dark(color)
	var out := _outside(unit)
	var rows: Array = FIG[unit]
	var fw: int = rows[0].length()
	var tw: int = fw + 2
	var th: int = rows.size() + 2
	var big := th > 15
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	for j in th:
		for i in tw:
			var edge := i == 0 or j == 0 or i == tw - 1 or j == th - 1
			var bg := edge or out[(j - 1) * fw + (i - 1)] == 1
			var hatch := not edge and bg and i * 15 / tw + j * 15 / th > 15 and (i - j + 60) % 3 == 0
			var c := INK if edge else (shade if hatch else team)
			var xs := [1, tw - 2] if tw <= 15 else [1, tw / 2, tw - 2]
			var ys := [1, th - 2] if tw <= 15 else [1, th / 2, th - 2]
			if big and i in xs and j in ys and not (i == tw / 2 and j == th / 2):
				c = GOLD
			img.set_pixel(i, j, c)
	for j in th - 2:
		for i in fw:
			var ch: String = rows[j][i]
			if ch != ".":
				img.set_pixel(i + 1, j + 1, _fig_color(ch, wash))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 15x15 stone wall (the HP label is drawn on top at runtime). A merged wall (two walls in one) is
## bound with iron straps and gold rivets above and below the label.
static func wall_tex(merged: bool = false) -> Texture2D:
	var key := "wallM" if merged else "wall"
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(15, 15, false, Image.FORMAT_RGBA8)
	for j in 15:
		for i in 15:
			var edge := i == 0 or j == 0 or i == 14 or j == 14
			var course := 0 if j < 5 else (1 if j < 10 else 2)
			var joint := j == 4 or j == 9 or ((i == 4 or i == 10) if course == 1 else i == 7)
			var high := j % 5 == 0 or ((i == 5 or i == 11) if course == 1 else (i == 8 or i == 1))
			var c := INK if edge or joint else (PAPER if high else STONE)
			if merged and not edge and (j == 2 or j == 12):
				c = GOLD if i in [3, 7, 11] else INK
			img.set_pixel(i, j, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Banner shapes: "" a formation's (1x3 cells, swallowtail), "elite" (1x2, a point), "champion" (2x2, a
## gonfalon with three tails).
static func banner_size(shape: String) -> Vector2i:
	match shape:
		"elite":
			return Vector2i(15, ELITE_ROWS)
		"champion":
			return Vector2i(31, ELITE_ROWS)
	return Vector2i(15, BANNER_ROWS)


static func in_banner(i: int, j: int, shape: String = "") -> bool:
	var size := banner_size(shape)
	var last := size.y - 1
	if j < 1 or j > last or i < 0 or i >= size.x:
		return false
	var cut: Array = TAIL
	if shape == "elite":
		cut = POINT
	elif shape == "champion":
		cut = GONFALON
	var first_cut := last - cut.size() + 1
	if j < first_cut:
		return true
	return cut[j - first_cut][i] == "x"


## Ink outline of the banner cloth.
static func _banner_edge(i: int, j: int, shape: String = "") -> bool:
	return in_banner(i, j, shape) and not (in_banner(i - 1, j, shape) and in_banner(i + 1, j, shape)
		and in_banner(i, j - 1, shape) and in_banner(i, j + 1, shape))


## A banner texture, 2 pixels wider than its cloth (banner_size): the pole on row 0 (one pixel wider each
## side), the cloth below, offset by 1. Elite poles have gold ends, champion poles are all gold.
## silhouette = true gives a white version of the same shape, for hit flashes.
## trim = true adds a gold line inside the outline (empowered formations).
static func banner_tex(color: int, silhouette: bool = false, trim: bool = false,
		shape: String = "") -> Texture2D:
	var key := "b%d%s%s%s" % [color, "S" if silhouette else "", "T" if trim else "", shape]
	if _cache.has(key):
		return _cache[key]
	var team: Color = TEAM[color]
	var shade := dark(color)
	var size := banner_size(shape)
	var img := Image.create(size.x + 2, size.y, false, Image.FORMAT_RGBA8)
	for i in size.x + 2:
		var pole := INK
		if shape == "champion" or (shape == "elite" and (i < 2 or i > size.x - 1)):
			pole = GOLD
		img.set_pixel(i, 0, Color.WHITE if silhouette else pole)
	for j in range(1, size.y):
		for i in size.x:
			if not in_banner(i, j, shape):
				continue
			var c := team
			if silhouette:
				c = Color.WHITE
			elif _banner_edge(i, j, shape):
				c = INK
			elif trim and (_banner_edge(i - 1, j, shape) or _banner_edge(i + 1, j, shape)
					or _banner_edge(i, j - 1, shape) or _banner_edge(i, j + 1, shape)):
				c = GOLD
			elif i * 15 / size.x + (j % 15) > 18 and (i - j + 60) % 3 == 0:
				c = shade
			img.set_pixel(i + 1, j, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 11x12 banner charge for a unit type, with its ink outline.
static func emblem_tex(unit: String) -> Texture2D:
	var key := "e" + unit
	if _cache.has(key):
		return _cache[key]
	var rows: Array = EMBLEM[unit]
	var w: int = rows[0].length()
	var h: int = rows.size()
	var img := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h + 2:
		for x in w + 2:
			var ch := _at(rows, x - 1, y - 1)
			if ch == ".":
				if _at(rows, x, y - 1) != "." or _at(rows, x - 2, y - 1) != "." \
						or _at(rows, x - 1, y) != "." or _at(rows, x - 1, y - 2) != ".":
					img.set_pixel(x, y, INK)
				continue
			img.set_pixel(x, y, INK if ch == "o" else (GOLD if ch == "g" else PAPER))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _at(rows: Array, x: int, y: int) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= rows[0].length():
		return "."
	return rows[y][x]


## White 5x5 hourglass (tint when drawing).
static func hourglass_tex() -> Texture2D:
	return _mask_tex("hourglass", HOURGLASS)


## White 5x5 chain link, shown instead of the hourglass on linked banners (tint when drawing).
static func chain_tex() -> Texture2D:
	return _mask_tex("chain", CHAIN)


static func _mask_tex(key: String, rows: Array) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for j in rows.size():
		for i in rows[0].length():
			if rows[j][i] == "w":
				img.set_pixel(i, j, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Paper board with sparse grain flecks. (x0, y0) is its art-pixel position, which seeds the grain.
static func board_tex(side: int, x0: int, y0: int, w: int, h: int) -> Texture2D:
	var key := "board%d" % side
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var hsh := (((x0 + i) * 73856093) & 0xFFFFFFFF) ^ (((y0 + j) * 19349663) & 0xFFFFFFFF)
			img.set_pixel(i, j, GRAIN[side] if hsh % 17 == 0 else BOARD[side])
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
