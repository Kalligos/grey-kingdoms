extends BattleSide
## Rule variants for the balance sims only. The game itself always plays rule "D" with no extras.
##
## Vertical-matching rules compared before the game adopted D (A-C use today's unit stats, so compare
## them with each other, not with older runs):
##   A: colour only. Power = sum of the members' ATK, charge = the slowest member (the rule before D).
##   B: colour and type must both match to stack. Stats as A.
##   C: as A, but if all three share a type, power x (1 + pure_bonus).
##   D: the game's own rule (BattleSide._make_formation): the formation fights as one troop type.
## Extras that can be tried on top:
##   power_scale:  multiplies every formation's attack before hero bonuses.
##   champ_hp:     if 0 or more, every champion's toughness while it waits (GameData.CHAMPIONS hp).
##   champ_family: a champion only charges with 4 units of its own family (the game takes any 4 of its
##                 colour, and 4 of its family make it empowered).
##   elite_scale / champ_scale: multiply elites' / champions' ATK.
##   fusion:       "double" (the game: the front banner gains its own power again), "add" (it gains the
##                 new banner's power) or "none".
##   skills:       false turns off every unit skill (GameData.SKILLS).
##   atk_plus:     troop id -> ATK added to it (e.g. {"brute": -1}).
##   rest_turns:   in-battle tiredness. Units of a formation that struck rest this many of their
##                 side's turns before they return to the reserve.

var rule := "D"
var pure_bonus := 0.25
var power_scale := 1.0
var rest_turns := 0
var champ_family := false
var champ_hp := -1
var elite_scale := 1.0
var champ_scale := 1.0
var fusion := "double"
var skills := true
var atk_plus := {}
var resting: Array = [] ## [unit id, turns left]


func clone() -> BattleSide:
	var s = super.clone()
	s.rule = rule
	s.pure_bonus = pure_bonus
	s.power_scale = power_scale
	s.rest_turns = rest_turns
	s.champ_family = champ_family
	s.champ_hp = champ_hp
	s.elite_scale = elite_scale
	s.champ_scale = champ_scale
	s.fusion = fusion
	s.skills = skills
	s.atk_plus = atk_plus
	s.resting = resting.duplicate(true)
	return s


func chains(a: Variant, b: Variant) -> bool:
	return super.chains(a, b) and (rule != "B" or a["unit"] == b["unit"])


func _make_formation(members: Array) -> Dictionary:
	if rule == "D":
		return super._make_formation(members)
	var ids: Array = []
	for m in members:
		ids.append(m["unit"])
	var atk := 0.0
	var charge := 0
	var meter_bonus := 0
	for u in ids:
		var d: Dictionary = GameData.UNITS[u]
		atk += d["atk"]
		charge = maxi(charge, d["charge"])
		meter_bonus += d["meter"]
	var pure: bool = ids.count(ids[0]) == 3
	if rule == "C" and pure:
		atk *= 1.0 + pure_bonus
	return _formation(members[0]["color"], atk, charge, meter_bonus, ids, ids[0] if pure else "mixed",
		"pure" if pure else "mixed")


func _formation(color: int, atk: float, charge: int, meter_bonus: int, ids: Array, troop: String,
		rank: String) -> Dictionary:
	var f := super._formation(color, atk * power_scale, charge, meter_bonus, ids, troop, rank)
	if not skills:
		f["skill"] = ""
	return f


func strike(c: int, pid: int, enemy: BattleSide) -> Dictionary:
	var n := 0
	var idx := _index_of(columns[c], pid)
	if idx >= 0:
		n = columns[c][idx]["members"].size()
	var res := super.strike(c, pid, enemy)
	if rest_turns > 0 and not res.is_empty():
		for i in n: # strike() just put the members at the end of the reserve
			resting.append([reserve.pop_back(), rest_turns])
	return res


func tick_formations(amount: int = 1) -> Array:
	var still: Array = []
	for r in resting:
		r[1] -= amount
		if r[1] <= 0:
			reserve.append(r[0])
		else:
			still.append(r)
	resting = still
	return super.tick_formations(amount)


func _joins_champion(champ: Dictionary, q: Variant) -> bool:
	if not super._joins_champion(champ, q):
		return false
	return not champ_family \
		or GameData.UNITS[q["unit"]]["family"] == GameData.CHAMPIONS[champ["unit"]]["family"]


func new_unit(unit_id: String, color: int) -> Dictionary:
	var p := super.new_unit(unit_id, color)
	if champ_hp >= 0 and p["kind"] == "champion":
		p["hp"] = champ_hp
	return p


func stat(unit_id: String, key: String) -> float:
	var v := super.stat(unit_id, key)
	if key == "atk":
		v += float(atk_plus.get(unit_id, 0))
	if key == "atk" and GameData.is_elite(unit_id):
		v = roundf(v * elite_scale)
	elif key == "atk" and GameData.is_champion(unit_id):
		v = roundf(v * champ_scale)
	return v


func _can_fuse(a: Dictionary, b: Dictionary) -> bool:
	return fusion != "none" and super._can_fuse(a, b)


func _fuse_gain(a: Dictionary, b: Dictionary) -> int:
	return int(b["base"]) if fusion == "add" else super._fuse_gain(a, b)
