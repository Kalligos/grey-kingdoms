class_name Synth
extends RefCounted
## Every sound and tune is synthesized here in code, with no audio files, the way PixelArt draws the art.
## These are quiet placeholders until the presentation milestone.
## Plucked strings come from one Karplus-Strong pluck (a lute/harp-like tone) read faster or slower
## for each pitch. Effects are shaped noise and tones. The two tunes are original, in D Dorian.

const RATE := 22050
const REF_HZ := 220.0
const SFX := ["tap", "drop", "form", "wall", "link", "ability", "charge", "hit", "break", "hero", "win", "lose"]

## [beat, midi note, length in beats, gain]. Camp: 3/4 at 72 bpm, 12 bars. Battle: 4/4 at 96 bpm, 8 bars.
const CAMP_BPM := 72.0
const CAMP_BEATS := 36
const CAMP_TUNE := [
	[0, 69, 2], [2, 67, 1], [3, 65, 1], [4, 64, 1], [5, 62, 1], [6, 64, 1], [7, 65, 1], [8, 67, 1],
	[9, 69, 3], [12, 72, 2], [14, 71, 1], [15, 69, 1], [16, 67, 1], [17, 65, 1], [18, 67, 1.5],
	[19.5, 65, 0.5], [20, 64, 1], [21, 62, 3], [24, 65, 1], [25, 69, 1], [26, 74, 1], [27, 72, 2],
	[29, 69, 1], [30, 67, 1], [31, 65, 1], [32, 64, 1], [33, 62, 3],
]
const CAMP_ROOTS := [50, 50, 48, 45, 48, 53, 48, 50, 50, 53, 48, 50] ## one per bar
const BATTLE_BPM := 96.0
const BATTLE_BEATS := 32
const BATTLE_TUNE := [
	[0, 62, 1], [1, 62, 0.5], [1.5, 64, 0.5], [2, 65, 1], [3, 62, 1], [4, 60, 1], [5, 62, 1], [6, 64, 2],
	[8, 65, 1], [9, 67, 1], [10, 69, 1], [11, 67, 0.5], [11.5, 65, 0.5], [12, 64, 1], [13, 60, 1],
	[14, 62, 2], [16, 69, 1], [17, 69, 0.5], [17.5, 67, 0.5], [18, 65, 1], [19, 69, 1], [20, 67, 1],
	[21, 65, 1], [22, 64, 2], [24, 65, 0.5], [24.5, 64, 0.5], [25, 62, 1], [26, 60, 1], [27, 64, 1],
	[28, 62, 3],
]
const BATTLE_ROOTS := [50, 48, 53, 48, 53, 48, 48, 50]

static var _cache := {}
static var _pluck := PackedFloat32Array()
static var _pluck_hz := REF_HZ


static func hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## A short effect, built on first use.
static func sfx(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	var d := PackedFloat32Array()
	d.resize(int(_sfx_len(sound) * RATE))
	match sound:
		"tap":
			_tone(d, 0.0, 0.05, 900.0, 650.0, 0.35)
			_noise(d, 0.0, 0.02, 0.5, 0.15)
		"drop":
			_tone(d, 0.0, 0.09, 230.0, 140.0, 0.5)
			_noise(d, 0.0, 0.05, 0.2, 0.25)
		"form":
			_noise(d, 0.0, 0.28, 0.12, 0.35, 0.1)
			_add_pluck(d, 0.06, hz(69), 0.9, 0.45)
			_add_pluck(d, 0.12, hz(74), 0.9, 0.4)
		"wall":
			_tone(d, 0.0, 0.18, 120.0, 70.0, 0.6)
			_noise(d, 0.0, 0.14, 0.08, 0.45)
		"link":
			_add_pluck(d, 0.0, hz(74), 0.6, 0.45)
			_add_pluck(d, 0.09, hz(81), 0.6, 0.45)
		"ability":
			for i in 4:
				_add_pluck(d, i * 0.07, hz([62, 69, 74, 78][i]), 0.8, 0.4)
		"charge":
			_noise(d, 0.0, 0.24, 0.35, 1.6, 0.12)
		"hit":
			for f in [620.0, 1480.0, 2390.0, 3570.0]:
				_tone(d, 0.0, 0.14, f, f * 0.98, 0.14)
			_noise(d, 0.0, 0.03, 0.6, 0.3)
		"break":
			_noise(d, 0.0, 0.2, 0.3, 0.5)
			_tone(d, 0.0, 0.12, 170.0, 80.0, 0.4)
		"hero":
			_tone(d, 0.0, 0.38, 150.0, 50.0, 0.8)
			_noise(d, 0.0, 0.3, 0.1, 0.5)
		"win":
			for i in 4:
				_add_pluck(d, i * 0.13, hz([62, 65, 69, 74][i]), 1.2, 0.45)
		"lose":
			for i in 4:
				_add_pluck(d, i * 0.26, hz([69, 65, 62, 57][i]), 1.2, 0.45)
	var w := _wav(d, false)
	_cache[sound] = w
	return w


static func _sfx_len(sound: String) -> float:
	match sound:
		"form", "ability": return 1.1
		"link": return 0.7
		"win": return 1.6
		"lose": return 2.0
		"hero": return 0.4
	return 0.3


## A looping background tune ("camp" or "battle"). The first build takes a moment, so it yields to the
## running game every few milliseconds: call it with await.
static func music(track: String, tree: SceneTree) -> AudioStreamWAV:
	var key := "music_" + track
	if _cache.has(key):
		return _cache[key]
	var battle := track == "battle"
	var beat := 60.0 / (BATTLE_BPM if battle else CAMP_BPM)
	var beats: int = BATTLE_BEATS if battle else CAMP_BEATS
	var per_bar := 4 if battle else 3
	var d := PackedFloat32Array()
	d.resize(int(beats * beat * RATE))
	var t0 := Time.get_ticks_msec()
	var notes: Array = []
	for n in (BATTLE_TUNE if battle else CAMP_TUNE):
		notes.append([n[0], n[1], n[2], 0.34])
	var roots: Array = BATTLE_ROOTS if battle else CAMP_ROOTS
	for bar in roots.size():
		var r: int = roots[bar]
		notes.append([bar * per_bar, r, per_bar, 0.26])
		notes.append([bar * per_bar + (2 if battle else 1.5), r + 7, 1.0, 0.16])
	for n in notes:
		_add_pluck(d, n[0] * beat, hz(n[1]), n[2] * beat + 0.5, n[3])
		if Time.get_ticks_msec() - t0 > 8:
			await tree.process_frame
			t0 = Time.get_ticks_msec()
	if battle:
		var drum := PackedFloat32Array()
		drum.resize(int(0.3 * RATE))
		_tone(drum, 0.0, 0.3, 130.0, 55.0, 0.5)
		_noise(drum, 0.0, 0.08, 0.15, 0.3)
		for b in beats:
			if b % 2 == 0:
				_mix(d, drum, b * beat, 0.7 if b % 4 == 0 else 0.45)
			if b % 4 == 3:
				_mix(d, drum, (b + 0.5) * beat, 0.25)
	else: # a soft drone on D and A, tuned to whole cycles per loop so the loop point doesn't click
		var secs := d.size() / float(RATE)
		var w_d := TAU * roundf(hz(50) * secs) / d.size()
		var w_a := TAU * roundf(hz(57) * secs) / d.size()
		for i in d.size():
			var swell := 0.75 + 0.25 * sin(TAU * i / d.size())
			d[i] += (sin(w_d * i) + 0.3 * sin(w_d * 2.0 * i) + 0.6 * sin(w_a * i)) * 0.045 * swell
			if i % 20000 == 0 and Time.get_ticks_msec() - t0 > 8:
				await tree.process_frame
				t0 = Time.get_ticks_msec()
	var w: AudioStreamWAV = await _wav_async(d, tree)
	_cache[key] = w
	return w


# ---------------------------------------------------------------- building blocks

## The reference pluck: Karplus-Strong at about 220 Hz, about 2.6 s long.
static func _ref() -> void:
	if not _pluck.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := int(round(RATE / REF_HZ - 0.5))
	_pluck_hz = RATE / (n + 0.5) # the averaging filter adds half a sample to the loop
	var buf := PackedFloat32Array()
	buf.resize(n)
	var soft := 0.0
	for i in n:
		soft = soft * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45 # a softer, warmer pluck
		buf[i] = soft
	_pluck.resize(int(2.6 * RATE))
	var idx := 0
	for i in _pluck.size():
		var nxt := (idx + 1) % n
		var v := buf[idx]
		_pluck[i] = v
		buf[idx] = 0.996 * 0.5 * (v + buf[nxt])
		idx = nxt


## Mix a plucked note into d at time t (seconds), wrapping past the end (for seamless loops).
static func _add_pluck(d: PackedFloat32Array, t: float, freq: float, max_len: float, gain: float) -> void:
	_ref()
	var r := freq / _pluck_hz
	var n := mini(int((_pluck.size() - 2) / r), int(max_len * RATE))
	var fade := int(0.06 * RATE)
	var s0 := int(t * RATE)
	var total := d.size()
	for i in n:
		var pos := i * r
		var j := int(pos)
		var v := lerpf(_pluck[j], _pluck[j + 1], pos - j) * gain
		if i > n - fade:
			v *= float(n - i) / fade
		d[(s0 + i) % total] += v


## A tone gliding from f0 to f1 with a quick attack and a falling tail.
static func _tone(d: PackedFloat32Array, t: float, dur: float, f0: float, f1: float, gain: float) -> void:
	var n := int(dur * RATE)
	var s0 := int(t * RATE)
	var ph := 0.0
	for i in mini(n, d.size() - s0):
		var k := float(i) / n
		ph += TAU * lerpf(f0, f1, k) / RATE
		d[s0 + i] += sin(ph) * pow(1.0 - k, 3.0) * minf(1.0, i / (0.003 * RATE)) * gain


## Noise through a one-pole low-pass (cut 0..1: lower is duller), rising over `attack` seconds.
static func _noise(d: PackedFloat32Array, t: float, dur: float, cut: float, gain: float,
		attack: float = 0.002) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := int(dur * RATE)
	var s0 := int(t * RATE)
	var a := maxf(1.0, attack * RATE)
	var lp := 0.0
	for i in mini(n, d.size() - s0):
		lp += cut * (rng.randf_range(-1.0, 1.0) - lp)
		var k := float(i) / n
		d[s0 + i] += lp * minf(1.0, i / a) * pow(1.0 - k, 2.0) * gain


static func _mix(d: PackedFloat32Array, src: PackedFloat32Array, t: float, gain: float) -> void:
	var s0 := int(t * RATE)
	for i in src.size():
		d[(s0 + i) % d.size()] += src[i] * gain


static func _wav(d: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(d.size() * 2)
	for i in d.size():
		bytes.encode_s16(i * 2, int(clampf(d[i], -1.0, 1.0) * 32767.0))
	return _stream(bytes, d.size(), loop)


static func _wav_async(d: PackedFloat32Array, tree: SceneTree) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(d.size() * 2)
	var t0 := Time.get_ticks_msec()
	for i in d.size():
		bytes.encode_s16(i * 2, int(clampf(d[i], -1.0, 1.0) * 32767.0))
		if i % 20000 == 0 and Time.get_ticks_msec() - t0 > 8:
			await tree.process_frame
			t0 = Time.get_ticks_msec()
	return _stream(bytes, d.size(), true)


static func _stream(bytes: PackedByteArray, frames: int, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = frames
	return w
