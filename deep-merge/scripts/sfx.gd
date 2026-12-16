extends Node

const MIX_RATE = 22050

var muted: bool = false
var vibration_enabled: bool = true

var snd_drop: AudioStreamWAV
var snd_merge: AudioStreamWAV
var snd_booster: AudioStreamWAV
var snd_gameover: AudioStreamWAV

func _ready() -> void:
	snd_drop = _make_bubble(260.0, 480.0, 0.11, 0.35)
	snd_merge = _make_bubble(340.0, 880.0, 0.15, 0.5)
	snd_booster = _make_sweep(180.0, 620.0, 0.28, 0.45)
	snd_gameover = _make_bubble(300.0, 110.0, 0.45, 0.45)

func play_drop() -> void:
	if not muted:
		_play(snd_drop, randf_range(0.95, 1.05), -4.0)

func play_merge(level: int) -> void:
	if not muted:
		var pitch = clamp(0.85 + level * 0.08, 0.85, 1.8)
		_play(snd_merge, pitch, -2.0)
	if vibration_enabled:
		Input.vibrate_handheld(25)

func play_booster() -> void:
	if not muted:
		_play(snd_booster, 1.0, -2.0)
	if vibration_enabled:
		Input.vibrate_handheld(45)

func play_game_over() -> void:
	if not muted:
		_play(snd_gameover, 1.0, 0.0)
	if vibration_enabled:
		Input.vibrate_handheld(120)

func _play(stream: AudioStream, pitch: float, volume_db: float) -> void:
	var p = AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _make_bubble(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var samples = int(MIX_RATE * duration)
	var data = PackedByteArray()
	data.resize(samples * 2)
	var phase = 0.0
	for i in range(samples):
		var t = float(i) / samples
		var freq = lerpf(freq_start, freq_end, t * t)
		phase += TAU * freq / MIX_RATE
		var env = sin(t * PI) * (1.0 - t * 0.5)
		var val = int(clamp(sin(phase) * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	return _pack_wav(data)

func _make_sweep(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var samples = int(MIX_RATE * duration)
	var data = PackedByteArray()
	data.resize(samples * 2)
	var phase = 0.0
	for i in range(samples):
		var t = float(i) / samples
		var freq = lerpf(freq_start, freq_end, sin(t * PI))
		phase += TAU * freq / MIX_RATE
		var env = sin(t * PI)
		var noise = randf_range(-0.15, 0.15) * env
		var val = int(clamp((sin(phase) * 0.8 + noise) * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	return _pack_wav(data)

func _pack_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
