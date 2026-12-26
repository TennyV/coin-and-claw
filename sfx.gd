extends Node
## Every sound is synthesised at start-up, so the game ships no audio files.

const RATE = 22050
var muted = false
var _bank = {}
var _pool = []
var _next = 0

func _ready() -> void:
	for i in 10:
		var pl = AudioStreamPlayer.new()
		add_child(pl)
		_pool.append(pl)
	_bank["coin"] = _tone([1100, 1650], 0.10, 0.22, 0.0)
	_bank["swing"] = _tone([500, 160], 0.08, 0.10, 0.8)
	_bank["hit"] = _tone([260, 90], 0.09, 0.30, 0.5)
	_bank["hurt"] = _tone([330, 70], 0.22, 0.45, 0.3)
	_bank["dash"] = _tone([200, 900], 0.12, 0.14, 0.7)
	_bank["loot"] = _tone([520, 660, 780, 1040], 0.35, 0.28, 0.0)
	_bank["gate"] = _tone([260, 390, 520, 780], 0.7, 0.30, 0.0)
	_bank["boom"] = _tone([120, 35], 0.35, 0.60, 0.6)
	_bank["meow"] = _tone([520, 880, 800, 430], 0.75, 0.40, 0.0, true)
	_bank["bigmeow"] = _tone([240, 430, 380, 170], 1.3, 0.55, 0.04, true)
	_bank["purr"] = _purr()

func play(id: String, pitch = 1.0) -> void:
	if muted:
		return
	var pl: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	pl.stream = _bank[id]
	pl.pitch_scale = pitch * randf_range(0.95, 1.05)
	pl.play()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data = PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _tone(freqs: Array, dur: float, vol: float, noise: float, voice = false) -> AudioStreamWAV:
	var n = int(dur * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	var phase = 0.0
	for i in n:
		var k = float(i) / n
		var seg = k * (freqs.size() - 1)
		var a = int(seg)
		var f: float = lerpf(freqs[a], freqs[mini(a + 1, freqs.size() - 1)], seg - a)
		if voice:
			f *= 1.0 + 0.015 * sin(k * dur * 38.0)
		phase += TAU * f / RATE
		var v = sin(phase)
		if voice:
			v = 0.5 * v + 0.35 * sin(phase * 2.0) + 0.22 * sin(phase * 3.0) + 0.1 * sin(phase * 5.0)
		v = lerpf(v, randf_range(-1.0, 1.0), noise)
		var env = minf(k * 12.0, 1.0) * (1.0 - k)
		out[i] = v * env * vol
	return _wav(out)

func _purr() -> AudioStreamWAV:
	var n = int(2.4 * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	var low = 0.0
	for i in n:
		var t = float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.12)
		out[i] = low * pow(absf(sin(t * PI * 25.0)), 2.0) * (0.6 + 0.4 * sin(t * 4.0)) * minf(t * 4.0, 1.0) * clampf((2.4 - t) * 2.0, 0.0, 1.0)
	return _wav(out)
