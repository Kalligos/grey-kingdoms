extends Node
## Autoload "Sound": plays Synth's effects and background music. Volumes are fixed for now; the
## settings page will get sliders.

const SFX_DB := -6.0
const MUSIC_DB := -11.0
const VOICES := 8
const MIN_GAP_MS := 45 ## the same effect is not restarted faster than this (skipped animations)

var _players: Array = []
var _music: AudioStreamPlayer
var _last := {}
var _want := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	add_child(_music)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, pitch: float = 1.0, db: float = 0.0) -> void:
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
	voice.volume_db = SFX_DB + db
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
	create_tween().tween_property(_music, "volume_db", MUSIC_DB, 1.5)
