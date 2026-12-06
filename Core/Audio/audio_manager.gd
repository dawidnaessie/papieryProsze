extends Node
## Proceduralny system audio (Autoload: AudioManager).
## Syntetyzuje ostre dźwięki retro bezpośrednio w pamięci (AudioStreamWAV, 22050 Hz 16-bit)
## bez wymagania zewnętrznych plików .wav. Działa w trybach DESKTOP_KBM i HARDWARE_FESTYN.

const MIX_RATE: int = 22050
const POOL_SIZE: int = 8

var _players: Array[AudioStreamPlayer] = []
var _speech_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _pool_cursor: int = 0
var _last_siren_msec: int = -1000
var _muted: bool = false


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_players.append(p)

	_speech_player = AudioStreamPlayer.new()
	_speech_player.name = "SpeechBlipPlayer"
	_speech_player.volume_db = -8.0
	add_child(_speech_player)

	_pregenerate_streams()
	_connect_domain_signals()


func set_muted(muted: bool) -> void:
	_muted = muted


func is_muted() -> bool:
	return _muted


func has_stream(stream_key: String) -> bool:
	return _streams.has(stream_key)


func play_speech_blip(traveler_id: String = "") -> void:
	if _muted or _speech_player == null:
		return
	var stream: AudioStreamWAV = _streams.get("speech_blip")
	if stream == null:
		return
	var h := _hash_id(traveler_id)
	var base_pitch := 0.72 + float(h % 55) * 0.013
	var jitter := randf_range(-0.04, 0.05)
	_speech_player.stream = stream
	_speech_player.pitch_scale = clampf(base_pitch + jitter, 0.65, 1.55)
	_speech_player.play()


func play_stamp_hit() -> void:
	_play_key("stamp_hit", -1.0, randf_range(0.96, 1.04))


func play_glass_flip() -> void:
	_play_key("glass_flip", -3.0, randf_range(0.95, 1.06))


func play_alarm_siren() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_siren_msec < 450:
		return
	_last_siren_msec = now
	_play_key("alarm_siren", -3.0, 1.0)


func play_paper_grab() -> void:
	_play_key("paper_grab", -6.0, randf_range(0.95, 1.08))


func play_paper_drop() -> void:
	_play_key("paper_drop", -7.0, randf_range(0.92, 1.02))


func play_intercom_call() -> void:
	_play_key("intercom_call", -4.0, 1.0)


func play_mrz_beep() -> void:
	_play_key("mrz_beep", -5.0, 1.0)


func play_glass_knock() -> void:
	_play_key("glass_knock", -2.0, randf_range(0.97, 1.03))


func play_shutter_close() -> void:
	_play_key("shutter_close", -2.0, 1.0)


func play_radio_alert() -> void:
	_play_key("radio_alert", -4.0, 1.0)


func play_cash_pocket() -> void:
	_play_key("cash_pocket", -2.0, randf_range(0.96, 1.04))


func _connect_domain_signals() -> void:
	if GameManager != null:
		GameManager.calling_next_traveler.connect(func(_idx: int, _total: int) -> void:
			play_intercom_call()
		)
		GameManager.decision_evaluated.connect(func(_ok: bool, _reason: String, decision: GameManager.PlayerDecision, _data: TravelerData) -> void:
			if decision == GameManager.PlayerDecision.DETAIN:
				play_alarm_siren()
		)
		GameManager.shift_ended.connect(func(_summary: ShiftSummary) -> void:
			play_shutter_close()
		)

	if InputRouter != null:
		InputRouter.req_alarm.connect(func() -> void:
			if GameManager != null and GameManager.current_state == GameManager.ShiftState.INSPECTING:
				play_alarm_siren()
		)


func _play_key(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _muted or _players.is_empty():
		return
	var stream: AudioStreamWAV = _streams.get(key)
	if stream == null:
		return
	var player := _players[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _pregenerate_streams() -> void:
	_streams["speech_blip"] = _synth_speech_blip()
	_streams["stamp_hit"] = _synth_stamp_hit()
	_streams["glass_flip"] = _synth_glass_flip()
	_streams["alarm_siren"] = _synth_alarm_siren()
	_streams["paper_grab"] = _synth_paper_rustle(0.085, true)
	_streams["paper_drop"] = _synth_paper_rustle(0.070, false)
	_streams["intercom_call"] = _synth_intercom_call()
	_streams["mrz_beep"] = _synth_mrz_beep()
	_streams["glass_knock"] = _synth_glass_knock()
	_streams["shutter_close"] = _synth_shutter_close()
	_streams["radio_alert"] = _synth_radio_alert()
	_streams["cash_pocket"] = _synth_cash_pocket()


func _synth_speech_blip() -> AudioStreamWAV:
	var duration := 0.048
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := sin((t / duration) * PI)
		var freq := 210.0 + sin(t * 95.0) * 35.0
		phase += TAU * freq / float(MIX_RATE)
		var wave := 1.0 if sin(phase) >= 0.0 else -1.0
		samples[i] = wave * env * 0.28
	return _build_wav(samples)


func _synth_stamp_hit() -> AudioStreamWAV:
	var duration := 0.16
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var thud_env := exp(-t * 28.0)
		var noise_env := exp(-t * 65.0)
		var freq := lerpf(155.0, 42.0, minf(1.0, t / 0.09))
		phase += TAU * freq / float(MIX_RATE)
		var thud := sin(phase) * thud_env * 0.85
		var snap := rng.randf_range(-1.0, 1.0) * noise_env * 0.35
		samples[i] = clampf(thud + snap, -0.98, 0.98)
	return _build_wav(samples)


func _synth_glass_flip() -> AudioStreamWAV:
	var duration := 0.065
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 108
	var prev := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var click_env := exp(-t * 90.0)
		var raw := rng.randf_range(-1.0, 1.0)
		var hp := raw - prev
		prev = raw
		var ping := sin(TAU * 1450.0 * t) * exp(-t * 75.0) * 0.45
		samples[i] = clampf(hp * click_env * 0.55 + ping, -0.95, 0.95)
	return _build_wav(samples)


func _synth_alarm_siren() -> AudioStreamWAV:
	var duration := 1.15
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var cycle := fmod(t * 2.3, 1.0)
		var freq := 460.0 + (1.0 - absf(cycle * 2.0 - 1.0)) * 390.0
		phase += TAU * freq / float(MIX_RATE)
		var sq := 1.0 if sin(phase) >= 0.0 else -1.0
		var env := 1.0
		if t < 0.03:
			env = t / 0.03
		elif t > duration - 0.12:
			env = maxf(0.0, (duration - t) / 0.12)
		samples[i] = sq * env * 0.34
	return _build_wav(samples)


func _synth_paper_rustle(duration: float, bright: bool) -> AudioStreamWAV:
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 if bright else 88
	var prev := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := sin((t / duration) * PI)
		var white := rng.randf_range(-1.0, 1.0)
		var filtered := (white - prev * 0.7) if bright else (white * 0.45 + prev * 0.55)
		prev = white
		samples[i] = clampf(filtered * env * 0.36, -0.9, 0.9)
	return _build_wav(samples)


func _synth_intercom_call() -> AudioStreamWAV:
	var duration := 0.24
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var freq := 587.0 if t < 0.11 else 784.0
		var local_t := t if t < 0.11 else (t - 0.11)
		var env := exp(-local_t * 14.0)
		var buzz := sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 2.0 * t) * 0.18
		samples[i] = buzz * env * 0.42
	return _build_wav(samples)


func _synth_mrz_beep() -> AudioStreamWAV:
	var duration := 0.14
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var freq := 1320.0 if t < 0.065 else 1760.0
		var env := 0.0 if (t > 0.055 and t < 0.070) else 1.0
		samples[i] = sin(TAU * freq * t) * env * 0.30
	return _build_wav(samples)


func _synth_glass_knock() -> AudioStreamWAV:
	var duration := 0.42
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var knock_times := [0.0, 0.13, 0.25]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var v := 0.0
		for kt in knock_times:
			if t >= kt:
				var dt := t - float(kt)
				if dt < 0.08:
					v += (sin(TAU * 360.0 * dt) * 0.6 + sin(TAU * 710.0 * dt) * 0.3) * exp(-dt * 48.0)
		samples[i] = clampf(v * 0.55, -0.95, 0.95)
	return _build_wav(samples)


func _synth_shutter_close() -> AudioStreamWAV:
	var duration := 0.48
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var rattle := rng.randf_range(-1.0, 1.0) * (0.28 + 0.18 * sin(t * 75.0)) * (1.0 - t / duration)
		var slam := 0.0
		if t >= 0.35:
			var st := t - 0.35
			slam = sin(TAU * 68.0 * st) * exp(-st * 24.0) * 0.85
		samples[i] = clampf(rattle + slam, -0.95, 0.95)
	return _build_wav(samples)


func _synth_radio_alert() -> AudioStreamWAV:
	var duration := 0.38
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var squelch := rng.randf_range(-1.0, 1.0) * (0.25 if t < 0.07 else 0.05)
		var pip_on := (t >= 0.08 and t < 0.15) or (t >= 0.18 and t < 0.25) or (t >= 0.28 and t < 0.36)
		var tone := sin(TAU * 980.0 * t) * 0.36 if pip_on else 0.0
		samples[i] = clampf(squelch + tone, -0.95, 0.95)
	return _build_wav(samples)


func _synth_cash_pocket() -> AudioStreamWAV:
	var duration := 0.22
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var rustle := rng.randf_range(-1.0, 1.0) * sin(minf(1.0, t / 0.12) * PI) * 0.22
		var clink := sin(TAU * 2350.0 * t) * exp(-maxf(0.0, t - 0.04) * 32.0) * 0.35 if t >= 0.04 else 0.0
		var clink2 := sin(TAU * 3120.0 * t) * exp(-maxf(0.0, t - 0.09) * 38.0) * 0.28 if t >= 0.09 else 0.0
		samples[i] = clampf(rustle + clink + clink2, -0.95, 0.95)
	return _build_wav(samples)


func _build_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s16 := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = s16 & 0xFF
		bytes[i * 2 + 1] = (s16 >> 8) & 0xFF
	wav.data = bytes
	return wav


func _hash_id(value: String) -> int:
	var acc := 2166136261
	for i in range(value.length()):
		acc = int((acc ^ value.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return acc
