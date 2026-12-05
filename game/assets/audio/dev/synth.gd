extends SceneTree
## Dev tool: synthesizes every SFX and music loop of the game as mono 22 kHz 16-bit WAV (original, procedural).
## Run:  cd game && godot --headless --path . -s res://assets/audio/dev/synth.gd   then   godot --headless --path . --import --quit
## SFX are normalized to -3 dBFS, music to -9 dBFS (under the SFX), 3 ms fades, only sine/soft partials (no square waves).
## Music buffers are written circularly (notes and echoes wrap), so the loops are seamless.

const RATE := 22050
const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_IDS: Array[String] = ["rotate", "move", "soft_drop", "hard_drop", "land", "piece_dropped", "spell_cast",
		"spell_hit", "orb_pickup", "win", "lose", "countdown_tick", "countdown_go", "ui_click", "ui_hover",
		"chaos_warning", "crumble", "wind", "earthquake"]

## id -> {bpm, root (melody base midi), scale (semitone offsets), bars, arp/mel/pad/bass levels, chords (midi lists: bass + 3 voices, one per bar)}
const TRACKS: Dictionary = {
	"music_menu": {"bpm": 84, "root": 72, "scale": [0, 2, 4, 7, 9], "bars": 16, "arp": 1.0, "mel": 0.55, "pad": 0.5, "bass": 0.6,
		"chords": [[48, 55, 64, 67], [45, 52, 60, 64], [41, 48, 57, 60], [43, 50, 59, 62]]},
	"music_meadow": {"bpm": 100, "root": 67, "scale": [0, 2, 4, 7, 9], "bars": 16, "arp": 1.0, "mel": 0.7, "pad": 0.35, "bass": 0.7,
		"chords": [[43, 50, 59, 62], [50, 57, 62, 66], [40, 47, 55, 59], [48, 55, 60, 64]]},
	"music_lake": {"bpm": 68, "root": 74, "scale": [0, 2, 4, 6, 7, 9], "bars": 12, "arp": 0.5, "mel": 0.45, "pad": 0.9, "bass": 0.4,
		"chords": [[38, 54, 57, 61], [47, 54, 57, 62], [43, 50, 54, 59], [45, 52, 57, 61]]},
	"music_shrine": {"bpm": 72, "root": 69, "scale": [0, 3, 5, 7, 10], "bars": 12, "arp": 0.7, "mel": 0.5, "pad": 0.8, "bass": 0.55,
		"chords": [[45, 52, 57, 60], [41, 48, 57, 60], [48, 55, 60, 64], [43, 50, 59, 62]]},
	"music_storm": {"bpm": 112, "root": 62, "scale": [0, 3, 5, 7, 10], "bars": 16, "arp": 0.55, "mel": 0.3, "pad": 0.7, "bass": 1.0,
		"chords": [[38, 50, 57, 62], [34, 46, 53, 58], [43, 50, 55, 58], [45, 52, 57, 61]]},
}

var _wrap := false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(SFX_DIR)
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	for id in SFX_IDS:
		_rng.seed = hash(id)
		_wrap = false
		_save(SFX_DIR + id + ".wav", call("_sfx_" + id), 0.708)
	for id: String in TRACKS:
		_rng.seed = hash(id)
		_save(MUSIC_DIR + id + ".wav", _music(TRACKS[id]), 0.355)
	quit()


# ---- output -------------------------------------------------------------------------------------

func _save(path: String, b: PackedFloat32Array, peak: float) -> void:
	var n: int = b.size()
	var m: float = 0.0001
	for v in b:
		m = maxf(m, absf(v))
	var g: float = peak / m
	var fade: int = int(RATE * 0.003)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v: float = b[i] * g
		if not _wrap:
			v *= minf(1.0, minf(float(i) / fade, float(n - i) / fade))
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.save_to_wav(path)
	print("%s  %.1f s  %d KB" % [path, float(n) / RATE, bytes.size() / 1024])


# ---- voices (all add into `b` starting at second `t0`) -----------------------------------------

func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


func _put(b: PackedFloat32Array, i: int, v: float) -> void:
	if _wrap:
		b[i % b.size()] += v
	elif i < b.size():
		b[i] += v


## Soft marimba / pluck: sine + decaying 2nd and 3rd partial.
func _pluck(b: PackedFloat32Array, t0: float, f: float, amp: float, decay: float = 4.5, dur: float = 1.0) -> void:
	var s: int = int(t0 * RATE)
	for k in int(dur * RATE):
		var t: float = float(k) / RATE
		var env: float = (1.0 - exp(-t * 700.0)) * exp(-t * decay)
		var v: float = sin(TAU * f * t) + 0.35 * sin(TAU * 2.0 * f * t) * exp(-t * 9.0) + 0.12 * sin(TAU * 3.0 * f * t) * exp(-t * 14.0)
		_put(b, s + k, v * env * amp)


## Glassy chime: sine with a high inharmonic partial.
func _bell(b: PackedFloat32Array, t0: float, f: float, amp: float, decay: float = 3.0, dur: float = 1.2) -> void:
	var s: int = int(t0 * RATE)
	for k in int(dur * RATE):
		var t: float = float(k) / RATE
		var env: float = (1.0 - exp(-t * 900.0)) * exp(-t * decay)
		var v: float = sin(TAU * f * t) + 0.25 * sin(TAU * 2.76 * f * t) * exp(-t * decay * 2.0)
		_put(b, s + k, v * env * amp)


## Slow pad: three detuned sines, long attack and release.
func _pad(b: PackedFloat32Array, t0: float, f: float, dur: float, amp: float) -> void:
	var s: int = int(t0 * RATE)
	var n: int = int(dur * RATE)
	var a: float = minf(0.7, dur * 0.4)
	for k in n:
		var t: float = float(k) / RATE
		var env: float = minf(t / a, 1.0) * minf((dur - t) / a, 1.0)
		env = env * env * (3.0 - 2.0 * env)
		var v: float = sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.004 * t + 1.0) + 0.6 * sin(TAU * f * 0.996 * t + 2.0)
		_put(b, s + k, v * env * amp * 0.45)


## Pitch sweep f0 -> f1 (exponential) with exp decay.
func _sweep(b: PackedFloat32Array, t0: float, f0: float, f1: float, dur: float, amp: float, decay: float, attack: float = 0.004) -> void:
	var s: int = int(t0 * RATE)
	var ph: float = 0.0
	var n: int = int(dur * RATE)
	for k in n:
		var t: float = float(k) / RATE
		ph += TAU * f0 * pow(f1 / f0, t / dur) / RATE
		_put(b, s + k, sin(ph) * minf(t / attack, 1.0) * exp(-t * decay) * amp)


## Low-passed noise; cutoff coefficient glides lp0 -> lp1 (0..1).
func _noise(b: PackedFloat32Array, t0: float, dur: float, amp: float, lp0: float, lp1: float, decay: float, attack: float = 0.004) -> void:
	var s: int = int(t0 * RATE)
	var y: float = 0.0
	var n: int = int(dur * RATE)
	for k in n:
		var t: float = float(k) / RATE
		y += lerpf(lp0, lp1, t / dur) * (_rng.randf_range(-1.0, 1.0) - y)
		_put(b, s + k, y * minf(t / attack, 1.0) * exp(-t * decay) * amp)


## Noise with a smooth swell envelope (sin^2 over `dur`); the lowpass opens up to `lp_peak` at the middle.
func _swell(b: PackedFloat32Array, t0: float, dur: float, amp: float, lp_lo: float, lp_peak: float, fm: float = 0.0) -> void:
	var s: int = int(t0 * RATE)
	var y1: float = 0.0
	var y2: float = 0.0
	for k in int(dur * RATE):
		var t: float = float(k) / RATE
		var env: float = pow(sin(PI * t / dur), 2.0)
		var lp: float = lerpf(lp_lo, lp_peak, env) * (1.0 + fm * sin(TAU * 0.9 * t))
		y1 += lp * (_rng.randf_range(-1.0, 1.0) - y1)
		y2 += lp * (y1 - y2)
		_put(b, s + k, y2 * env * amp)


## Wind: airy whoosh (swelling noise) with a faint high whistle.
func _sfx_wind() -> PackedFloat32Array:
	var b := _buf(3.2)
	_swell(b, 0.0, 3.2, 3.0, 0.03, 0.22, 0.25)
	for k in int(3.2 * RATE):
		var t: float = float(k) / RATE
		var env: float = pow(sin(PI * t / 3.2), 2.0)
		b[k] += sin(TAU * (620.0 + 140.0 * sin(TAU * 0.5 * t)) * t) * env * 0.05
	return b


## Earthquake: deep rumble (sub sines with tremolo + dark noise) with a few low thuds.
func _sfx_earthquake() -> PackedFloat32Array:
	var b := _buf(3.2)
	_swell(b, 0.0, 3.2, 3.5, 0.015, 0.07, 0.5)
	for k in int(3.2 * RATE):
		var t: float = float(k) / RATE
		var env: float = pow(sin(PI * t / 3.2), 1.5)
		var trem: float = 0.65 + 0.35 * sin(TAU * 11.0 * t)
		b[k] += (sin(TAU * 42.0 * t) + 0.6 * sin(TAU * 57.0 * t + 1.0)) * env * trem * 0.35
	for t0: float in [0.5, 1.3, 1.9, 2.5]:
		_sweep(b, t0, 90.0, 38.0, 0.25, 0.5, 14.0)
	return b


# ---- SFX ----------------------------------------------------------------------------------------

func _sfx_rotate() -> PackedFloat32Array:
	var b := _buf(0.09)
	_sweep(b, 0.0, 520.0, 700.0, 0.09, 0.8, 22.0)
	return b


func _sfx_move() -> PackedFloat32Array:
	var b := _buf(0.04)
	_sweep(b, 0.0, 900.0, 800.0, 0.04, 0.8, 70.0)
	return b


func _sfx_soft_drop() -> PackedFloat32Array:
	var b := _buf(0.07)
	_sweep(b, 0.0, 300.0, 240.0, 0.07, 0.8, 30.0)
	return b


func _sfx_hard_drop() -> PackedFloat32Array:
	var b := _buf(0.3)
	_sweep(b, 0.0, 150.0, 48.0, 0.3, 1.0, 12.0)
	_noise(b, 0.0, 0.1, 0.4, 0.25, 0.05, 30.0)
	return b


func _sfx_land() -> PackedFloat32Array:
	var b := _buf(0.2)
	_sweep(b, 0.0, 240.0, 200.0, 0.2, 0.8, 24.0)
	_sweep(b, 0.0, 370.0, 330.0, 0.15, 0.4, 34.0)
	_noise(b, 0.0, 0.04, 0.5, 0.5, 0.2, 60.0)
	return b


func _sfx_piece_dropped() -> PackedFloat32Array:
	var b := _buf(0.8)
	_noise(b, 0.0, 0.55, 0.7, 0.35, 0.03, 3.0, 0.08)
	_sweep(b, 0.42, 110.0, 55.0, 0.35, 1.0, 9.0)
	return b


func _sfx_spell_cast() -> PackedFloat32Array:
	var b := _buf(1.2)
	for i in 3:
		_bell(b, i * 0.07, [1046.5, 1318.5, 1568.0][i], 0.6, 3.5, 1.1)
	return b


func _sfx_spell_hit() -> PackedFloat32Array:
	var b := _buf(0.5)
	_sweep(b, 0.0, 700.0, 220.0, 0.25, 0.8, 9.0)
	_bell(b, 0.0, 330.0, 0.5, 6.0, 0.5)
	return b


func _sfx_orb_pickup() -> PackedFloat32Array:
	var b := _buf(0.6)
	_bell(b, 0.0, 1318.5, 0.7, 6.0, 0.5)
	_bell(b, 0.08, 1760.0, 0.6, 6.0, 0.5)
	return b


func _sfx_win() -> PackedFloat32Array:
	var b := _buf(2.2)
	for i in 4:
		_pluck(b, i * 0.16, [523.25, 659.25, 783.99, 1046.5][i], 0.7, 3.0, 1.5)
	for f: float in [523.25, 659.25, 783.99, 1046.5]:
		_pad(b, 0.64, f, 1.5, 0.5)
	return b


func _sfx_lose() -> PackedFloat32Array:
	var b := _buf(1.6)
	for i in 3:
		_pluck(b, i * 0.24, [392.0, 349.23, 293.66][i], 0.7, 3.2, 1.2)
	_pad(b, 0.5, 146.83, 1.0, 0.4)
	return b


func _sfx_countdown_tick() -> PackedFloat32Array:
	var b := _buf(0.22)
	_sweep(b, 0.0, 660.0, 660.0, 0.22, 0.8, 14.0, 0.008)
	return b


func _sfx_countdown_go() -> PackedFloat32Array:
	var b := _buf(0.6)
	_sweep(b, 0.0, 990.0, 990.0, 0.55, 0.8, 5.5, 0.008)
	_sweep(b, 0.0, 1485.0, 1485.0, 0.4, 0.25, 8.0, 0.008)
	return b


func _sfx_ui_click() -> PackedFloat32Array:
	var b := _buf(0.08)
	_sweep(b, 0.0, 700.0, 620.0, 0.08, 0.8, 40.0)
	return b


func _sfx_ui_hover() -> PackedFloat32Array:
	var b := _buf(0.05)
	_sweep(b, 0.0, 1000.0, 1000.0, 0.05, 0.5, 60.0)
	return b


func _sfx_chaos_warning() -> PackedFloat32Array:
	var b := _buf(1.2)
	for i in 2:
		_sweep(b, i * 0.5, 440.0, 330.0, 0.45, 0.8, 4.0, 0.03)
		_sweep(b, i * 0.5, 220.0, 165.0, 0.45, 0.5, 4.0, 0.03)
	return b


func _sfx_crumble() -> PackedFloat32Array:
	var b := _buf(0.7)
	_noise(b, 0.0, 0.7, 0.6, 0.2, 0.05, 4.0, 0.03)
	for i in 8:
		_noise(b, _rng.randf_range(0.0, 0.5), 0.03, 0.8, 0.5, 0.2, 80.0)
	return b


# ---- music --------------------------------------------------------------------------------------

func _music(d: Dictionary) -> PackedFloat32Array:
	var beat: float = 60.0 / float(d.bpm)
	var bar: float = beat * 4.0
	var bars: int = d.bars
	var b := _buf(bar * bars)
	_wrap = true
	var chords: Array = d.chords
	var scale: Array = d.scale
	for bi in bars:
		var ch: Array = chords[bi % chords.size()]
		var t: float = bi * bar
		_pad(b, t, _hz(ch[1]), bar, 0.5 * float(d.pad))
		_pad(b, t, _hz(ch[2]), bar, 0.4 * float(d.pad))
		_pad(b, t, _hz(ch[3]), bar, 0.4 * float(d.pad))
		_pluck(b, t, _hz(ch[0]), 0.9 * float(d.bass), 2.2, 1.4)
		if float(d.bass) >= 1.0:  # tense: bass pulse
			for e: float in [1.5, 2.5, 3.5]:
				_pluck(b, t + e * beat, _hz(ch[0]), 0.5, 3.0, 0.5)
		var step: float = beat * 0.5
		var arp_every: int = 1 if float(d.arp) >= 0.8 else 2
		var pat: Array = [0, 1, 2, 3, 2, 1, 3, 2]
		for e in 8:
			if e % arp_every == 0:
				var note: int = int(ch[pat[e]]) + (12 if pat[e] == 0 else 0)
				_pluck(b, t + e * step, _hz(note), 0.45 * float(d.arp), 5.0, 0.7)
		# melody: pentatonic bells, some bars rest
		if _rng.randf() < 0.75:
			var pos: float = 0.0
			while pos < 4.0:
				var len: float = [1.0, 1.5, 2.0][_rng.randi() % 3]
				if _rng.randf() < 0.8:
					var n: int = int(d.root) + int(scale[_rng.randi() % scale.size()]) + (12 if _rng.randf() < 0.3 else 0)
					_bell(b, t + pos * beat, _hz(n), 0.5 * float(d.mel), 2.6, 1.6)
				pos += len
	# circular echo taps: seamless loop, a little "air"
	var dry: PackedFloat32Array = b.duplicate()
	var n: int = b.size()
	for tap: Array in [[0.29, 0.28], [0.47, 0.18], [0.71, 0.12]]:
		var dl: int = int(float(tap[0]) * RATE)
		for i in n:
			b[i] += dry[(i - dl + n) % n] * float(tap[1])
	return b


func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)
