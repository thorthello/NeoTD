# NeoTD - Tactical 2D Mecha Tower Defense
# Copyright (C) 2026 NeoTD Contributors
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

extends Node

## Pre-baked 16-bit SNES-style procedural audio engine (22050 Hz mono WAVs).
## Synthesizes all BGM and SFX buffers once at startup for zero per-frame CPU overhead.

const SETTINGS_PATH: String = "user://settings.cfg"
const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 12
const SFX_COOLDOWN_MS: int = 65

var sfx_volume: float = 0.80
var sfx_enabled: bool = true
var music_volume: float = 0.60
var music_enabled: bool = true

var _sfx_streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _sfx_last_ms: Dictionary = {}

var _bgm_player: AudioStreamPlayer = null
var _bgm_stream: AudioStreamWAV = null
var _bgm_thread: Thread = null
var _is_headless: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	_setup_audio_buses()
	_load_settings()
	_apply_bus_settings()

	if _is_headless:
		return

	_init_players()
	_bake_all_sfx()
	_bgm_thread = Thread.new()
	_bgm_thread.start(_bake_gba_bgm_threaded)


func _exit_tree() -> void:
	if _bgm_thread != null and _bgm_thread.is_started():
		_bgm_thread.wait_to_finish()


func _bake_gba_bgm_threaded() -> void:
	_bake_gba_bgm()
	call_deferred("_on_bgm_baked")


func _on_bgm_baked() -> void:
	if _bgm_player != null and _bgm_stream != null:
		_bgm_player.stream = _bgm_stream
		_bgm_player.play()


func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -2.0
		limiter.threshold_db = -6.0
		AudioServer.add_bus_effect(idx, limiter)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.80)), 0.0, 1.0)
		sfx_enabled = bool(cfg.get_value("audio", "sfx_enabled", true))
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.60)), 0.0, 1.0)
		music_enabled = bool(cfg.get_value("audio", "music_enabled", true))
	else:
		save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "sfx_enabled", sfx_enabled)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.save(SETTINGS_PATH)


func _apply_bus_settings() -> void:
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx != -1:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.0001, sfx_volume)))
		AudioServer.set_bus_mute(sfx_idx, not sfx_enabled or sfx_volume <= 0.001)

	var mus_idx: int = AudioServer.get_bus_index("Music")
	if mus_idx != -1:
		AudioServer.set_bus_volume_db(mus_idx, linear_to_db(maxf(0.0001, music_volume)))
		AudioServer.set_bus_mute(mus_idx, not music_enabled or music_volume <= 0.001)


func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_apply_bus_settings()
	save_settings()


func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled
	_apply_bus_settings()
	save_settings()


func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	_apply_bus_settings()
	save_settings()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	_apply_bus_settings()
	save_settings()


func is_all_muted() -> bool:
	return not sfx_enabled and not music_enabled


func toggle_quick_mute() -> bool:
	var mute_now: bool = (sfx_enabled or music_enabled)
	sfx_enabled = not mute_now
	music_enabled = not mute_now
	_apply_bus_settings()
	save_settings()
	return mute_now


func _init_players() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music"
	add_child(_bgm_player)

	for _i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.0) -> void:
	if _is_headless or not sfx_enabled or _sfx_pool.is_empty():
		return
	if not _sfx_streams.has(sfx_id):
		return

	var now_ms: int = Time.get_ticks_msec()
	var last_ms: int = int(_sfx_last_ms.get(sfx_id, -1000))
	if now_ms - last_ms < SFX_COOLDOWN_MS:
		return
	_sfx_last_ms[sfx_id] = now_ms

	# Non-destructive pool allocation: never cut off an actively playing SFX mid-waveform
	var player: AudioStreamPlayer = null
	for i in range(_sfx_pool.size()):
		var candidate: AudioStreamPlayer = _sfx_pool[(_sfx_pool_idx + i) % _sfx_pool.size()]
		if not candidate.playing:
			player = candidate
			_sfx_pool_idx = (_sfx_pool_idx + i + 1) % _sfx_pool.size()
			break
	if player == null:
		return
	player.stream = _sfx_streams[sfx_id]
	player.pitch_scale = 1.0 if pitch_jitter <= 0.0 else randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


# --- Procedural 16-bit WAV Synthesis (Executed Once at Startup) ---

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n: int = samples.size()
	var fade_in: int = mini(n / 4, int(SAMPLE_RATE * 0.003))
	var fade_out: int = mini(n / 4, int(SAMPLE_RATE * (0.003 if loop else 0.008)))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var gain: float = 1.0
		if i < fade_in and fade_in > 0:
			gain *= float(i) / float(fade_in)
		if i >= n - fade_out and fade_out > 0:
			gain *= float(n - 1 - i) / float(fade_out)
		var v: int = clampi(int(round(samples[i] * gain * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _bake_all_sfx() -> void:
	_sfx_streams["vulcan_fire"] = _synth_vulcan()
	_sfx_streams["railgun_fire"] = _synth_railgun()
	_sfx_streams["mortar_fire"] = _synth_mortar_fire()
	_sfx_streams["mortar_boom"] = _synth_mortar_boom()
	_sfx_streams["frost_pulse"] = _synth_frost()
	_sfx_streams["tesla_zap"] = _synth_tesla()
	_sfx_streams["ui_click"] = _synth_tone(880.0, 1080.0, 0.040, 0.24, false)
	_sfx_streams["ui_build"] = _synth_two_tone(520.0, 780.0, 0.12, 0.35)
	_sfx_streams["ui_upgrade"] = _synth_two_tone(660.0, 990.0, 0.12, 0.38)
	_sfx_streams["wave_start"] = _synth_two_tone(740.0, 1110.0, 0.22, 0.40)
	_sfx_streams["base_hit"] = _synth_tone(190.0, 110.0, 0.24, 0.45, true)
	_sfx_streams["airstrike_jet"] = _synth_airstrike_jet()
	_sfx_streams["overboost_on"] = _synth_overboost_on()
	_sfx_streams["plasma_boom"] = _synth_plasma_boom()


func _synth_vulcan() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.055)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = (1.0 - t) * (1.0 - t)
		var freq: float = lerpf(240.0, 110.0, t)
		phase += freq / float(SAMPLE_RATE)
		var sq: float = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var noise: float = randf_range(-1.0, 1.0)
		buf[i] = (sq * 0.55 + noise * 0.45) * env * 0.42
	return _make_wav(buf)


func _synth_railgun() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.18)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = exp(-t * 4.5)
		var freq: float = lerpf(1650.0, 220.0, pow(t, 0.6))
		phase += freq / float(SAMPLE_RATE)
		var sq: float = 1.0 if fmod(phase, 1.0) < 0.25 else -1.0
		var crack: float = randf_range(-1.0, 1.0) * (1.0 - minf(1.0, t * 5.0))
		buf[i] = (sq * 0.65 + crack * 0.35) * env * 0.45
	return _make_wav(buf)


func _synth_mortar_fire() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.09)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = 1.0 - t
		var freq: float = lerpf(150.0, 55.0, t)
		phase += freq / float(SAMPLE_RATE)
		var tri: float = 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
		buf[i] = tri * env * 0.5
	return _make_wav(buf)


func _synth_mortar_boom() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.26)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = exp(-t * 3.8)
		var raw: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.18)
		buf[i] = lp * env * 0.6
	return _make_wav(buf)


func _synth_frost() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.11)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = (1.0 - t) * exp(-t * 2.5)
		var s1: float = sin(TAU * 1320.0 * float(i) / float(SAMPLE_RATE))
		var s2: float = sin(TAU * 1980.0 * float(i) / float(SAMPLE_RATE))
		buf[i] = (s1 * 0.55 + s2 * 0.45) * env * 0.35
	return _make_wav(buf)


func _synth_tesla() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.095)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = (1.0 - t)
		var freq: float = 420.0 + sin(t * 95.0) * 180.0
		phase += freq / float(SAMPLE_RATE)
		var sq: float = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var crack: float = randf_range(-0.6, 0.6)
		buf[i] = clampf((sq * 0.55 + crack * 0.45) * env * 0.38, -1.0, 1.0)
	return _make_wav(buf)


func _synth_tone(f0: float, f1: float, dur: float, amp: float, square: bool) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = 1.0 - t
		var freq: float = lerpf(f0, f1, t)
		phase += freq / float(SAMPLE_RATE)
		var w: float = (1.0 if fmod(phase, 1.0) < 0.5 else -1.0) if square else sin(TAU * phase)
		buf[i] = w * env * amp
	return _make_wav(buf)


func _synth_two_tone(f1: float, f2: float, dur: float, amp: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var half: int = n / 2
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var f: float = f1 if i < half else f2
		var local_t: float = float(i % maxi(1, half)) / float(maxi(1, half))
		var env: float = 1.0 - local_t * 0.7
		phase += f / float(SAMPLE_RATE)
		var sq: float = 1.0 if fmod(phase, 1.0) < 0.35 else -1.0
		buf[i] = sq * env * amp
	return _make_wav(buf)


func _synth_airstrike_jet() -> AudioStreamWAV:
	# Supersonic jet flyby + rapid napalm blast pulses (0.42s)
	var n: int = int(SAMPLE_RATE * 0.42)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = sin(PI * t)
		var jet_freq: float = lerpf(620.0, 160.0, t)
		phase += jet_freq / float(SAMPLE_RATE)
		var turbine: float = sin(TAU * phase) * 0.28
		var raw: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.25)
		var pulse: float = 0.45 + 0.55 * absf(sin(t * PI * 5.0))
		buf[i] = clampf((turbine + lp * 0.55 * pulse) * env * 0.65, -0.95, 0.95)
	return _make_wav(buf)


func _synth_overboost_on() -> AudioStreamWAV:
	# Ascending hi-tech overdrive charge sweep (0.24s)
	var n: int = int(SAMPLE_RATE * 0.24)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = (1.0 - t * 0.45)
		var freq: float = lerpf(280.0, 1320.0, t * t)
		phase += freq / float(SAMPLE_RATE)
		var tri: float = 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
		var sub: float = sin(TAU * phase * 0.5)
		buf[i] = (tri * 0.55 + sub * 0.45) * env * 0.42
	return _make_wav(buf)


func _synth_plasma_boom() -> AudioStreamWAV:
	# Deep orbital plasma sub-drop + crystalline shockwave (0.48s)
	var n: int = int(SAMPLE_RATE * 0.48)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = exp(-t * 3.2)
		var sub_f: float = lerpf(160.0, 38.0, pow(t, 0.5))
		phase += sub_f / float(SAMPLE_RATE)
		var sub: float = sin(TAU * phase) * 0.55
		var raw: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.22)
		var shimmer: float = sin(TAU * 980.0 * t * 0.48) * exp(-t * 6.0) * 0.22
		buf[i] = clampf((sub + lp * 0.45 + shimmer) * env * 0.72, -0.95, 0.95)
	return _make_wav(buf)


static func _expand_phrase(events: Array) -> Array[int]:
	var out: Array[int] = []
	for ev in events:
		var note: int = int(ev[0])
		var dur: int = maxi(1, int(ev[1]))
		if note <= 0:
			for _i in range(dur):
				out.append(0)
		else:
			out.append(note)
			for _i in range(dur - 1):
				out.append(-1)  # Sustain
	return out


func _bake_gba_bgm() -> void:
	# 64-bar 128 BPM original GBA / Vintage Nintendo tactical chiptune (~120s loop, 1024 16th-note steps)
	var bpm: float = 128.0
	var step_dur: float = 60.0 / bpm / 4.0
	var step_samples: int = int(round(step_dur * float(SAMPLE_RATE)))
	var total_bars: int = 64
	var total_steps: int = total_bars * 16
	var total_samples: int = step_samples * total_steps

	var buf := PackedFloat32Array()
	buf.resize(total_samples)

	var midi_to_hz := func(m: int) -> float:
		return 440.0 * pow(2.0, float(m - 69) / 12.0)

	# Chord definitions: [bass_root_midi, arp_0, arp_1, arp_2, harm_offset]
	var chords := {
		"Am": [45, 57, 60, 64],
		"F":  [41, 53, 57, 60],
		"G":  [43, 55, 59, 62],
		"Em": [40, 52, 55, 59],
		"Dm": [38, 50, 53, 57],
		"E7": [40, 52, 56, 59],
		"C":  [36, 48, 52, 55],
		"Bb": [46, 58, 62, 65],
		"Gm": [43, 55, 58, 62],
		"A7": [45, 57, 61, 64],
	}

	# 64-bar progression (A1 -> B -> C -> A2)
	var prog: Array[String] = [
		# Bars 1-16: Section A1 (Tactical March - A Minor)
		"Am", "F", "G", "Em",  "Am", "F", "Dm", "E7",
		"Am", "F", "G", "Em",  "Am", "F", "Dm", "E7",
		# Bars 17-32: Section B (Strategic Horizon - F/C Major)
		"F", "G", "Em", "Am",  "F", "G", "C", "E7",
		"F", "G", "Em", "Am",  "F", "G", "C", "E7",
		# Bars 33-48: Section C (Frontline Surge - D Minor)
		"Dm", "Bb", "C", "A7", "Dm", "Bb", "Gm", "A7",
		"Dm", "Bb", "C", "A7", "Dm", "Bb", "Gm", "A7",
		# Bars 49-64: Section A2 (Full Climax & Turnaround - A Minor)
		"Am", "F", "G", "Em",  "Am", "F", "Dm", "E7",
		"Am", "F", "G", "Em",  "Am", "F", "Dm", "E7",
	]

	# Section A melody (16 bars = 256 steps)
	var sec_a_events: Array = [
		# Bar 1-4
		[69, 4], [72, 2], [76, 4], [74, 2], [72, 4],
		[69, 4], [72, 2], [77, 4], [76, 2], [72, 4],
		[71, 4], [74, 2], [79, 4], [77, 2], [74, 4],
		[76, 6], [74, 2], [71, 6], [0, 2],
		# Bar 5-8
		[69, 3], [72, 3], [76, 4], [79, 2], [76, 4],
		[77, 4], [76, 2], [72, 4], [69, 6],
		[74, 4], [77, 2], [81, 4], [79, 2], [77, 4],
		[76, 8], [80, 4], [76, 4],
		# Bar 9-12 (Upper response)
		[81, 4], [79, 2], [76, 4], [74, 2], [72, 4],
		[77, 4], [76, 2], [72, 4], [69, 6],
		[79, 4], [77, 2], [74, 4], [71, 2], [74, 4],
		[76, 6], [74, 2], [71, 6], [0, 2],
		# Bar 13-16 (Cadence)
		[69, 3], [72, 3], [76, 4], [79, 2], [76, 4],
		[77, 4], [76, 2], [72, 4], [69, 6],
		[74, 4], [77, 2], [76, 2], [74, 4], [72, 4],
		[71, 6], [72, 2], [74, 4], [76, 4],
	]

	# Section B melody (16 bars = 256 steps)
	var sec_b_events: Array = [
		# Bar 17-20
		[72, 4], [77, 4], [81, 4], [79, 4],
		[74, 4], [79, 4], [83, 4], [81, 4],
		[79, 6], [76, 2], [71, 4], [76, 4],
		[72, 6], [74, 2], [76, 6], [0, 2],
		# Bar 21-24
		[69, 4], [72, 2], [77, 4], [76, 2], [74, 4],
		[67, 4], [71, 2], [74, 4], [79, 6],
		[76, 4], [79, 2], [84, 4], [83, 2], [79, 4],
		[80, 6], [76, 2], [71, 6], [0, 2],
		# Bar 25-28 (Lifted harmony variation)
		[77, 4], [76, 2], [77, 2], [81, 4], [79, 4],
		[79, 4], [77, 2], [79, 2], [83, 4], [81, 4],
		[79, 4], [76, 4], [74, 4], [76, 4],
		[72, 8], [76, 4], [79, 4],
		# Bar 29-32
		[81, 4], [79, 2], [77, 4], [76, 2], [74, 4],
		[79, 4], [77, 2], [74, 4], [71, 6],
		[72, 4], [76, 2], [79, 4], [84, 6],
		[83, 4], [80, 4], [76, 4], [74, 4],
	]

	# Section C melody (16 bars = 256 steps)
	var sec_c_events: Array = [
		# Bar 33-36
		[74, 3], [77, 3], [81, 4], [79, 2], [77, 4],
		[74, 3], [77, 3], [82, 4], [81, 2], [77, 4],
		[76, 3], [79, 3], [84, 4], [83, 2], [79, 4],
		[81, 6], [79, 2], [76, 4], [73, 4],
		# Bar 37-40
		[77, 4], [76, 4], [74, 4], [72, 4],
		[74, 4], [70, 4], [67, 4], [70, 4],
		[67, 4], [70, 4], [74, 4], [77, 4],
		[76, 6], [73, 2], [69, 6], [0, 2],
		# Bar 41-44
		[74, 2], [77, 2], [81, 4], [79, 2], [77, 2], [76, 4],
		[74, 2], [77, 2], [82, 4], [81, 2], [79, 2], [77, 4],
		[76, 2], [79, 2], [84, 4], [83, 2], [81, 2], [79, 4],
		[81, 8], [76, 4], [73, 4],
		# Bar 45-48 (Build back to Am)
		[77, 4], [79, 4], [81, 4], [86, 4],
		[82, 4], [81, 4], [77, 4], [74, 4],
		[79, 4], [77, 4], [74, 4], [70, 4],
		[73, 4], [76, 4], [81, 4], [79, 4],
	]

	var lead_a := _expand_phrase(sec_a_events)
	var lead_b := _expand_phrase(sec_b_events)
	var lead_c := _expand_phrase(sec_c_events)

	var lead_steps: Array[int] = []
	lead_steps.append_array(lead_a)
	lead_steps.append_array(lead_b)
	lead_steps.append_array(lead_c)
	lead_steps.append_array(lead_a)
	while lead_steps.size() < total_steps:
		lead_steps.append(0)

	var lead_phase: float = 0.0
	var harm_phase: float = 0.0
	var bass_phase: float = 0.0
	var arp_phase: float = 0.0

	var cur_lead_hz: float = 0.0
	var cur_harm_hz: float = 0.0
	var lead_age: int = 0
	var sr_f: float = float(SAMPLE_RATE)

	for st in range(total_steps):
		var bar: int = int(st / 16)
		var step_in_bar: int = st % 16
		var ch_name: String = prog[bar]
		var ch: Array = chords[ch_name]

		# Lead note & sustain tracking
		var l_code: int = lead_steps[st]
		if l_code > 0:
			cur_lead_hz = midi_to_hz.call(l_code)
			lead_age = 0
			# Counter-harmony active in Sections B, C, and Climax A2
			if bar >= 16:
				cur_harm_hz = midi_to_hz.call(l_code - 4 if (bar % 2 == 0) else l_code - 5)
			else:
				cur_harm_hz = 0.0
		elif l_code == 0:
			cur_lead_hz = 0.0
			cur_harm_hz = 0.0
			lead_age = 0
		else:
			lead_age += 1

		# Bass pattern (driving 8th/16th GBA groove with octave bounce)
		var bass_midi: int = int(ch[0])
		if step_in_bar % 4 == 2:
			bass_midi += 12
		elif step_in_bar == 14:
			bass_midi += 7
		var bass_hz: float = midi_to_hz.call(bass_midi)

		# Arpeggio shimmer
		var arp_midi: int = int(ch[1 + (st % 3)]) + 12
		var arp_hz: float = midi_to_hz.call(arp_midi)

		# Percussion with 4-bar fills
		var is_fill_bar: bool = (bar % 4 == 3 and step_in_bar >= 12)
		var is_kick: bool = (step_in_bar == 0 or step_in_bar == 6 or step_in_bar == 8)
		var is_snare: bool = (step_in_bar == 4 or step_in_bar == 12) or (is_fill_bar and step_in_bar % 2 == 0)
		var is_hat: bool = (step_in_bar % 2 == 1)
		var vib_active: bool = (lead_age >= 2 and cur_lead_hz > 0.0)
		var lead_env_base: float = maxf(0.45, 1.0 - float(lead_age) * 0.07)

		var base_idx: int = st * step_samples
		var inv_step_samples: float = 1.0 / float(step_samples)
		var l_inc: float = cur_lead_hz / sr_f
		var h_inc: float = cur_harm_hz / sr_f
		var b_inc: float = bass_hz / sr_f
		var a_inc: float = arp_hz / sr_f
		var duty: float = 0.25 if bar < 32 else 0.35
		var lcg: int = 1337 + st * 7919

		for s in range(step_samples):
			var lt: float = float(s) * inv_step_samples
			var mix: float = 0.0

			# Ch 1: GBA Pulse Lead with legato envelope & vibrato
			if l_inc > 0.0:
				var f_inc: float = l_inc
				if vib_active:
					f_inc *= (1.0 + 0.008 * sin(TAU * 5.5 * (float(base_idx + s) / sr_f)))
				lead_phase += f_inc
				if lead_phase >= 1.0:
					lead_phase -= 1.0
				var sq_lead: float = 1.0 if lead_phase < duty else -1.0
				var env_l: float = lead_env_base * (minf(1.0, lt * 6.0) if lead_age == 0 else 1.0)
				mix += sq_lead * env_l * 0.16

			# Ch 2: GBA Wave Counter-Harmony (soft triangle)
			if h_inc > 0.0:
				harm_phase += h_inc
				if harm_phase >= 1.0:
					harm_phase -= 1.0
				var tri_h: float = 1.0 - 4.0 * absf(harm_phase - 0.5)
				mix += tri_h * lead_env_base * 0.11

			# Ch 3: Triangle Bassline
			bass_phase += b_inc
			if bass_phase >= 1.0:
				bass_phase -= 1.0
			var tri_b: float = 1.0 - 4.0 * absf(bass_phase - 0.5)
			mix += tri_b * (1.0 - lt * 0.30) * 0.25

			# Ch 4: Rapid Arpeggio Shimmer
			arp_phase += a_inc
			if arp_phase >= 1.0:
				arp_phase -= 1.0
			var sq_arp: float = 1.0 if arp_phase < 0.5 else -1.0
			mix += sq_arp * (1.0 - lt * 0.65) * 0.065

			# Ch 5: GBA Percussion
			if is_kick and lt < 0.42:
				var k_t: float = lt / 0.42
				var k_hz: float = 115.0 + (42.0 - 115.0) * k_t
				mix += sin(TAU * k_hz * lt * step_dur) * (1.0 - k_t) * 0.26
			if is_snare and lt < 0.48:
				lcg = (lcg * 1664525 + 1013904223) & 0x7fffffff
				var n_s: float = float(lcg) / 1073741824.0 - 1.0
				mix += n_s * (1.0 - lt / 0.48) * 0.16
			elif is_hat and lt < 0.20:
				lcg = (lcg * 1664525 + 1013904223) & 0x7fffffff
				var n_h: float = float(lcg) / 1073741824.0 - 1.0
				mix += n_h * (1.0 - lt / 0.20) * 0.06

			buf[base_idx + s] = clampf(mix, -0.95, 0.95)

	_bgm_stream = _make_wav(buf, true)
