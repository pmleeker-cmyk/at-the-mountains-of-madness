extends Node

# Native Godot 4 procedural audio synthesizer using pre-rendered 16-bit PCM
# AudioStreamWAV buffers + real-time Master Bus LowPassFilter & Reverb.
# Zero external audio file dependencies, works across Windows/macOS/Linux.

const SAMPLE_RATE := 22050

var _sfx_streams: Dictionary = {}
var _wind_player: AudioStreamPlayer
var _static_player: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _lp_filter: AudioEffectLowPassFilter
var _reverb: AudioEffectReverb
var _target_cutoff: float = 4800.0
var _target_wind_db: float = -20.0
var _target_static_db: float = -80.0


func _ready() -> void:
	_setup_bus_effects()
	_synthesize_bank()

	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = _sfx_streams["wind_loop"]
	_wind_player.volume_db = -20.0
	add_child(_wind_player)
	_wind_player.play()

	_static_player = AudioStreamPlayer.new()
	_static_player.stream = _sfx_streams["static_loop"]
	_static_player.volume_db = -80.0
	add_child(_static_player)
	_static_player.play()

	for _i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

	apply_volume_settings()


func _process(delta: float) -> void:
	if _lp_filter:
		_lp_filter.cutoff_hz = lerpf(_lp_filter.cutoff_hz, _target_cutoff, clampf(delta * 5.0, 0.0, 1.0))
	if _wind_player:
		var w_db := -80.0 if GameState.muted else _target_wind_db
		_wind_player.volume_db = lerpf(_wind_player.volume_db, w_db, clampf(delta * 4.0, 0.0, 1.0))
	if _static_player:
		var s_db := -80.0 if GameState.muted else _target_static_db
		_static_player.volume_db = lerpf(_static_player.volume_db, s_db, clampf(delta * 10.0, 0.0, 1.0))


func _setup_bus_effects() -> void:
	var bus_idx := 0 # Master
	_lp_filter = AudioEffectLowPassFilter.new()
	_lp_filter.cutoff_hz = 4800.0
	_lp_filter.resonance = 0.65
	AudioServer.add_bus_effect(bus_idx, _lp_filter)

	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.72
	_reverb.damping = 0.55
	_reverb.wet = 0.14
	AudioServer.add_bus_effect(bus_idx, _reverb)


func apply_volume_settings() -> void:
	var bus_idx := 0
	AudioServer.set_bus_mute(bus_idx, GameState.muted)
	var db := linear_to_db(maxf(0.001, GameState.volume))
	AudioServer.set_bus_volume_db(bus_idx, db)


func set_acoustics(in_ruins: bool, is_sea: bool, hidden_full: bool, paused: bool) -> void:
	if paused:
		_target_cutoff = 950.0
	elif hidden_full:
		_target_cutoff = 460.0
	elif in_ruins:
		_target_cutoff = 2900.0
	else:
		_target_cutoff = 4800.0

	if _reverb:
		_reverb.wet = 0.28 if in_ruins else 0.08
		_reverb.room_size = 0.85 if is_sea else (0.76 if in_ruins else 0.35)

	if is_sea:
		_target_wind_db = -30.0
	elif in_ruins:
		_target_wind_db = -27.0
	else:
		_target_wind_db = -17.0


func set_radio_static(level: float) -> void:
	if level <= 0.001:
		_target_static_db = -80.0
	else:
		_target_static_db = linear_to_db(clampf(level, 0.001, 0.25))


func play_sfx(key: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if GameState.muted or not _sfx_streams.has(key) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _sfx_streams[key]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func play_footstep(in_ruins: bool, is_sea: bool, sneaking: bool) -> void:
	var surf := "sea" if is_sea else ("basalt" if in_ruins else "snow")
	play_surface_footstep(surf, sneaking, in_ruins, is_sea)


func play_surface_footstep(surface: String, sneaking: bool = false, in_ruins: bool = true, is_sea: bool = false) -> void:
	var key := "step_stone"
	var vol := -14.0 if sneaking else -7.5
	var pitch := randf_range(0.93, 1.07)
	match surface:
		"snow":
			key = "step_snow"
			vol = -15.5 if sneaking else -8.5
		"ice":
			key = "step_ice"
			vol = -13.0 if sneaking else -6.5
			pitch = randf_range(0.98, 1.12)
		"tar":
			key = "step_tar"
			vol = -11.5 if sneaking else -5.8
			pitch = randf_range(0.86, 1.02)
		"catwalk":
			key = "step_catwalk"
			vol = -13.5 if sneaking else -6.0
			pitch = randf_range(0.90, 1.03)
		"sea":
			key = "step_sea"
		_:
			key = "step_sea" if is_sea else ("step_stone" if in_ruins else "step_snow")
	play_sfx(key, vol, pitch)


# Reed pipe puzzle: sounds the given reeds; slightly flat unless harmonized
func play_zann_chord(reed_steps: Array, harmonized: bool = false) -> void:
	if GameState.muted or _pool.is_empty():
		return
	var scale_hz := [261.6, 311.1, 349.2, 392.0, 466.2, 523.3]
	var notes := []
	for i in range(mini(5, reed_steps.size())):
		var idx := clampi(int(reed_steps[i]), 0, scale_hz.size() - 1)
		var f0: float = scale_hz[idx]
		var f1: float = f0 * (1.0 if harmonized else 0.965)
		notes.append([float(i) * 0.07, f0, f1, 0.62, 0.22])
	var stream := _gen_piping(notes, 0.98)
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = stream
	p.volume_db = -3.0
	p.pitch_scale = 1.0
	p.play()


func play_tekeli_li(variant: String = "mimic", intensity: float = 1.0, dx: float = 0.0) -> void:
	if GameState.muted:
		return
	GameState.piping_pulse = 2.4 if variant == "swarm" else 1.5
	GameState.piping_origin_x = GameState.player_x + dx
	var key := "pipe_swarm" if variant == "swarm" else ("pipe_beckon" if variant == "beckon" else "pipe_mimic")
	var atten := clampf(1.0 - absf(dx) / 42.0, 0.22, 1.0) * intensity
	play_sfx(key, linear_to_db(maxf(0.05, atten * 0.72)), randf_range(0.97, 1.03))


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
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


func _gen_tone(dur: float, f0: float, f1: float, wave: String, amp: float) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(1.0, t * 20.0) * pow(1.0 - t, 1.6)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"tri":
				s = absf(fmod(phase / PI, 2.0) - 1.0) * 2.0 - 1.0
			"saw":
				s = fmod(phase / PI, 2.0) - 1.0
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"noise":
				s = randf_range(-1.0, 1.0)
		out[i] = s * env * amp
	return out


func _mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, offset_sec: float = 0.0) -> void:
	var start := int(offset_sec * SAMPLE_RATE)
	for i in range(src.size()):
		var idx := start + i
		if idx >= 0 and idx < dst.size():
			dst[idx] = clampf(dst[idx] + src[i], -0.95, 0.95)


func _gen_filtered_noise(dur: float, alpha: float, amp: float, envelope: bool) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		lp = lp + alpha * (randf_range(-1.0, 1.0) - lp)
		var env := 1.0
		if envelope:
			env = minf(1.0, t * 25.0) * pow(1.0 - t, 1.8)
		out[i] = lp * env * amp
	return out


func _gen_piping(notes: Array, total_dur: float) -> AudioStreamWAV:
	var n := int(total_dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for note in notes:
		var t0: float = note[0]
		var f0: float = note[1]
		var f1: float = note[2]
		var dur: float = note[3]
		var amp: float = note[4]
		var m := int(dur * SAMPLE_RATE)
		var ph1 := 0.0
		var ph2 := 0.0
		var start := int(t0 * SAMPLE_RATE)
		for i in range(m):
			var idx := start + i
			if idx >= n:
				break
			var u := float(i) / float(maxi(1, m - 1))
			var freq := lerpf(f0, f1, u) * (1.0 + sin(u * dur * 34.0) * 0.015)
			ph1 += TAU * freq / float(SAMPLE_RATE)
			ph2 += TAU * (freq * 1.007) / float(SAMPLE_RATE)
			var env := minf(1.0, u * 12.0) * pow(1.0 - u, 1.4)
			var s := (sin(ph1) * 0.68 + (fmod(ph2 / PI, 2.0) - 1.0) * 0.22) * env * amp
			buf[idx] = clampf(buf[idx] + s, -0.95, 0.95)
	return _make_wav(buf, false)


func _synthesize_bank() -> void:
	# Seamless loops (polar wind + radio static)
	_sfx_streams["wind_loop"] = _make_wav(_gen_filtered_noise(2.4, 0.045, 0.42, false), true)
	_sfx_streams["static_loop"] = _make_wav(_gen_filtered_noise(1.6, 0.48, 0.35, false), true)

	# Diegetic Surface-Material Footsteps (snow, stone, sea, ice, tar, hollow basalt catwalk)
	_sfx_streams["step_snow"] = _make_wav(_gen_filtered_noise(0.12, 0.34, 0.55, true))
	var stone := _gen_filtered_noise(0.10, 0.14, 0.45, true)
	_mix_into(stone, _gen_tone(0.09, 140.0, 65.0, "tri", 0.32))
	_sfx_streams["step_stone"] = _make_wav(stone)
	var sea := _gen_filtered_noise(0.15, 0.22, 0.48, true)
	_mix_into(sea, _gen_tone(0.11, 110.0, 56.0, "sine", 0.28))
	_sfx_streams["step_sea"] = _make_wav(sea)

	var ice_st := _gen_filtered_noise(0.10, 0.68, 0.42, true)
	_mix_into(ice_st, _gen_tone(0.08, 1460.0, 880.0, "tri", 0.26))
	_sfx_streams["step_ice"] = _make_wav(ice_st)

	var tar_st := _gen_filtered_noise(0.18, 0.09, 0.40, true)
	_mix_into(tar_st, _gen_tone(0.15, 210.0, 82.0, "sine", 0.42))
	_mix_into(tar_st, _gen_tone(0.09, 410.0, 140.0, "saw", 0.18), 0.04)
	_sfx_streams["step_tar"] = _make_wav(tar_st)

	var cw_st := _gen_filtered_noise(0.11, 0.16, 0.36, true)
	_mix_into(cw_st, _gen_tone(0.14, 102.0, 48.0, "sine", 0.46))
	_mix_into(cw_st, _gen_tone(0.09, 235.0, 145.0, "tri", 0.24))
	_sfx_streams["step_catwalk"] = _make_wav(cw_st)

	# 1931 Bellows Flash Camera, Workbench Tinkering, Vertical Catwalk Lash, Elder Flight & Clash
	var cflash := PackedFloat32Array()
	cflash.resize(int(0.42 * SAMPLE_RATE))
	_mix_into(cflash, _gen_tone(0.035, 1950.0, 620.0, "square", 0.32), 0.0)
	_mix_into(cflash, _gen_filtered_noise(0.34, 0.62, 0.68, true), 0.025)
	_mix_into(cflash, _gen_tone(0.28, 340.0, 68.0, "sine", 0.48), 0.025)
	_sfx_streams["camera_flash"] = _make_wav(cflash)

	var craft := PackedFloat32Array()
	craft.resize(int(0.38 * SAMPLE_RATE))
	_mix_into(craft, _gen_tone(0.09, 1320.0, 640.0, "tri", 0.38), 0.0)
	_mix_into(craft, _gen_tone(0.09, 1680.0, 820.0, "tri", 0.36), 0.12)
	_mix_into(craft, _gen_filtered_noise(0.18, 0.44, 0.28, true), 0.18)
	_sfx_streams["workbench_craft"] = _make_wav(craft)

	var ewing := _gen_filtered_noise(0.28, 0.06, 0.50, true)
	_mix_into(ewing, _gen_tone(0.24, 92.0, 52.0, "sine", 0.32))
	_sfx_streams["elder_wing"] = _make_wav(ewing)

	var clash := PackedFloat32Array()
	clash.resize(int(0.75 * SAMPLE_RATE))
	_mix_into(clash, _gen_filtered_noise(0.68, 0.18, 0.62, true), 0.0)
	_mix_into(clash, _gen_tone(0.62, 620.0, 210.0, "saw", 0.38), 0.02)
	_mix_into(clash, _gen_tone(0.68, 135.0, 44.0, "tri", 0.52), 0.0)
	_sfx_streams["clash_roar"] = _make_wav(clash)

	var lwarn := _gen_tone(0.32, 165.0, 510.0, "saw", 0.36)
	_mix_into(lwarn, _gen_filtered_noise(0.28, 0.26, 0.30, true))
	_sfx_streams["lash_warn"] = _make_wav(lwarn)

	var mthun := _gen_filtered_noise(1.10, 0.055, 0.56, true)
	_mix_into(mthun, _gen_tone(0.95, 76.0, 26.0, "sine", 0.48))
	_sfx_streams["mirage_thunder"] = _make_wav(mthun)

	# Combat, items, UI
	_sfx_streams["swing"] = _make_wav(_gen_tone(0.13, 330.0, 95.0, "tri", 0.48))
	var hit := _gen_tone(0.12, 1500.0, 420.0, "square", 0.26)
	_mix_into(hit, _gen_tone(0.14, 180.0, 58.0, "saw", 0.38))
	_sfx_streams["hit"] = _make_wav(hit)
	_sfx_streams["dash"] = _make_wav(_gen_tone(0.18, 240.0, 520.0, "tri", 0.42))
	_sfx_streams["damage"] = _make_wav(_gen_tone(0.28, 145.0, 42.0, "saw", 0.58))
	_sfx_streams["flare"] = _make_wav(_gen_tone(0.26, 620.0, 190.0, "saw", 0.45))

	var flask := _gen_tone(0.18, 300.0, 440.0, "sine", 0.35)
	_mix_into(flask, _gen_tone(0.26, 190.0, 310.0, "tri", 0.26), 0.05)
	_sfx_streams["flask"] = _make_wav(flask)

	var boom := _gen_filtered_noise(0.85, 0.09, 0.85, true)
	_mix_into(boom, _gen_tone(0.75, 92.0, 24.0, "saw", 0.55))
	_mix_into(boom, _gen_tone(0.82, 56.0, 22.0, "sine", 0.60))
	_sfx_streams["explosion"] = _make_wav(boom)

	var hb := PackedFloat32Array()
	hb.resize(int(0.36 * SAMPLE_RATE))
	_mix_into(hb, _gen_tone(0.12, 64.0, 34.0, "sine", 0.55), 0.0)
	_mix_into(hb, _gen_tone(0.14, 54.0, 30.0, "sine", 0.46), 0.15)
	_sfx_streams["heartbeat"] = _make_wav(hb)

	_sfx_streams["drip"] = _make_wav(_gen_tone(0.10, 1280.0, 540.0, "sine", 0.24))
	_sfx_streams["crackle"] = _make_wav(_gen_filtered_noise(0.06, 0.62, 0.22, true))
	_sfx_streams["glacier"] = _make_wav(_gen_tone(1.2, 68.0, 38.0, "saw", 0.25))
	_sfx_streams["penguin"] = _make_wav(_gen_tone(0.30, 960.0, 1320.0, "saw", 0.34))
	_sfx_streams["elder"] = _make_wav(_gen_tone(0.80, 140.0, 118.0, "tri", 0.36))
	_sfx_streams["paper"] = _make_wav(_gen_filtered_noise(0.14, 0.38, 0.26, true))
	_sfx_streams["brass"] = _make_wav(_gen_tone(0.05, 640.0, 420.0, "square", 0.20))
	_sfx_streams["stone"] = _make_wav(_gen_tone(0.18, 124.0, 54.0, "tri", 0.42))
	_sfx_streams["sonar"] = _make_wav(_gen_tone(0.42, 880.0, 440.0, "sine", 0.40))
	_sfx_streams["lamp_on"] = _make_wav(_gen_tone(0.07, 520.0, 620.0, "square", 0.22))
	_sfx_streams["lamp_off"] = _make_wav(_gen_tone(0.07, 300.0, 210.0, "square", 0.22))
	_sfx_streams["beacon"] = _make_wav(_gen_tone(0.55, 320.0, 640.0, "sine", 0.46))

	# Ghost-band radio stings: high-voltage arc, buzzing voice, hydrophone ping
	var zap := _gen_tone(0.26, 980.0, 210.0, "saw", 0.42)
	_mix_into(zap, _gen_filtered_noise(0.22, 0.68, 0.44, true), 0.0)
	_sfx_streams["crookes_zap"] = _make_wav(zap)
	var migo := _gen_tone(0.48, 192.0, 168.0, "saw", 0.34)
	_mix_into(migo, _gen_tone(0.44, 214.0, 184.0, "square", 0.20), 0.03)
	_sfx_streams["migo_buzz"] = _make_wav(migo)
	_sfx_streams["morse_ping"] = _make_wav(_gen_tone(0.14, 780.0, 770.0, "sine", 0.38))

	# Assay puzzle: reagent ampoule snap and vapour hiss
	var amm := _gen_tone(0.05, 1950.0, 1120.0, "tri", 0.36)
	var amm_buf := PackedFloat32Array()
	amm_buf.resize(int(0.50 * SAMPLE_RATE))
	_mix_into(amm_buf, amm, 0.0)
	_mix_into(amm_buf, _gen_filtered_noise(0.45, 0.64, 0.36, true), 0.04)
	_sfx_streams["ammonia_hiss"] = _make_wav(amm_buf)

	var hook := _gen_tone(0.09, 2150.0, 880.0, "tri", 0.42)
	_mix_into(hook, _gen_tone(0.11, 420.0, 180.0, "saw", 0.30))
	_mix_into(hook, _gen_filtered_noise(0.07, 0.55, 0.26, true))
	_sfx_streams["pick_hook"] = _make_wav(hook)

	var dturn := _gen_tone(0.11, 165.0, 92.0, "tri", 0.38)
	_mix_into(dturn, _gen_tone(0.04, 780.0, 520.0, "square", 0.16), 0.02)
	_sfx_streams["dial_turn"] = _make_wav(dturn)

	var dlock := _gen_tone(0.24, 190.0, 380.0, "sine", 0.42)
	_mix_into(dlock, _gen_tone(0.18, 95.0, 62.0, "tri", 0.36))
	_sfx_streams["dial_lock"] = _make_wav(dlock)

	var chord := PackedFloat32Array()
	chord.resize(int(2.1 * SAMPLE_RATE))
	_mix_into(chord, _gen_tone(2.0, 146.8, 138.6, "sine", 0.32), 0.0)
	_mix_into(chord, _gen_tone(1.9, 220.0, 207.6, "tri", 0.20), 0.04)
	_mix_into(chord, _gen_tone(1.7, 329.6, 311.1, "sine", 0.16), 0.08)
	_sfx_streams["chapter_chord"] = _make_wav(chord)

	# Multi-voice Lovecraftian "Tekeli-li!" alien piping
	_sfx_streams["pipe_beckon"] = _gen_piping([
		[0.0, 440.0, 466.0, 0.48, 0.28],
		[0.48, 554.0, 523.0, 0.56, 0.28],
		[1.0, 622.0, 587.0, 0.48, 0.26],
		[1.48, 493.0, 415.0, 0.85, 0.30],
	], 2.4)
	_sfx_streams["pipe_mimic"] = _gen_piping([
		[0.0, 740.0, 690.0, 0.16, 0.34],
		[0.18, 660.0, 610.0, 0.18, 0.34],
		[0.37, 587.0, 495.0, 0.34, 0.36],
		[0.72, 523.0, 392.0, 0.42, 0.36],
		[1.14, 415.0, 290.0, 0.62, 0.38],
	], 1.85)
	_sfx_streams["pipe_swarm"] = _gen_piping([
		[0.0, 523.0, 325.0, 1.15, 0.24],
		[0.08, 554.0, 344.0, 1.15, 0.24],
		[0.16, 659.0, 408.0, 1.15, 0.24],
		[0.24, 740.0, 458.0, 1.15, 0.22],
		[0.32, 415.0, 258.0, 1.15, 0.24],
	], 1.55)
