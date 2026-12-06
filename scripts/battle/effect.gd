class_name Effect
extends RefCounted
## A rule that changes how a side fights: a hero's passive, a relic, and later talents, doctrines and
## potions. Plain numbers (Whetstone's +1 power, Vesk's +20%) stay mods, summed into BattleSide.mods and
## read where the rules use them, which keeps the AI's many board copies cheap. A rule that a number can't
## express is an Effect: a mod key that Effects.make knows switches it on, and the key's value is its
## parameter ("free_reinforce": 2), so content, saves and the sims' hero overrides keep one format.
##
## BattleSide calls the hooks an effect lists in hooks(), at fixed points (the defaults change nothing):
##   on_turn_start(side)                the side's turn starts (before its banners tick)
##   reinforce_cost(side, cost) -> int  what calling reinforcements costs now (1 action before any effect)
##   on_reinforce(side, cost)           the side called reinforcements, for that cost
##   on_formation(side, f)              a banner of the side starts charging: a core formation, an elite or
##                                      a champion (it may still fuse into the banner in front of it)
##   on_wall(side, w)                   a wall of the side forms
##   on_strike(side, foe, r)            a banner of the side struck; r is strike()'s result, which the view
##                                      and the logs read, so an effect that adds damage records it there
##   on_struck(side, attacker, r)       a banner of the attacker struck this side; r as above
##   on_lost(side, p)                   the enemy destroyed a piece of the side (it is a hole now and its
##                                      units are back in the reserve)
##   on_dismiss(side, p)                the side dismissed a piece (before the gap closes)
## side, foe and attacker are BattleSides (left untyped: BattleSide makes effects).
## Effects are shared by a side's clones (the AI plans on copies), so they keep no state of their own:
## what an effect remembers during a battle goes in side.state, which is cloned and saved with the side.
## Add a hook here (and its call in BattleSide) when an effect needs one.

var key := "" ## the mod key that switched it on
var value: Variant = null ## that key's value: the effect's parameter


## The hooks this effect uses, by name. Only these are called.
func hooks() -> Array:
	return []


func on_turn_start(_side) -> void:
	pass


func reinforce_cost(_side, cost: int) -> int:
	return cost


func on_reinforce(_side, _cost: int) -> void:
	pass


func on_formation(_side, _f: Dictionary) -> void:
	pass


func on_wall(_side, _w: Dictionary) -> void:
	pass


func on_strike(_side, _foe, _r: Dictionary) -> void:
	pass


func on_struck(_side, _attacker, _r: Dictionary) -> void:
	pass


func on_lost(_side, _p: Dictionary) -> void:
	pass


func on_dismiss(_side, _p: Dictionary) -> void:
	pass
