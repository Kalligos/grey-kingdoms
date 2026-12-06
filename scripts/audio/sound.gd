extends Node
## Autoload "Sound": plays Synth's effects and background music, at the volumes set on the settings page
## (Profile.volume: "sfx" and "music", 0 to 10).

const SFX_DB := -6.0 ## at the default volume (Profile.VOLUME_DEFAULT)
const MUSIC_DB := -11.0
const VOICES := 8
const MIN_GAP_MS := 45 ## the same effect is not restarted faster than this (skipped animations)

var _players: Array = []
var _music: AudioStreamPlayer
var _last := {}
var _want := ""
var _fade: Tween = null ## the music fading in
var damp_db := 0.0 ## added to every effect: the How to play demos play theirs quieter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	add_child(_music)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## The level in dB for a volume setting: base at the default, silent at 0.
static func level_db(key: String, base: float) -> float:
	var v := Profile.volume(key)
	return -80.0 if v == 0 else base + linear_to_db(float(v) / Profile.VOLUME_DEFAULT)


## The settings page moved the music slider.
func apply_music_volume() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_music.volume_db = level_db("music", MUSIC_DB)


func play(sound: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if Profile.volume("sfx") == 0:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sound, -1000)) < MIN_GAP_MS:
		return
	_last[sound] = now
	var voice: AudioStreamPlayer = _players[0]
	for p in _players:
		if not p.playing:
			voice = p
			break
	voice.stream = Synth.sfx(sound)
	voice.pitch_scale = pitch
	voice.volume_db = level_db("sfx", SFX_DB) + db + damp_db
	voice.play()


## Switch the background loop ("camp" for menus and the map, "battle"). Fades between tracks.
func music(track: String) -> void:
	if track == _want:
		return
	_want = track
	var stream: AudioStreamWAV = await Synth.music(track, get_tree())
	if _want != track:
		return
	if _music.playing:
		var out := create_tween()
		out.tween_property(_music, "volume_db", -40.0, 0.6)
		await out.finished
		if _want != track:
			return
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", level_db("music", MUSIC_DB), 1.5)
