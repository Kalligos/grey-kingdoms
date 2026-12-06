class_name SaveGame
extends RefCounted
## The save slots (the user, 2026-12-06: 3 slots, each holding a quick-fight run until the campaign
## exists). A slot is one file: {"version", "meta" (what the slot list shows), "data" (RunState.to_dict)},
## stored with FileAccess.store_var, which keeps ints, floats and vectors apart and never decodes objects.
## A write goes to a temporary file that then replaces the slot, so a phone killing the app mid-write
## keeps the last good save (read falls back to the temporary file if the swap didn't finish).
## No autoloads here, so tests can use it.

const SLOTS := 3
const VERSION := 1

static var dir := "user://saves" ## tests point this elsewhere


static func path(slot: int) -> String:
	return "%s/slot_%d.save" % [dir, slot + 1]


static func write(slot: int, meta: Dictionary, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var m := meta.duplicate()
	m["saved_at"] = int(Time.get_unix_time_from_system())
	var p := path(slot)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write %s" % tmp)
		return false
	f.store_var({"version": VERSION, "meta": m, "data": data})
	f.close()
	if DirAccess.rename_absolute(tmp, p) != OK: # some platforms won't rename onto an existing file
		DirAccess.remove_absolute(p)
		return DirAccess.rename_absolute(tmp, p) == OK
	return true


## {"version", "meta", "data"}, or {} if the slot is empty or unreadable.
static func read(slot: int) -> Dictionary:
	for p in [path(slot), path(slot) + ".tmp"]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var v: Variant = f.get_var(false)
		if v is Dictionary and int(v.get("version", 0)) == VERSION and v.get("data") is Dictionary:
			return v
	return {}


## What the slot list shows ({} for an empty slot).
static func meta(slot: int) -> Dictionary:
	return read(slot).get("meta", {})


static func erase(slot: int) -> void:
	var gone := false
	for p in [path(slot), path(slot) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
			gone = true
	if gone:
		_touch()


## The web build copies user:// into the browser's IndexedDB only after a file is written, so a removal
## alone would come back on the next visit: write a marker file to make it sync.
static func _touch() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/sync.marker", FileAccess.WRITE)
	if f != null:
		f.store_8(1)
		f.close()


## The slot saved most recently, or -1 if every slot is empty.
static func latest() -> int:
	var best := -1
	var at := -1
	for i in SLOTS:
		var m := meta(i)
		if not m.is_empty() and int(m.get("saved_at", 0)) > at:
			at = int(m.get("saved_at", 0))
			best = i
	return best


## "just now", "5 min ago", "3 h ago", "2 days ago".
static func age(saved_at: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - saved_at
	if s < 60:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400:
		return "%d h ago" % (s / 3600)
	var d := s / 86400
	return "%d day%s ago" % [d, "" if d == 1 else "s"]
