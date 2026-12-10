class_name Chapter0
## Chapter 0: Rook's story, the tutorial (the user, 2026-12-10; DESIGN.md, Campaign, Chapter 0). Three
## points in his life: training in his home town at level 1 with Hadrik as his teacher; the middle of a war
## at levels 3-5, ending with Hadrik's sacrifice and Rook coming home to his wife and child; his last days
## at level 7, two fights against an unknown army, then his death at the Dark Knight's hands.
##
## For now a skeleton that runs through every kind of step (2026-12-10, building step 1: the campaign
## framework). The town map and drills, the war road and its camp, and the last fights fill it in next.
## The script's format is in Chapters.

const DATA := {
	"title": "Chapter 0: Rook",
	"hero": "rook",
	"steps": [
		{"kind": "card", "part": "Part One: The Town", "title": "Part One\nThe Town",
			"body": "Hollin, a market town on the river road. Rook is sixteen, and old Hadrik, captain of the watch, has agreed to teach him to lead."},
		{"kind": "hero", "level": 1, "per_slot": 5, "big": {}},
		{"kind": "scene", "id": "yard"},
		{"kind": "battle", "id": "spar"},
		{"kind": "scene", "id": "after_spar"},
		{"kind": "card", "part": "Part Two: The War", "title": "Part Two\nThe War",
			"body": "Twelve years later. The Marsh Warband has crossed the river, and Rook is Captain of the Grey Company, with Hadrik at his side."},
		{"kind": "hero", "level": 3, "per_slot": 7, "big": {"knight": 2}, "troops": {"spear": 2, "archer": 2, "man_at_arms": 2}},
		{"kind": "scene", "id": "ford"},
		{"kind": "battle", "id": "causeway"},
		{"kind": "scene", "id": "home"},
		{"kind": "card", "part": "Part Three: The Last Days", "title": "Part Three\nThe Last Days",
			"body": "Years after the war, Rook keeps the watch at Hollin. One morning there is smoke in the east, and an army that flies no banner."},
		{"kind": "hero", "level": 7, "big": {"knight": 2, "destrier": 1}, "troops": {"spear": 3, "archer": 3, "man_at_arms": 3}},
		{"kind": "battle", "id": "gate"},
		{"kind": "scene", "id": "last"},
		{"kind": "end", "title": "End of Chapter 0",
			"body": "Rook's story is told. Chapter 1, with Wren grown up, is still to come."},
	],
	"scenes": {
		"yard": {"place": "The training yard, Hollin", "when": "Spring, early morning",
			"top": ["hadrik"], "bottom": ["rook_young"],
			"titles": {"hadrik": "Captain of the watch"},
			"lines": [
				["hadrik", "You're late, boy."],
				["rook_young", "The baker's cart lost a wheel on Mill Lane. I helped Maren carry the loaves."],
				["hadrik", "Helped. Hmph. An army doesn't wait for loaves."],
				["hadrik", "Take the practice banners. You lead the left of the yard, I lead the right."],
				["rook_young", "Against you? Already?"],
				["hadrik", "The best way to learn where the blows come from is to stand in front of them."],
				["hadrik", "Three of a colour in a file and they march. Go on."]]},
		"spar_tip": {"place": "The training yard, Hollin", "when": "The spar",
			"top": ["hadrik"], "bottom": ["rook_young"],
			"titles": {"hadrik": "Captain of the watch"},
			"lines": [
				["hadrik", "Watch my banners' numbers. When one runs down to nothing, it strikes."],
				["hadrik", "Put a wall in its way, three of yours side by side, or a banner of your own."],
				["rook_young", "Walls across, banners down. Got it."]]},
		"after_spar": {"place": "The training yard, Hollin", "when": "Noon",
			"top": ["hadrik"], "bottom": ["rook_young"],
			"titles": {"hadrik": "Captain of the watch"},
			"lines": [
				["rook_young", "I beat you!"],
				["hadrik", "You beat an old man with a stick in a yard. The Marsh Warband won't be so kind."],
				["hadrik", "Not bad, though. Not good. But not bad."],
				["hadrik", "Tomorrow, again. Dawn. And no loaves."]]},
		"ford": {"place": "The camp at Ostry Ford", "when": "Evening",
			"top": ["hadrik"], "bottom": ["rook"],
			"lines": [
				["hadrik", "Scouts are back, Captain. The Marsh Warband burned the mill at Ostry Ford."],
				["rook", "Survivors?"],
				["hadrik", "A handful. The miller's lad says they're camped on the old causeway, thirty strong."],
				["rook", "Then we march at first light. How many can we field?"],
				["hadrik", "Forty spears, a dozen bows, two knights. And me, for what one eye is worth."],
				["rook", "One eye on the road is all I need from you, Hadrik."],
				["hadrik", "Hmph. Then I'll keep it on you. Last time you wandered off a cliff."],
				["rook", "It was a hill."],
				["hadrik", "It was a cliff by the time you'd finished falling down it."]]},
		"home": {"place": "Hollin", "when": "The war's end, autumn",
			"top": ["maren", "wren"], "bottom": ["rook"],
			"titles": {"rook": "Home from the war"},
			"lines": [
				["maren", "You're home."],
				["rook", "I'm home. For good, this time."],
				["wren", "Papa! Did you bring me a sword?"],
				["rook", "Hadrik's. He'd want you to have it. When you're older."],
				["maren", "Come inside. You can tell us about him when you're ready."]]},
		"last": {"place": "The gate of Hollin", "when": "Dusk",
			"top": ["dark_knight"], "bottom": ["rook"],
			"titles": {"rook": "Captain of the watch"},
			"lines": [
				["dark_knight", "You fought well, Captain. Better than any we have met."],
				["rook", "Then turn around. Hollin isn't worth what it'll cost you."],
				["dark_knight", "It was never the town we came for."],
				["rook", "Wren, stay hidden. Whatever happens, stay hidden."]]},
	},
	"battles": {
		"spar": {"label": "Practice",
			"enemy": {"name": "Hadrik", "slots": ["spear", "archer", "man_at_arms"], "per_slot": 5, "level": 1,
				"hp_share": 0.6},
			"events": [{"turn": 2, "scene": "spar_tip"}],
			"lost": "Hadrik offers you a hand up. \"Again.\""},
		"causeway": {"label": "Battle",
			"enemy": {"name": "Marsh Warband", "slots": ["spear", "brute", "archer"], "per_slot": 7, "level": 3,
				"big": {"wodewose": 1}, "hp_share": 0.5, "troops": {"spear": 2, "brute": 2, "archer": 2}},
			"gold": 30, "levels": 1,
			"lost": "The Company falls back across the ford to regroup."},
		"gate": {"label": "Battle",
			"enemy": {"name": "The Bannerless", "slots": ["brute", "shield", "rider"], "per_slot": 8, "level": 7,
				"big": {"warden": 2, "castellan": 1}, "hp_share": 0.6,
				"troops": {"brute": 3, "shield": 3, "rider": 3, "warden": 2, "castellan": 1}},
			"lost": "The watch falls back behind the gate. They will come again at dawn."},
	},
}
