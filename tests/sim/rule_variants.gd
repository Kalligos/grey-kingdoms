extends BattleSide
## The vertical-matching rules compared before the game adopted D. For the rule sims only.
##   A: colour only. Power = sum of the members' ATK, charge = the slowest member (the rule before D).
##   B: colour and type must both match to stack. Stats as A.
##   C: as A, but if all three share a type, power x (1 + pure_bonus).
##   D: the game's own rule (BattleSide._make_formation): the formation fights as one troop type.

var rule := "D"
var pure_bonus := 0.25


func clone() -> BattleSide:
	var s = super.clone()
	s.rule = rule
	s.pure_bonus = pure_bonus
	return s


func chains(a: Variant, b: Variant) -> bool:
	return super.chains(a, b) and (rule != "B" or a["unit"] == b["unit"])


func _make_formation(members: Array) -> Dictionary:
	if rule == "D":
		return super._make_formation(members)
	var ids: Array = []
	var atk := 0.0
	var charge := 0
	var meter_bonus := 0
	for m in members:
		var d: Dictionary = GameData.UNITS[m["unit"]]
		ids.append(m["unit"])
		atk += d["atk"]
		charge = maxi(charge, d["charge"])
		meter_bonus += d["meter"]
	var pure: bool = ids.count(ids[0]) == 3
	if rule == "C" and pure:
		atk *= 1.0 + pure_bonus
	return _formation(members[0]["color"], atk, charge, meter_bonus, ids, ids[0] if pure else "mixed",
		"pure" if pure else "mixed")
