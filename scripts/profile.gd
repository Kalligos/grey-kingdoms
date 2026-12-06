class_name Profile
extends RefCounted
## The player, kept across runs in one small file (user://profile.cfg): their name, asked on first launch
## so playtest saves and reports show who played, and a random id that tells apart two players who chose
## the same name. The settings page keeps its values here too.

const NAME_MAX := 14 ## fits the hero panels (17 characters) with room to spare
const NAME_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -'." ## what the pixel font can draw
const VOLUME_STEPS := 10
const VOLUME_DEFAULT := 8 ## the volumes the game had before the settings page
const SPEEDS := [0.6, 0.8, 1.0, 1.3, 1.7] ## animation speed, times the "Balanced" timings
const SPEED_NAMES := ["Slow", "Calm", "Balanced", "Quick", "Fast"]
## Team palettes (PixelArt.PALETTES), chosen while colour-blind mode is off.
const PALETTE_NAMES := ["Deep pigments", "Chronicle", "Illuminated", "Earth", "Royal", "Autumn"]
## Colour-blind modes (PixelArt.set_colors): the team colours best told apart by each type, and heraldic
## hatching on tiles and banners. A mode replaces the palette.
const COLORBLIND_NAMES := ["Off", "Deuteranopia", "Protanopia", "Tritanopia"]

static var path := "user://profile.cfg"
static var _cfg: ConfigFile = null


## Points the profile at another file (the tests use their own).
static func use(p: String) -> void:
	path = p
	_cfg = null


static func _file() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(path) # no file yet: empty
	return _cfg


static func get_value(section: String, key: String, default: Variant = null) -> Variant:
	return _file().get_value(section, key, default)


## Sets a value and writes the file (on the web this is what stores it in the browser). A slider being
## dragged passes write false until the finger lifts.
static func set_value(section: String, key: String, value: Variant, write: bool = true) -> void:
	_file().set_value(section, key, value)
	if write:
		_cfg.save(path)


# ---------------------------------------------------------------- settings

## Music and effects volume, 0 (off) to VOLUME_STEPS.
static func volume(key: String) -> int:
	return clampi(int(get_value("settings", key, VOLUME_DEFAULT)), 0, VOLUME_STEPS)


## Index into SPEEDS.
static func speed_step() -> int:
	return clampi(int(get_value("settings", "speed", 2)), 0, SPEEDS.size() - 1)


static func anim_speed() -> float:
	return SPEEDS[speed_step()]


## Index into PALETTE_NAMES.
static func palette() -> int:
	return clampi(int(get_value("settings", "palette", 0)), 0, PALETTE_NAMES.size() - 1)


## Index into COLORBLIND_NAMES (0 = off).
static func colorblind() -> int:
	return clampi(int(get_value("settings", "colorblind", 0)), 0, COLORBLIND_NAMES.size() - 1)


static func player_name() -> String:
	return str(get_value("player", "name", ""))


static func has_name() -> bool:
	return player_name() != ""


## Stores the name (cleaned). The first time, it also draws the player's id.
static func set_player_name(n: String) -> void:
	if str(get_value("player", "id", "")) == "":
		var r := RandomNumberGenerator.new()
		r.randomize()
		_file().set_value("player", "id", "%08x" % (r.randi() & 0x7fffffff))
	set_value("player", "name", clean_name(n))


static func player_id() -> String:
	return str(get_value("player", "id", ""))


## Keeps what the pixel font can draw, single spaces, at most NAME_MAX characters. Letters keep their
## case (they are drawn as capitals).
static func clean_name(s: String) -> String:
	var out := ""
	for ch in s:
		if ch == " " and (out == "" or out.ends_with(" ")):
			continue
		if NAME_CHARS.contains(ch.to_upper()):
			out += ch
	return out.strip_edges().left(NAME_MAX).strip_edges()


## Removes the file (the tests start clean).
static func erase() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	_cfg = null
