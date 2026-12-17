class_name PixelArt
extends RefCounted
## Woodcut pixel art for the battle screen: palette, sprites and pixel fonts, all defined in code
## (no image files) and baked into small cached textures.
##
## The battle screen is drawn on a 180x320 art-pixel grid, scaled SCALE times to the 720x1280
## design size. A board cell is CELL art pixels and a piece TILE (a 1-pixel gap between pieces).
## Style: black ink lines over colour washes, hatched shading, paper boards.
## Every sprite and both fonts are original.

const SCALE := 4
const CELL := 20 ## art pixels per board cell
const TILE := CELL - 1 ## a one-cell piece (unit, wall, banner cloth width)

# ---------------------------------------------------------------- palette ("Deep pigments")
const INK := Color("#1b1611")
const PAPER := Color("#f6efdb")
const GOLD := Color("#d9b24f")
## Team washes: crimson (brazilwood), azure (ultramarine), verdant (malachite).
const TEAM := [Color("#b3323b"), Color("#3566b8"), Color("#2e8650")]
## Palettes to choose from while colour-blind mode is off (the user, 2026-12-06), each three original
## pigment washes. Chronicle is the softer set from the art-direction mock-up (2026-12-03). The others were
## tuned near hand-picked anchors for the largest smallest CIEDE2000 difference between the three with
## normal vision (today's colours score 40, Chronicle 41, these 42-51), L* 36-58 for the ink lines and the
## light figure wash, and apart from the gold trim and the boards. They are not meant for colour-blind
## players: those have the modes below.
const PALETTES := [
	TEAM, # Deep pigments
	[Color("#cf5e45"), Color("#5a86bf"), Color("#6c9f50")], # Chronicle: softer red, blue and green
	[Color("#de5416"), Color("#0a4cbf"), Color("#26995f")], # Illuminated: vermilion, ultramarine, malachite
	[Color("#a5462a"), Color("#1f5f88"), Color("#6f8a2a")], # Earth: red ochre, slate, olive
	[Color("#823b7b"), Color("#089993"), Color("#cf6e15")], # Royal: murex purple, teal, saffron
	[Color("#cf621f"), Color("#70458a"), Color("#446b25")], # Autumn: rust, plum, moss
]
## Colour-blind modes (the user, 2026-12-06: a settings slider that picks the best colours for each
## type, with the hatching on as well): team colours searched for the largest smallest difference
## (CIEDE2000) between the three as each type sees them (Machado et al. 2009, full severity), each kept
## in its red, blue or green family, L* 30-62 for the ink lines, and apart from the gold. Today's colours
## score 6 (deuteranopia, red-green), 17 (protanopia) and 11 (tritanopia, blue-green); these 33, 40, 40.
## A mode replaces the chosen palette.
const COLORBLIND := [
	TEAM, # off
	[Color("#6b3849"), Color("#0970e6"), Color("#509e06")], # deuteranopia
	[Color("#8a1c40"), Color("#5689f0"), Color("#6e8a1c")], # protanopia
	[Color("#c73841"), Color("#1d9bf0"), Color("#3d4d1c")], # tritanopia
]
static var palette: Array = TEAM
## The first of the dark colours (team): DARK + c is colour c sunk toward ink, its figures in blackened steel.
const DARK := 3
const DARK_STEEL := Color("#8b857a")
## Heraldic hatching on the background of tiles and on banner cloth (on in every colour-blind mode), as
## engravers showed tinctures in black and white: colour 0 (gules) vertical lines, 1 (azure) horizontal,
## 2 (vert) diagonal.
static var hatching := false
## Counts the changes of colours, so textures cached elsewhere (the map's) know to redraw.
static var generation := 0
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


## The team colours: palette choice (PALETTES, Profile.PALETTE_NAMES) unless colour-blind mode (1 to 3,
## Profile.COLORBLIND_NAMES) is on, which brings its own colours and the hatching.
static func set_colors(choice: int, colorblind: int) -> void:
	colorblind = clampi(colorblind, 0, COLORBLIND.size() - 1)
	palette = COLORBLIND[colorblind] if colorblind > 0 else PALETTES[clampi(choice, 0, PALETTES.size() - 1)]
	hatching = colorblind > 0
	generation += 1
	_cache.clear()


## Team colour c in the current palette. Colours DARK and up are the same three sunk toward ink, for an army
## that flies no banner (the Bannerless, Chapter 0's last fights; Battle.dark): its pieces' colours plus DARK.
static func team(c: int) -> Color:
	return palette[c] if c < DARK else (palette[c - DARK] as Color).lerp(INK, 0.5)


## Whether pixel (i, j) of a tile's or banner's background is a line of team colour c's hatching.
static func _tincture(c: int, i: int, j: int) -> bool:
	match c % DARK:
		0:
			return i % 3 == 1
		1:
			return j % 3 == 1
	return (i - j + 60) % 3 == 0


static func light(c: int) -> Color:
	return (palette[c] as Color).lerp(PAPER, 0.35) if c < DARK else (palette[c - DARK] as Color).lerp(INK, 0.1)


static func dark(c: int) -> Color:
	return (palette[c] as Color).lerp(INK, 0.3) if c < DARK else (palette[c - DARK] as Color).lerp(INK, 0.72)


# ---------------------------------------------------------------- sprites
## Unit figures, 17x17, drawn at +1,+1 on a 19x19 tile (elites 17x37, champions 37x37).
## o ink outline, w cloth (team wash), x shade (dark team wash), m steel, g gold, s skin, d wood/leather.
const FIG := {
	"spear": [
		".............m...",
		"......ooo...mmm..",
		".....ommmo..mmm..",
		"....ooooooo..m...",
		".....osmso...d...",
		".....ossso...d...",
		"......oso....d...",
		"ooooooowwwwood...",
		"ogggggowwwwwsd...",
		"ogwmwgowwwxo.d...",
		"ogmmmgowwwxo.d...",
		"ogwmwgoddddo.d...",
		".ogggoowwwxo.d...",
		"..ogo.owwxwo.d...",
		"......owowo..d...",
		"......owowo..d...",
		".....oo.oo...d...",
	],
	"archer": [
		".................",
		"....dm..oo....m.m",
		"...d.m.owwo....m.",
		"..d..mowwwwo..oxo",
		"..d..mowxxxo..oxo",
		".d...mowosoo.oxo.",
		".d...mowssso.oxo.",
		".d...m.oxxxooxo..",
		"mmmmssowwwxwoxo..",
		".d.osswowxwwoo...",
		".d...mowwwwxo....",
		".d...moddgddo....",
		"..d..mowwxwwo....",
		"..d..m.owowo.....",
		"...d.m.owowo.....",
		"....dm.owowo.....",
		"......oo.oo......",
	],
	"brute": [ # a berserker in a bear-head hood and pelt, with a great axe
		"..oo...oo...ooo..",
		".oxxoooxxo.ommmo.",
		".oxxxxxxxo.ommmmd",
		".oxoxxxoxo..ommo.",
		".ooxxdxxoo...ood.",
		"..osososo......d.",
		"..ossssso......d.",
		"..odddddo......d.",
		"oxxxoddoxxxo...d.",
		"oxxossossoxxo..d.",
		"oxossossosoxsssd.",
		"oxosossoososoood.",
		"osoossossoso...d.",
		".oooggggggo....d.",
		"...oxxoxxo.....d.",
		"...oso.oso.....d.",
		"..ooo...ooo....d.",
	],
	"shield": [
		"......ooooo......",
		".....ommmmxo.....",
		"...ooooooooooo...",
		".....osososo.....",
		".....ossssso.....",
		"..ooooooooooooo..",
		"..ogggggggggggo..",
		"..ogmmmwwwmmmgo..",
		"..ogmmmwwwmmmgo..",
		"..ogmmmwwwmmmgo..",
		"...ogwwwwwwwgo...",
		"....ogwwwwwgo....",
		"....oogwwwgoo....",
		"....owogwgowo....",
		"....owoogoowo....",
		"....owo.o.owo....",
		"...oooo...oooo...",
	],
	"man_at_arms": [ # plate, a visored helm and a poleaxe
		"..............m..",
		"..............m..",
		"...........ommdo.",
		"....ooooo.ommmdmo",
		"...ommmmmoommmdmo",
		"...ooooooo.ommd..",
		"...ommmmmo....d..",
		"....ommmo.....d..",
		"..oommmmmoo...d..",
		".ommowwwommmmsd..",
		".omowwgwwomo..d..",
		".omowgggwomo..d..",
		".omowwgwwomo..d..",
		"..oommmmmoo...d..",
		"...omo.omo....d..",
		"...omo.omo....d..",
		"..oooo.oooo...d..",
	],
	"rider": [
		".....ooo.........",
		"....owwwo.....oo.",
		"....owsxo....omo.",
		"m...owsso...ommmo",
		".d..owwwo..ommoom",
		"..d.owwwwo.ommmmo",
		"...dwswwwoommo.o.",
		"....dooooommmo...",
		".oooomgggmmmmo...",
		"ommmmmmmmmmmmo...",
		"ommmmmmmmmmmmo...",
		".ommoooooommo....",
		"..omo....omo.....",
		"..omo....omo.....",
		"..omo....omo.....",
		"..oo.....oo......",
		".................",
	],
	"mystic": [
		".............ggg.",
		"............g...g",
		"............g...g",
		"......o......ggg.",
		".....owo......d..",
		"....owwwo.....d..",
		"...owxxxwo....d..",
		"...owosowo....d..",
		"...owsssxo....d..",
		"..owwxsxwwo...d..",
		"..owwwgwwwwossd..",
		".owwwwgwwxxo..d..",
		".owwwwgwwxxo..d..",
		".owwwwgwwwxo..d..",
		"owwwwwgwwwxxo.d..",
		"owwwwwgwwwwxo.d..",
		"ooooooooooooo.d..",
	],
	# Elites: 17x37, drawn at +1,+1 on a 19x39 tile (2 cells).
	"warden": [ # a kettle hat shading his face, a halberd, a shield of his colour bearing a gold tower
		"...............m.",
		"...............m.",
		"............oo.d.",
		"...........ommmd.",
		"..........ommmmdo",
		"..........ommmmd.",
		".....ooooo.ommmd.",
		"....ogggggo.oo.d.",
		"..ooooooooooo..o.",
		".ommmmmmmmmmmo.o.",
		".ooooxxxxxoooo.o.",
		"...oxxmxmxxo...o.",
		"...oxxxxxxxo...o.",
		"...ommmmmmmo...o.",
		"..oomomomomoo..o.",
		"..oooooooooomo.o.",
		"ooooooooooommo.o.",
		"gwwwwwwwwwoommoo.",
		"gwwowowowwowomoo.",
		"gwogogogowoxomoo.",
		"gwogggggowowooodo",
		"gwoogggoowowxomdm",
		"gwwogogowwoxwoodo",
		"gwwogggowwowwo.d.",
		"gwwogggowwowxo.o.",
		"owogggggoowxwo.o.",
		".ooggoggoowwwo.o.",
		".ooooooooowwxo.o.",
		".owwwwwwowwxwo.o.",
		"..owwwwgowwwwo.o.",
		"..oowwgowwwwxo.o.",
		"..ooowoooooooo.o.",
		"...oooo.oooo...o.",
		"...ommo.ommo...o.",
		"..ooooo.ooooo..o.",
		"..ommmo.ommmo..o.",
		"..ommmo.ommmo..o.",
	],
	"knight": [ # winged great helm, a surcoat with a gold chevron, both hands on a greatsword point down
		".....ooooooo.....",
		".....ogggggo.....",
		".....ooooooo.....",
		"...oommmmmmmoo...",
		"....ommmmmmmo....",
		"....ommmmmmmo....",
		"....ooooooooo....",
		"....ommmommmo....",
		"....omomomomo....",
		".....ooooooo.....",
		"..ooooooooooooo..",
		".ommmowwwwxommmo.",
		".ommmowgwgwommmo.",
		".ommmogwxwgommmo.",
		".oooogwwwwxgoooo.",
		"..omowwwwxwwomo..",
		"..omowwwxwwxomo..",
		"..omowwogoxwomo..",
		"...ossogggosso...",
		"...oooogggoooo...",
		"....owwoomowwoo..",
		"....owwomoowxo...",
		"....owwomooxwo...",
		"....owwomoowwo...",
		"....owwomoowxo...",
		"....owwomooxwo...",
		"....owwomoowwo...",
		"....owwomoowxo...",
		"....omoomoomo....",
		"....omoomoomo....",
		"....omoomoomo....",
		"....omoomoomo....",
		"....omoomoomo....",
		"....omoomoomo....",
		"...oomoo..omoo...",
		"...oooo...oooo...",
		".................",
	],
	"wodewose": [ # the wild man of the woods: arms raised, the club held overhead, a gold leaf wreath, a gold belt over a leaf skirt
		"...........oddddd",
		"..........odddxdd",
		"........oodoooddd",
		"......ooddossodxd",
		".oooooddxdossoooo",
		".osogogogogogwo..",
		"oosoogggggggowo..",
		"ooooowoosoowowo..",
		".owoowsososwowo..",
		".owoowssosswooo..",
		".oowowooooowowo..",
		".owwowoxxxowowo..",
		"..owoowooowowwo..",
		"..owwoowwwoowwo..",
		"..owwowwwwwowwo..",
		"...ooowowowooo...",
		"....owowwwowo....",
		"....owwwwwwwo....",
		"....owwowowooo...",
		"....owwwowwwo....",
		"....oowowwwwo....",
		"....owowwowoo....",
		"...ooooooooooo...",
		"...ogggggggggo...",
		"...ooooooooooo...",
		"...ogogogogogo...",
		"...gogog.gogog...",
		"...owwo...owxo...",
		"...owxo...oxwo...",
		"..owxo.....owxo..",
		"..oxwo.....oxwo..",
		"..owwo.....owwo..",
		".owwo.......oxwo.",
		".oxwo.......owxo.",
		".osso.......osso.",
		"ossso.......ossso",
		"ooooo.......ooooo",
	],
	# Champions: 37x37, on a 39x39 tile (2x2 cells).
	"castellan": [ # the Black King: a crowned great helm with burning eyes, an ermine collar, a black mantle edged with gold, a greatsword planted before him
		".............o.g.o.o.g.o.............",
		".............ogggggggggo.............",
		".............ogxgggggxgo.............",
		".............ooooooooooo.............",
		".............ommmmgmmmmo.............",
		".............ommmmgmmmmo.............",
		".............ommmmgmmmmo.............",
		".............ooggoooggoo.............",
		".............ommmmgmmmmo.............",
		".............omommgmmomo.............",
		".............omommgmmomo.............",
		".........ooooommmmgmmmmooooo.........",
		"........ommmmooooooooooommmmo........",
		"........oommmommmomommmommmoo........",
		".......ommmmmmmmmmmmmmmmmmmmmo.......",
		"......oommmommmommmmmommmommmoo......",
		".....ooooooooooooooooooooooooooo.....",
		".....odddddddowwwwwwwwxodddddddo.....",
		".....odddddxdowwwooowxwodxdddddo.....",
		".....ogdxddxdowwwogoxwwodxddxdgo.....",
		"....ogddxddxdowwwooowwxodxddxddgo....",
		"....ogddxdoxoowwwwdwwxwooxodxddgo....",
		"....ogdxdomxmowwwwdwxwwomxmodxdgo....",
		"...ogddxdomxmowwwwdwwwxomxmodxddgo...",
		"...ogddxddoxoooooooooooooxoddxddgo...",
		"...ogddxddoxooooogggoooooxoddxddgo...",
		"...gdddxdddxdowwwooowwxodxdddxdddg...",
		"..ogdddxdddxdowwwomowxwodxdddxdddgo..",
		"..ogddxdddxddowwwomoxwwoddxdddxddgo..",
		"..ogddxdddxddowwwomowwxoddxdddxddgo..",
		".ogdddxdddxdowwwwomowxwwodxdddxdddgo.",
		".ogdddxdddxdowwwwomoxwwxodxdddxdddgo.",
		".ogdddxdddxdowwwwomowwxwodxdddxdddgo.",
		".gddddxdddxdowwwwomowxwwodxdddxddddg.",
		"ogdddxddddxdowwwwomowwwwodxddddxdddgo",
		"dgdddxddddxdoooowomowoooodxddddxdddgd",
		"dgdddxddddxdoomowomowomoodxddddxdddgd",
	],
	"destrier": [ # a black warhorse rearing, a saddle cloth edged with gold; the rider crested, shield on his arm, lance upright with a pennon
		"............oo.o...ogggg..oogo.......",
		"..........ooddo..o.ommmo..ooggoooooo.",
		"........oodddddoo..oooooo.oogggggo...",
		".......odddddddddooommmoo.oogggggo...",
		"......omdddddddddo.omoooo.oooooooooo.",
		".....odddddddddoooooowwwo.oo.........",
		"....oddddddddddomgmmowwwo.oo.........",
		"...oddddddoddddogggmowwwo.oo.........",
		"...odddddo.oddggggmmowwwo.oo.........",
		"...mdddog...ggdommmmowwwo.oo.........",
		"...oggg......odommmowoooo.oo.........",
		".......ooo....odomowoomooooo.........",
		"......odddoo..oddomwwomowooo.........",
		"......odddddooddddmoomowwwgo.........",
		"......oddooodddddmdoomowwgooo........",
		"......odo...oddddmdoomowwgoodo.......",
		".....odo.....odddmdoomowwgooddo......",
		".....odo......odddogomowwgooddo......",
		".....ggo....ooddddddggmoogdddddo.....",
		"........g.ooddoooddddoggogddddmdoo...",
		"..........oddo...oddddddggddddmdodo..",
		"..........odo.....oddddddgddddmdodo..",
		"..........odo......odddddddddmddoddo.",
		"..........ggo.......oodddddddmddoodo.",
		"..........odo.........odddddddddo.odo",
		"..........ggo..........oodddddddo.odd",
		".........................odddddoo.odd",
		"........................odddooodo.odd",
		"........................oddo..odo..od",
		".......................oddo...odo..od",
		".......................oddo...odo..od",
		".......................odo....odo..od",
		".......................oddo...odo...o",
		".......................oddo...odo....",
		"........................odo....odo...",
		"........................odo....odo...",
		"........................oggg...ggg...",
	],
	"ettin": [ # two roaring ogre heads (one bald, one bearded), a tunic with a gold belt, the studded club swung overhead
		"...ogdddgddddddddddo...........oo....",
		"..oddddddddgddddddddooooooooooossoo..",
		".odddddddddddddddddddddddddddosssso..",
		".ogdddddddddddooooooodddddddoosssso..",
		".odddddddooooooowwo.dddddddddoossoo..",
		"..oddgddossssssso.oosoosssoosoooosso.",
		"...ooddosoosssoosooossoosoossoosssso.",
		".....ooossoosoossooossosssosso.ossso.",
		"....mwwossosssossooossssosssso.osssso",
		"...mww.ossssossssooosssooossso.osssss",
		"...ww..osssooosssooosoooooooso.osssss",
		"..mw...osooooooosooosomomomoso.osssso",
		"..w....osomomomosooosooooooosoosssso.",
		".mw.oooosooooooosoooodddddddooosssso.",
		".w.osssoosssssssowwwwooooooowosssso..",
		".w.osssowooooooowwwwwdddddddwosssso..",
		".wossssowwwwwwwwwwwwwwdddddwwossso...",
		"..ossssowwwwwwwwwwwwwwwdddwwxossso...",
		"..osssowwwwwwwwwwwwwwwwwwwwxwwooo....",
		".ossssowwwwwwwwwwwwwwwwwwwxwwxwwo....",
		".ossssowwwwwwwwwwwwwwwwwwxwwxwwxoo...",
		"ossssowwwwwwwwwwwwwwwwwwwwwxwwxwo....",
		"sssssowwwwwwwwwwwwwwwwwwwwxwwxwwo....",
		"sssssowwwwwwwwwwwwwwwwwwwxwwxwwxo....",
		"sssssoooooooooooooooooooooooooooo....",
		"sssssoggggggggggogggogggggggggggo....",
		"ossssoooooooooooooooooooooooooooo....",
		".osssowwwwwwwwwwwwwwwwwwwwwxwwxwo....",
		"osssssowwwwowwwwwwowwwwwwoxwwxwwo....",
		"sososoowwoosoowwoo.oowwoosooxwoo.....",
		"osssssooo.osssoo.....oossso.oo.......",
		".oosoo....osssso.....osssso..........",
		"...o......osssso.....osssso..........",
		"..........osssso.....osssso..........",
		"........oooooooo.....oooooooo........",
		"........osssssso.....osssssso........",
		"........oosososo.....osososoo........",
	],
}

## Banner charges, 11x12, fill only: an ink outline is added when baked. w paper, g gold, o ink.
const EMBLEM := {
	"spear": [".....w.....", ".....w.....", "....www....", "....www....", "...wwwww...", "...wwwww...",
		"....www....", ".....w.....", "...ggggg...", ".....g.....", ".....g.....", ".....g....."],
	"archer": [".ggg.......", ".w..g......", ".w...g.....", ".w....g..w.", "ww.....g.ww", "wwwwwwwwwww",
		"ww.....g.ww", ".w....g..w.", ".w...g.....", ".w..g......", ".ggg.......", "..........."],
	"brute": [".....g.....", ".ww..g..ww.", "www..g..www", "wwww.g.wwww", "wwwwwgwwwww", "wwww.g.wwww",
		"www..g..www", ".ww..g..ww.", ".....g.....", ".....g.....", ".....g.....", "....ggg...."],
	"shield": ["ww..www..ww", "wwwwwwwwwww", ".wwwwwwwww.", ".wwwwowwww.", ".wwwwowwww.", ".wwwwwwwww.",
		".wwwwwwwww.", ".wwwooowww.", ".wwoooooww.", ".wwoooooww.", ".wwoooooww.", "wwwooooowww"],
	"man_at_arms": [".....w.....", ".....w.www.", ".....wwwwww", ".w...wwwwww", ".wwwwwwwwww", ".w...wwwwww",
		".....gwwwww", ".....g.www.", ".....g.....", ".....g.....", ".....g.....", "....ggg...."],
	"rider": ["....w.w....", "....wwww...", "...wwwwww..", "..wwwwwwww.", ".wwowwwwwww", "wwwwwwwwwww",
		"wwww..wwwww", "ww....wwwww", "......wwwww", ".....wwwwww", "....wwwwwww", "ggggggggggg"],
	"mystic": [".....g.....", ".....g.....", "....ggg....", "....ggg....", "ggggggggggg", ".ggggggggg.",
		"..ggggggg..", "...ggggg...", "...gg.gg...", "..gg...gg..", ".gg.....gg.", "..........."],
	"militia": ["w....w....w", "w....w....w", "w....w....w", "w....w....w", "w....w....w", ".w...w...w.",
		"..wwwwwww..", ".....g.....", ".....g.....", ".....g.....", ".....g.....", ".....g....."],
	"warden": ["......w....", "......w....", "..wwwwg....", ".wwwwwgw...", ".wwwwwgww..", ".wwwwwg....",
		"..wwwwg....", "......g....", "......g....", "......g....", "......g....", "......g...."],
	"knight": [".....g.....", "....ggg....", ".....g.....", "...wwwww...", "..wwwwwww..", ".wwwwwwwww.",
		".wwwwwwwww.", ".ooooooooo.", ".wwwwowwww.", ".wwwwowwww.", ".wwwwwwwww.", "..wwwwwww.."],
	"wodewose": [".....w.....", "...wwwww...", "..wwowoww..", ".wwwwwwwww.", "..wwowoww..", ".wwwwwwwww.",
		"..wwowoww..", "...wwwww...", "....ggg....", ".....g.....", ".....g.....", "...ggggg..."],
	"castellan": ["g.g.g.g.g.g", "ggggggggggg", "w.w.w.w.w.w", "wwwwwwwwwww", ".wwwwwwwww.", ".wwowwwoww.",
		".wwwwwwwww.", ".wwwwwwwww.", ".wwwooowww.", ".wwoooooww.", ".wwoooooww.", "wwwooooowww"],
	"destrier": ["g...w.w....", ".g..wwww...", "..gwwwwww..", "..wgwwwwww.", ".wwogwwwwww", "wwwwwgwwwww",
		"wwww..gwwww", "ww....wgwww", "......wwgww", ".....wwwwgw", "....wwwwwwg", "ggggggggggg"],
	"ettin": [".www...www.", "wwwww.wwwww", "wowow.wowow", "wwwww.wwwww", ".wow...wow.", "..ww...ww..",
		"..wwwwwww..", ".wwwwwwwww.", "wwwwwwwwwww", "ww.wwwww.ww", "w..wwwww..w", "...ggggg..."],
}

const HOURGLASS := ["wwwww", ".w.w.", "..w..", ".w.w.", "wwwww"]
const CHAIN := ["www..", "w.w..", "wwwww", "..w.w", "..www"]

## Banner cloth: full width down to a swallowtail.
const TAIL := ["xxxxxxxxx.xxxxxxxxx", "xxxxxxxx...xxxxxxxx", ".xxxxxxx...xxxxxxx.", ".xxxxxx.....xxxxxx.",
	"..xxxxx.....xxxxx..", "..xxxx.......xxxx..", "...xxx.......xxx...", "...xx.........xx..."]
const BANNER_ROWS := CELL * 3 - 1 ## row 0 is the pole, the rest the cloth
## Elite banners are 2 cells tall and end in a point instead of a swallowtail.
const POINT := [".xxxxxxxxxxxxxxxxx.", "...xxxxxxxxxxxxx...", ".....xxxxxxxxx.....", ".......xxxxx......."]
const ELITE_ROWS := CELL * 2 - 1 ## row 0 is the pole, the rest the cloth
## Champion banners are 2 cells wide and tall and end in three tails (a gonfalon).
const GONFALON := ["xxxxxxxxxxxx.xxxxxxxxxxxxx.xxxxxxxxxxxx", ".xxxxxxxxxx...xxxxxxxxxxx...xxxxxxxxxx.",
	"..xxxxxxxx.....xxxxxxxxx.....xxxxxxxx..", "...xxxxxx.......xxxxxxx.......xxxxxx...",
	"....xxxx.........xxxxx.........xxxx....", ".....xx...........xxx...........xx....."]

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
	"(": [".#.", "#..", "#..", "#..", ".#."], ")": [".#.", "..#", "..#", "..#", ".#."],
	"?": ["##.", "..#", ".#.", "...", ".#."], ";": ["...", ".#.", "...", ".#.", "#.."],
	"=": ["...", "###", "...", "###", "..."], "\"": ["#.#", "#.#", "...", "...", "..."],
	"&": [".#.", "#.#", ".#.", "#.#", ".##"], "*": ["...", "#.#", ".#.", "#.#", "..."],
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


static func _fig_color(ch: String, wash: Color, shade: Color, steel: Color = PAPER) -> Color:
	match ch:
		"o", "d":
			return INK
		"m", "s":
			return steel
		"g":
			return GOLD
		"x":
			return shade
	return wash ## w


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


## Unit tile, TILE x TILE (an elite is 2 cells tall, a champion 2x2): ink edge, team wash, hatched
## background, figure in the light wash. Elite tiles have gold studs in their corners; champion tiles
## also on the middle of each edge.
static func unit_tex(unit: String, color: int) -> Texture2D:
	var key := "u%s%d" % [unit, color]
	if _cache.has(key):
		return _cache[key]
	var wash_c: Color = team(color)
	var wash := light(color)
	var shade := dark(color)
	var out := _outside(unit)
	var rows: Array = FIG[unit]
	var fw: int = rows[0].length()
	var tw: int = fw + 2
	var th: int = rows.size() + 2
	var big := th > TILE
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	for j in th:
		for i in tw:
			var edge := i == 0 or j == 0 or i == tw - 1 or j == th - 1
			var bg := edge or out[(j - 1) * fw + (i - 1)] == 1
			var hatch := not edge and bg and i * 15 / tw + j * 15 / th > 15 and (i - j + 60) % 3 == 0
			if hatching:
				hatch = not edge and bg and _tincture(color, i, j)
			var c := INK if edge else (shade if hatch else wash_c)
			var xs := [1, tw - 2] if tw <= TILE else [1, tw / 2, tw - 2]
			var ys := [1, th - 2] if tw <= TILE else [1, th / 2, th - 2]
			if big and i in xs and j in ys and not (i == tw / 2 and j == th / 2):
				c = GOLD
			img.set_pixel(i, j, c)
	for j in th - 2:
		for i in fw:
			var ch: String = rows[j][i]
			if ch != ".":
				img.set_pixel(i + 1, j + 1, _fig_color(ch, wash, shade, PAPER if color < DARK else DARK_STEEL))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## TILE x TILE stone wall in three courses (the HP label is drawn on top at runtime). A merged wall
## (two walls in one) is bound with iron straps and gold rivets above and below the label.
static func wall_tex(merged: bool = false) -> Texture2D:
	var key := "wallM" if merged else "wall"
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	for j in TILE:
		for i in TILE:
			var edge := i == 0 or j == 0 or i == TILE - 1 or j == TILE - 1
			var course := 0 if j < 6 else (1 if j < 12 else 2)
			var joint := j == 6 or j == 12 or ((i == 3 or i == 15) if course == 1 else i == 9)
			var high := j % 6 == 1 or ((i == 4 or i == 16) if course == 1 else (i == 10 or i == 1))
			var c := INK if edge or joint else (PAPER if high else STONE)
			if merged and not edge and (j == 3 or j == 15):
				c = GOLD if i in [4, 9, 14] else INK
			img.set_pixel(i, j, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Banner shapes: "" a formation's (1x3 cells, swallowtail), "elite" (1x2, a point), "champion" (2x2, a
## gonfalon with three tails).
static func banner_size(shape: String) -> Vector2i:
	match shape:
		"elite":
			return Vector2i(TILE, ELITE_ROWS)
		"champion":
			return Vector2i(CELL + TILE, ELITE_ROWS)
	return Vector2i(TILE, BANNER_ROWS)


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
	var wash_c: Color = team(color)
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
			var c := wash_c
			if silhouette:
				c = Color.WHITE
			elif _banner_edge(i, j, shape):
				c = INK
			elif trim and (_banner_edge(i - 1, j, shape) or _banner_edge(i + 1, j, shape)
					or _banner_edge(i, j - 1, shape) or _banner_edge(i, j + 1, shape)):
				c = GOLD
			elif hatching:
				if _tincture(color, i, j):
					c = shade
			elif i * TILE / size.x + (j % TILE) > TILE + 4 and (i - j + 60) % 3 == 0:
				c = shade
			img.set_pixel(i + 1, j, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 13x14 banner charge for a unit type, with its ink outline.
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
	var key := "board%d_%dx%d" % [side, w, h]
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


# ---------------------------------------------------------------- drawing on a screen's art grid
## The map and menu screens draw through these from their _draw(): ci is the CanvasItem drawing, o where
## the art grid's (0, 0) is in its local units; x, y, w and h are art pixels.

static func rect(ci: CanvasItem, o: Vector2, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(o.x + x * SCALE, o.y + y * SCALE, w * SCALE, h * SCALE), c)


static func frame(ci: CanvasItem, o: Vector2, x: float, y: float, w: float, h: float, c: Color) -> void:
	rect(ci, o, x, y, w, 1, c)
	rect(ci, o, x, y + h - 1, w, 1, c)
	rect(ci, o, x, y + 1, 1, h - 2, c)
	rect(ci, o, x + w - 1, y + 1, 1, h - 2, c)


## Width of the menu mark plus its gap: a hero panel's text starts this far to the right.
const MENU_MARK_W := 10


## The menu mark at the left of a hero panel (tapping the panel opens the pause menu): three ink bars, 7x5,
## centred in a 20-pixel panel whose top is y.
static func menu_mark(ci: CanvasItem, o: Vector2, x: float, y: float) -> void:
	for k in 3:
		rect(ci, o, x, y + 8 + k * 2, 7, 1, INK)


static func tex(ci: CanvasItem, o: Vector2, t: Texture2D, x: float, y: float, mod: Color = Color.WHITE,
		sc: int = 1) -> void:
	ci.draw_texture_rect(t, Rect2(o.x + x * SCALE, o.y + y * SCALE, t.get_width() * SCALE * sc,
		t.get_height() * SCALE * sc), false, mod)


## 3x5 text in capitals; returns its width. opts: "first" (the first letter's colour), "outline" (a
## 1-pixel halo in that colour, to read over lines), "scale".
static func text(ci: CanvasItem, o: Vector2, s: String, x: float, y: float, col: Color,
		opts: Dictionary = {}) -> int:
	s = s.to_upper()
	var sc: int = opts.get("scale", 1)
	for k in s.length():
		var gx := x + k * 4 * sc
		if opts.has("outline"):
			var halo := glyph(s[k], false, true)
			if halo != null:
				tex(ci, o, halo, gx - sc, y - sc, opts["outline"], sc)
		var g := glyph(s[k], false)
		if g != null:
			tex(ci, o, g, gx, y, opts["first"] if k == 0 and opts.has("first") else col, sc)
	return text_width(s) * sc


## s in lines of 3x5 text (sc times larger) no wider than max_px, broken at spaces and at "\n".
static func wrap(s: String, max_px: int, sc: int = 1) -> Array:
	var per := maxi(1, (max_px + 1) / (4 * sc)) ## characters per line
	var lines: Array = []
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" ", false):
			while word.length() > per: # a word longer than a line is cut
				if line != "":
					lines.append(line)
					line = ""
				lines.append(word.left(per))
				word = word.substr(per)
			if line == "":
				line = word
			elif line.length() + 1 + word.length() <= per:
				line += " " + word
			else:
				lines.append(line)
				line = word
		if line != "":
			lines.append(line)
		elif para.strip_edges() == "" and not lines.is_empty(): # "\n\n": a blank line between paragraphs
			lines.append("")
	return lines


## Parchment with a double ink frame and gold-studded corners.
static func paper(ci: CanvasItem, o: Vector2, r: Rect2i) -> void:
	tex(ci, o, board_tex(0, r.position.x, r.position.y, r.size.x, r.size.y), r.position.x, r.position.y)
	frame(ci, o, r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2, INK)
	frame(ci, o, r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, INK)
	for k in 4:
		var cx := r.position.x - 1 if k % 2 == 0 else r.end.x - 3
		var cy := r.position.y - 1 if k < 2 else r.end.y - 3
		rect(ci, o, cx, cy, 4, 4, INK)
		rect(ci, o, cx + 1, cy + 1, 2, 2, GOLD)


## A troop's portrait, TILE x TILE: its tile's top cell, centred (an elite's or champion's head), with a
## count badge in the corner if count > 0.
static func portrait(ci: CanvasItem, o: Vector2, uid: String, color: int, x: float, y: float,
		count: int = 0) -> void:
	var t := unit_tex(uid, color)
	var cx := (t.get_width() - TILE) / 2
	ci.draw_texture_rect_region(t, Rect2(o.x + x * SCALE, o.y + y * SCALE, TILE * SCALE, TILE * SCALE),
		Rect2(cx, 0, TILE, TILE))
	frame(ci, o, x, y, TILE, TILE, INK)
	if count > 0:
		var s := str(count)
		var bw := text_width(s) + 2
		rect(ci, o, x + TILE - bw, y + TILE - 7, bw, 7, INK)
		text(ci, o, s, x + TILE - bw + 1, y + TILE - 6, PAPER)


## A woodcut rule centred on cx: an ink line with a gold lozenge in the middle and ink dots at the ends.
static func rule(ci: CanvasItem, o: Vector2, cx: float, y: float, half: int) -> void:
	rect(ci, o, cx - half, y + 1, 2 * half + 1, 1, INK)
	rect(ci, o, cx - half - 3, y + 1, 1, 1, INK)
	rect(ci, o, cx + half + 3, y + 1, 1, 1, INK)
	rect(ci, o, cx - 1, y, 3, 3, INK)
	rect(ci, o, cx, y + 1, 1, 1, GOLD)
	rect(ci, o, cx - 2, y + 1, 1, 1, INK)
	rect(ci, o, cx + 2, y + 1, 1, 1, INK)
