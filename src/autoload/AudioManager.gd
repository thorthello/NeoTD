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
const SFX_POOL_SIZE: int = 8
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
	_bake_snes_bgm()
	if _bgm_stream != null:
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

	var player: AudioStreamPlayer = _sfx_pool[_sfx_pool_idx]
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	player.stream = _sfx_streams[sfx_id]
	player.pitch_scale = 1.0 if pitch_jitter <= 0.0 else randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


# --- Procedural 16-bit WAV Synthesis (Executed Once at Startup) ---

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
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
	_sfx_streams["ui_click"] = _synth_tone(980.0, 980.0, 0.035, 0.28, true)
	_sfx_streams["ui_build"] = _synth_two_tone(520.0, 780.0, 0.12, 0.35)
	_sfx_streams["ui_upgrade"] = _synth_two_tone(660.0, 990.0, 0.12, 0.38)
	_sfx_streams["wave_start"] = _synth_two_tone(740.0, 1110.0, 0.22, 0.40)
	_sfx_streams["base_hit"] = _synth_tone(190.0, 110.0, 0.24, 0.45, true)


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


func _bake_snes_bgm() -> void:
	# 16-bar 125 BPM tactical mecha loop (16th-note resolution = 256 steps)
	var step_dur: float = 60.0 / 125.0 / 4.0  # 0.12s per 16th note
	var step_samples: int = int(round(step_dur * float(SAMPLE_RATE)))
	var total_steps: int = 256
	var total_samples: int = step_samples * total_steps

	var buf := PackedFloat32Array()
	buf.resize(total_samples)

	# MIDI note frequencies helper
	var midi_to_hz := func(m: int) -> float:
		return 440.0 * pow(2.0, float(m - 69) / 12.0)

	# 4-bar tactical minor progression repeated 4x with variation: Am, F, G, Em
	var bass_roots: Array[int] = [45, 45, 41, 41, 43, 43, 40, 40]  # 2 beats each
	var lead_motif: Array[int] = [
		69, 0, 72, 0, 76, 0, 72, 74,  76, 0, 79, 0, 76, 0, 74, 72,
		69, 0, 72, 0, 74, 0, 72, 71,  69, 0, 67, 0, 64, 0, 0, 0,
	]
	var arp_chords: Array[Array] = [
		[57, 60, 64],  # Am
		[53, 57, 60],  # F
		[55, 59, 62],  # G
		[52, 55, 59],  # Em
	]

	var lead_phase: float = 0.0
	var bass_phase: float = 0.0
	var arp_phase: float = 0.0

	for st in range(total_steps):
		var bar: int = int(st / 16)
		var step_in_bar: int = st % 16
		var chord_idx: int = bar % 4
		var bass_note: int = bass_roots[(bar % 4) * 2 + (1 if step_in_bar >= 8 else 0)]
		if (st % 4) == 2:
			bass_note += 12  # Driving octave bounce

		var lead_note: int = lead_motif[st % lead_motif.size()]
		if bar >= 8 and lead_note > 0 and (bar % 2 == 1):
			lead_note += 5  # B-section harmonic lift

		var chord: Array = arp_chords[chord_idx]
		var arp_note: int = int(chord[st % 3]) + 12

		var bass_hz: float = midi_to_hz.call(bass_note)
		var lead_hz: float = 0.0 if lead_note == 0 else midi_to_hz.call(lead_note)
		var arp_hz: float = midi_to_hz.call(arp_note)

		var is_kick: bool = (step_in_bar % 4 == 0)
		var is_snare: bool = (step_in_bar == 4 or step_in_bar == 12)
		var is_hat: bool = (step_in_bar % 2 == 1)

		var base_idx: int = st * step_samples
		for s in range(step_samples):
			var lt: float = float(s) / float(step_samples)
			var mix: float = 0.0

			# Ch 1: Triangle bassline
			bass_phase += bass_hz / float(SAMPLE_RATE)
			var tri: float = 1.0 - 4.0 * absf(fmod(bass_phase, 1.0) - 0.5)
			mix += tri * (1.0 - lt * 0.35) * 0.26

			# Ch 2: Pulse-width lead melody
			if lead_hz > 0.0:
				lead_phase += lead_hz / float(SAMPLE_RATE)
				var sq_lead: float = 1.0 if fmod(lead_phase, 1.0) < 0.25 else -1.0
				mix += sq_lead * (1.0 - lt * 0.5) * 0.16

			# Ch 3: Rapid arpeggio chord
			arp_phase += arp_hz / float(SAMPLE_RATE)
			var sq_arp: float = 1.0 if fmod(arp_phase, 1.0) < 0.5 else -1.0
			mix += sq_arp * (1.0 - lt * 0.7) * 0.08

			# Ch 4: Percussion (kick thump / noise snare & hi-hat)
			if is_kick and lt < 0.45:
				var k_hz: float = lerpf(110.0, 42.0, lt / 0.45)
				mix += sin(TAU * k_hz * lt * step_dur) * (1.0 - lt / 0.45) * 0.28
			if is_snare and lt < 0.5:
				mix += randf_range(-1.0, 1.0) * (1.0 - lt / 0.5) * 0.18
			elif is_hat and lt < 0.22:
				mix += randf_range(-1.0, 1.0) * (1.0 - lt / 0.22) * 0.07

			buf[base_idx + s] = clampf(mix, -0.95, 0.95)

	_bgm_stream = _make_wav(buf, true)
