class_name ContentDef
extends RefCounted
## Shared by the typed content definitions (UnitDef, HeroDef, ItemDef). GameData writes the content as
## literal tables (short, with readable diffs) and turns each entry into one of these the first time it
## is read. A key the class doesn't have is an error, so a typo can't pass as a missing value.

var id := ""
var name := ""
var desc := ""


func fill(id_: String, d: Dictionary) -> ContentDef:
	id = id_
	for k in d:
		if not k in self:
			push_error("%s %s: unknown key %s" % [get_script().resource_path.get_file(), id_, k])
			continue
		set(k, d[k])
	return self
