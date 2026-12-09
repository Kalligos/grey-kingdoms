class_name ArmyDef
extends ContentDef
## An army with no leader, met in ordinary battles (GameData.armies, ARMY_DATA): no passive and no ability.
## Elites and the keep are led by enemy heroes (HeroDef).

var slots: Array = [] ## its 3 core slots' troops
var elite := "" ## the elite it fields once its level allows (RunState.enemy_for)
