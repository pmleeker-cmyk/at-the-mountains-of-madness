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

# Sounds placed in the world: a small pool of players, each on its own bus with a stereo panner
const SPATIAL_VOICES := 6
var _spatial: Array[AudioStreamPlayer] = []
var _spatial_pan: Array[AudioEffectPanner] = []
var _spatial_idx: int = 0

# Chapter 0 room ambience: looping layers that fade and pan with where the Professor stands
const CAMPUS_LAYERS: Array[String] = ["rain", "fire", "hum", "gramophone"]
const CAMPUS_FIRE_X := {"study": 3.6, "lounge": 11.0}
const CAMPUS_RADIO_X := 16.0
const CAMPUS_CLOCK_X := 8.62
const CAMPUS_GRAMOPHONE_X := 4.9
var _campus_players: Dictionary = {}
var _campus_panners: Dictionary = {}
var _campus_target_db: Dictionary = {}
var _campus_target_pan: Dictionary = {}
var _campus_room: String = ""
var _campus_listener_x: float = 0.0
var _gramophone_on: bool = false
var _tick_timer: float = 0.0
var _tick_flip: bool = false
var _pop_timer: float = 1.0
var _thunder_timer: float = 14.0
var _creak_timer: float = 6.0
var _page_timer: float = 9.0
var _exp_ambient_timer: float = 3.5
var _heartbeat_timer: float = 1.2
var _strego_drum_timer: float = 0.83
var _shepard_player: AudioStreamPlayer
var _target_shepard_db: float = -80.0
const CRITICAL_SFX_KEYS := ["jump", "land", "dash", "telegraph", "hit", "impact_thwack", "swing", "explosion", "camera_flash"]
const AUDIO_CACHE_VERSION := 2
var audio_cache_path: String = "user://audio_bank_cache_v1.bin"
var loaded_from_cache: bool = false
var last_bank_load_ms: float = 0.0
var authored_audio_loaded_count: int = 0
var campus_cue_counts: Dictionary = {}
var last_spatial_pan: float = 0.0

const AUTHORED_AUDIO_KEYS := [
	"wind_loop", "static_loop", "shepard_loop", "amb_rain", "amb_fire", "amb_hum",
	"step_snow", "step_stone", "step_ice", "step_catwalk",
	"step_wharf", "step_leaves", "step_obsidian", "step_shale", "step_sea",
	"step_rug", "step_wood", "step_flag", "step_tar",
	"swing", "hit", "impact_thwack", "damage", "dash",
	"flare", "explosion", "camera_flash",
	"telegraph", "lash_warn", "clash_roar", "elder", "elder_wing",
	"polyp_whistle", "migo_drone", "migo_buzz", "nightgaunt_wing", "jenkin_titter", "jenkin_skitter", "penguin",
	"pipe_beckon", "pipe_mimic", "pipe_swarm",
	"kettle_simmer", "flask", "heartbeat", "heartbeat_pulse", "lamp_on", "lamp_off", "carbide_sputter",
	"carpathian_flute", "ibn_ghazi_shimmer", "commoriom_resonance", "stregoicavar_bell", "stregoicavar_drum",
	"whippoorwill", "surf_swell", "gust_whoosh", "ice_creak", "mirage_thunder",
	"clock_tick", "clock_tock", "fire_pop", "thunder_far", "timber_creak",
	"card_drawer", "latch", "gate_rattle", "tea_clink", "needle_drop",
	"radio_tune", "lever_clank", "mantle_pick", "workbench_craft", "sonar",
	"crookes_zap", "morse_ping", "ammonia_hiss", "pick_hook", "dial_turn", "dial_lock",
	"drip", "crackle", "glacier", "stone",
	"paper", "page_turn", "brass", "chapter_chord", "beacon", "door_open",
]
const AUTHORED_LOOP_KEYS := ["wind_loop", "static_loop", "shepard_loop", "amb_rain", "amb_fire", "amb_hum"]


func _ready() -> void:
	_setup_bus_effects()
	var t0 := Time.get_ticks_usec()
	if _load_audio_cache(audio_cache_path):
		loaded_from_cache = true
	else:
		loaded_from_cache = false
		_synthesize_bank()
		_save_audio_cache(audio_cache_path)
	_overlay_authored_audio_files()
	last_bank_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0

	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = "Ambience"
	_wind_player.stream = _sfx_streams["wind_loop"]
	_wind_player.volume_db = -20.0
	add_child(_wind_player)
	_wind_player.play()

	_static_player = AudioStreamPlayer.new()
	_static_player.bus = "Ambience"
	_static_player.stream = _sfx_streams["static_loop"]
	_static_player.volume_db = -80.0
	add_child(_static_player)
	_static_player.play()

	_shepard_player = AudioStreamPlayer.new()
	_shepard_player.bus = "Ambience"
	_shepard_player.stream = _sfx_streams["shepard_loop"]
	_shepard_player.volume_db = -80.0
	add_child(_shepard_player)
	_shepard_player.play()

	for _i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		add_child(p)
		_pool.append(p)

	for i in range(SPATIAL_VOICES):
		var pan := _make_panned_bus("Spatial%d" % i, "Ambience")
		var sp := AudioStreamPlayer.new()
		sp.bus = "Spatial%d" % i
		add_child(sp)
		_spatial.append(sp)
		_spatial_pan.append(pan)
	for layer in CAMPUS_LAYERS:
		var bus_name := "Campus_" + layer
		_campus_panners[layer] = _make_panned_bus(bus_name, "Ambience")
		var lp := AudioStreamPlayer.new()
		lp.bus = bus_name
		lp.volume_db = -80.0
		if _sfx_streams.has("amb_" + layer):
			lp.stream = _sfx_streams["amb_" + layer]
		add_child(lp)
		_campus_players[layer] = lp
		_campus_target_db[layer] = -80.0

	apply_volume_settings()


func _make_panned_bus(bus_name: String, send_to: String = "Master") -> AudioEffectPanner:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, send_to)
		AudioServer.add_bus_effect(idx, AudioEffectPanner.new())
	return AudioServer.get_bus_effect(idx, 0) as AudioEffectPanner


func _process(delta: float) -> void:
	_update_campus_ambience(delta)
	if _lp_filter:
		_lp_filter.cutoff_hz = lerpf(_lp_filter.cutoff_hz, _target_cutoff, clampf(delta * 5.0, 0.0, 1.0))
	if _wind_player:
		var w_db := -80.0 if GameState.muted else _target_wind_db
		_wind_player.volume_db = lerpf(_wind_player.volume_db, w_db, clampf(delta * 4.0, 0.0, 1.0))
	if _static_player:
		var s_db := -80.0 if GameState.muted else _target_static_db
		_static_player.volume_db = lerpf(_static_player.volume_db, s_db, clampf(delta * 10.0, 0.0, 1.0))
	if _shepard_player:
		var sh_db := -80.0 if (GameState.muted or GameState.chapter == 0) else _target_shepard_db
		_shepard_player.volume_db = lerpf(_shepard_player.volume_db, sh_db, clampf(delta * 2.5, 0.0, 1.0))


func _setup_bus_effects() -> void:
	# Master bus peak limiter (-1.0 dB FS ceiling) prevents clipping during simultaneous flare, flash & screech cues
	var master_idx := 0
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -2.0
	AudioServer.add_bus_effect(master_idx, limiter)

	# Unfiltered GameplaySFX bus: survival/platforming cues stay crisp even under heavy dread filtering
	var sfx_idx := AudioServer.get_bus_index("GameplaySFX")
	if sfx_idx < 0:
		AudioServer.add_bus()
		sfx_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(sfx_idx, "GameplaySFX")
		AudioServer.set_bus_send(sfx_idx, "Master")

	# Filtered Ambience bus: carries low-pass dread filter & room reverb without muffling GameplaySFX
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if amb_idx < 0:
		AudioServer.add_bus()
		amb_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(amb_idx, "Ambience")
		AudioServer.set_bus_send(amb_idx, "Master")
	_lp_filter = AudioEffectLowPassFilter.new()
	_lp_filter.cutoff_hz = 4800.0
	_lp_filter.resonance = 0.65
	AudioServer.add_bus_effect(amb_idx, _lp_filter)

	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.72
	_reverb.damping = 0.55
	_reverb.wet = 0.14
	AudioServer.add_bus_effect(amb_idx, _reverb)


func apply_volume_settings() -> void:
	var bus_idx := 0
	AudioServer.set_bus_mute(bus_idx, GameState.muted)
	var db := linear_to_db(maxf(0.001, GameState.volume))
	AudioServer.set_bus_volume_db(bus_idx, db)


func set_acoustics(in_ruins: bool, is_sea: bool, hidden_full: bool, paused: bool) -> void:
	if GameState.chapter == 0:
		# Campus rooms: clear, warm, and not a breath of Antarctic wind
		_target_cutoff = 950.0 if paused else 7600.0
		_target_wind_db = -80.0
		if _reverb:
			match GameState.campus_room:
				"library":
					# vaulted stone: long and bright
					_reverb.wet = 0.30
					_reverb.room_size = 0.86
					_reverb.damping = 0.32
				"lounge":
					_reverb.wet = 0.12
					_reverb.room_size = 0.46
					_reverb.damping = 0.62
				_:
					# books and carpet soak the Study up
					_reverb.wet = 0.07
					_reverb.room_size = 0.30
					_reverb.damping = 0.72
		return
	if _reverb:
		_reverb.damping = 0.55
	if paused:
		_target_cutoff = 950.0
	elif hidden_full:
		_target_cutoff = 460.0
	elif GameState.in_low_tunnel:
		_target_cutoff = 1180.0
	elif GameState.depth_cover_active:
		_target_cutoff = 1750.0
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
	p.bus = "GameplaySFX" if CRITICAL_SFX_KEYS.has(key) else "Ambience"
	p.stream = _sfx_streams[key]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


## Plays a sound from a place in the world: dx metres right (+) or left (-) of the listener.
## It pans across the stereo field and falls away with distance.
func play_sfx_at(key: String, dx: float, vol_db: float = 0.0, pitch: float = 1.0, reach: float = 24.0) -> void:
	last_spatial_pan = clampf(dx / 9.0, -1.0, 1.0) * 0.85
	if GameState.muted or not _sfx_streams.has(key) or _spatial.is_empty():
		return
	var p := _spatial[_spatial_idx]
	_spatial_pan[_spatial_idx].pan = last_spatial_pan
	_spatial_idx = (_spatial_idx + 1) % _spatial.size()
	p.stream = _sfx_streams[key]
	p.volume_db = vol_db - clampf(absf(dx) / maxf(1.0, reach), 0.0, 1.0) * 16.0
	p.pitch_scale = pitch
	p.play()


## Tells the audio which campus room the Professor is in and where he stands (room "" outside Chapter 0).
func set_campus_room(room: String, listener_x: float) -> void:
	if room != _campus_room:
		_campus_room = room
		_tick_timer = 0.4
		_pop_timer = 0.6
		_thunder_timer = randf_range(9.0, 18.0)
		_creak_timer = randf_range(4.0, 9.0)
		_page_timer = randf_range(6.0, 12.0)
	_campus_listener_x = listener_x
	_refresh_campus_targets()


func get_campus_room() -> String:
	return _campus_room


## Starts or stops the Faculty Lounge gramophone (the record is pressed on first use).
func set_gramophone(on: bool) -> void:
	_gramophone_on = on
	if on and not _sfx_streams.has("amb_gramophone"):
		var gram_path := "res://assets/audio/amb_gramophone.wav"
		var loaded_gram: AudioStreamWAV = null
		if ResourceLoader.exists(gram_path):
			var res := load(gram_path)
			if res is AudioStreamWAV:
				loaded_gram = (res as AudioStreamWAV).duplicate() as AudioStreamWAV
				loaded_gram.loop_mode = AudioStreamWAV.LOOP_FORWARD
				loaded_gram.loop_begin = 0
				loaded_gram.loop_end = loaded_gram.data.size() / (4 if loaded_gram.stereo else 2)
		_sfx_streams["amb_gramophone"] = loaded_gram if loaded_gram != null else _gen_gramophone_record()
		(_campus_players["gramophone"] as AudioStreamPlayer).stream = _sfx_streams["amb_gramophone"]
	if on:
		play_sfx_at("needle_drop", CAMPUS_GRAMOPHONE_X - _campus_listener_x, -10.0)
	_refresh_campus_targets()


func is_gramophone_on() -> bool:
	return _gramophone_on


## Target loudness of one ambience layer in dB (-80 is silent); for the headless tests.
func get_campus_layer_db(layer: String) -> float:
	return float(_campus_target_db.get(layer, -80.0))


func get_wind_target_db() -> float:
	return _target_wind_db


func has_sfx(key: String) -> bool:
	return _sfx_streams.has(key)


func _cue(key: String) -> void:
	campus_cue_counts[key] = int(campus_cue_counts.get(key, 0)) + 1


func _near(base_db: float, dx: float, reach: float, far_drop: float) -> float:
	return base_db - clampf(absf(dx) / reach, 0.0, 1.0) * far_drop


## Works out how loud each ambience layer should be, and where it sits, for the room and listener.
func _refresh_campus_targets() -> void:
	var room := _campus_room if GameState.chapter == 0 else ""
	var lx := _campus_listener_x
	var targets := {"rain": -80.0, "fire": -80.0, "hum": -80.0, "gramophone": -80.0}
	var pans := {"rain": 0.0, "fire": 0.0, "hum": 0.0, "gramophone": 0.0}
	match room:
		"study":
			targets["rain"] = -27.0
			var fdx := float(CAMPUS_FIRE_X["study"]) - lx
			targets["fire"] = _near(-15.0, fdx, 16.0, 11.0)
			pans["fire"] = clampf(fdx / 9.0, -1.0, 1.0) * 0.8
			var rdx := CAMPUS_RADIO_X - lx
			targets["hum"] = _near(-25.0, rdx, 9.0, 20.0)
			pans["hum"] = clampf(rdx / 7.0, -1.0, 1.0) * 0.8
		"library":
			# rain on the lancets is the loudest thing in the room
			targets["rain"] = -21.5
		"lounge":
			targets["rain"] = -28.0
			var ldx := float(CAMPUS_FIRE_X["lounge"]) - lx
			targets["fire"] = _near(-10.5, ldx, 16.0, 9.0)
			pans["fire"] = clampf(ldx / 9.0, -1.0, 1.0) * 0.8
			if _gramophone_on:
				var gdx := CAMPUS_GRAMOPHONE_X - lx
				targets["gramophone"] = _near(-11.0, gdx, 18.0, 10.0)
				pans["gramophone"] = clampf(gdx / 9.0, -1.0, 1.0) * 0.8
	_campus_target_db = targets
	_campus_target_pan = pans


func _update_campus_ambience(delta: float) -> void:
	_refresh_campus_targets()
	var room := _campus_room if GameState.chapter == 0 else ""
	var lx := _campus_listener_x
	var targets := _campus_target_db
	var pans := _campus_target_pan
	for layer in CAMPUS_LAYERS:
		if not _campus_players.has(layer):
			continue
		var p := _campus_players[layer] as AudioStreamPlayer
		var want: float = -80.0 if GameState.muted else float(targets[layer])
		p.volume_db = lerpf(p.volume_db, want, clampf(delta * 3.5, 0.0, 1.0))
		(_campus_panners[layer] as AudioEffectPanner).pan = lerpf((_campus_panners[layer] as AudioEffectPanner).pan, float(pans[layer]), clampf(delta * 6.0, 0.0, 1.0))
		if p.stream != null:
			if want > -70.0 and not p.playing:
				p.play()
			elif want <= -70.0 and p.playing and p.volume_db < -68.0:
				p.stop()
	if room == "" or GameState.is_menu_paused():
		return

	# One-shot room cues, placed where their source stands
	if room == "study":
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer += 1.0
			_tick_flip = not _tick_flip
			play_sfx_at("clock_tick" if _tick_flip else "clock_tock", CAMPUS_CLOCK_X - lx, -19.0, 1.0, 20.0)
			_cue("clock")
	if CAMPUS_FIRE_X.has(room):
		_pop_timer -= delta
		if _pop_timer <= 0.0:
			_pop_timer = randf_range(0.5, 1.9) if room == "study" else randf_range(0.3, 1.2)
			play_sfx_at("fire_pop", float(CAMPUS_FIRE_X[room]) - lx + randf_range(-0.4, 0.4), -17.0 if room == "study" else -13.0, randf_range(0.8, 1.3), 18.0)
			_cue("fire_pop")
	_thunder_timer -= delta
	if _thunder_timer <= 0.0:
		_thunder_timer = randf_range(22.0, 46.0)
		play_sfx_at("thunder_far", randf_range(-7.0, 7.0), -15.0 if room == "lounge" else -19.0, randf_range(0.85, 1.1), 60.0)
		_cue("thunder")
	if room == "library":
		_creak_timer -= delta
		if _creak_timer <= 0.0:
			_creak_timer = randf_range(9.0, 21.0)
			play_sfx_at("timber_creak", randf_range(-8.0, 8.0), -20.0, randf_range(0.8, 1.2), 40.0)
			_cue("timber_creak")
		_page_timer -= delta
		if _page_timer <= 0.0:
			_page_timer = randf_range(11.0, 24.0)
			play_sfx_at("page_turn", randf_range(-9.0, 9.0), -25.0, randf_range(0.9, 1.15), 40.0)
			_cue("page_turn")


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
		"rug":
			key = "step_rug"
			vol = -19.0 if sneaking else -14.5
			pitch = randf_range(0.92, 1.08)
		"wood":
			key = "step_wood"
			vol = -15.0 if sneaking else -9.5
			pitch = randf_range(0.90, 1.10)
		"flag":
			key = "step_flag"
			vol = -14.5 if sneaking else -9.0
			pitch = randf_range(0.94, 1.08)
		"wharf":
			key = "step_wharf"
			vol = -13.5 if sneaking else -7.0
			pitch = randf_range(0.88, 1.06)
		"leaves":
			key = "step_leaves"
			vol = -15.0 if sneaking else -8.2
			pitch = randf_range(0.92, 1.12)
		"obsidian":
			key = "step_obsidian"
			vol = -13.0 if sneaking else -6.8
			pitch = randf_range(0.96, 1.14)
		"shale":
			key = "step_shale"
			vol = -14.0 if sneaking else -7.4
			pitch = randf_range(0.90, 1.10)
		_:
			key = "step_sea" if is_sea else ("step_stone" if in_ruins else "step_snow")
	play_sfx(_pick_footstep_variant(key), vol, pitch)


var _step_variant_cache: Dictionary = {} # base_key -> Array[String] of loaded variant keys (e.g. step_snow_1..4)
var _last_step_variant: Dictionary = {} # base_key -> last variant key played


func _pick_footstep_variant(base_key: String) -> String:
	if not _step_variant_cache.has(base_key):
		var found: Array[String] = []
		for i in range(1, 5):
			var vkey := "%s_%d" % [base_key, i]
			var vpath := "res://assets/audio/%s.wav" % vkey
			if ResourceLoader.exists(vpath):
				if not _sfx_streams.has(vkey):
					var stream: AudioStream = load(vpath)
					if stream != null:
						_sfx_streams[vkey] = stream
				if _sfx_streams.has(vkey):
					found.append(vkey)
		_step_variant_cache[base_key] = found
	var variants: Array = _step_variant_cache[base_key]
	if variants.is_empty():
		return base_key
	if variants.size() == 1:
		return String(variants[0])
	var last_k := String(_last_step_variant.get(base_key, ""))
	var pick := String(variants[randi() % variants.size()])
	if pick == last_k:
		pick = String(variants[(variants.find(pick) + 1) % variants.size()])
	_last_step_variant[base_key] = pick
	return pick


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
	# heard from the side the thing is on
	play_sfx_at(key, dx, linear_to_db(maxf(0.05, atten * 0.72)), randf_range(0.97, 1.03), 400.0)


func _save_audio_cache(path: String) -> bool:
	if _sfx_streams.is_empty():
		return false
	var entries := {}
	for key in _sfx_streams.keys():
		var wav := _sfx_streams[key] as AudioStreamWAV
		if wav == null:
			continue
		entries[String(key)] = {
			"data": wav.data,
			"mix_rate": wav.mix_rate,
			"stereo": wav.stereo,
			"loop": wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,
			"loop_end": wav.loop_end,
		}
	var payload := {
		"version": AUDIO_CACHE_VERSION,
		"sample_rate": SAMPLE_RATE,
		"streams": entries,
	}
	var tmp_path := path + ".tmp"
	var f := FileAccess.open_compressed(tmp_path, FileAccess.WRITE, FileAccess.COMPRESSION_FASTLZ)
	if not f:
		return false
	f.store_var(payload, false)
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
		return false
	return true


func _load_audio_cache(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_FASTLZ)
	if not f:
		return false
	var payload: Variant = f.get_var(false)
	f.close()
	if typeof(payload) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = payload
	if int(d.get("version", -1)) != AUDIO_CACHE_VERSION or int(d.get("sample_rate", -1)) != SAMPLE_RATE:
		return false
	var raw_streams: Variant = d.get("streams", null)
	if typeof(raw_streams) != TYPE_DICTIONARY:
		return false
	var entries: Dictionary = raw_streams
	# Require core anchors so a partial or outdated cache always falls back cleanly.
	for req in ["wind_loop", "static_loop", "shepard_loop", "amb_rain", "carbide_sputter", "carpathian_flute", "ibn_ghazi_shimmer"]:
		if not entries.has(req):
			return false
	var rebuilt := {}
	for key in entries.keys():
		var item: Variant = entries[key]
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var idict: Dictionary = item
		var raw_bytes: Variant = idict.get("data", null)
		if typeof(raw_bytes) != TYPE_PACKED_BYTE_ARRAY:
			return false
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = int(idict.get("mix_rate", SAMPLE_RATE))
		wav.stereo = bool(idict.get("stereo", false))
		wav.data = raw_bytes as PackedByteArray
		if bool(idict.get("loop", false)):
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(idict.get("loop_end", wav.data.size() / (4 if wav.stereo else 2)))
		rebuilt[String(key)] = wav
	_sfx_streams = rebuilt
	return true


func _overlay_authored_audio_files() -> void:
	authored_audio_loaded_count = 0
	for key in AUTHORED_AUDIO_KEYS:
		var path := "res://assets/audio/%s.wav" % String(key)
		if not ResourceLoader.exists(path):
			continue
		var res := load(path)
		if res is AudioStreamWAV:
			var wav := (res as AudioStreamWAV).duplicate() as AudioStreamWAV
			if AUTHORED_LOOP_KEYS.has(key):
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = wav.data.size() / (4 if wav.stereo else 2)
			_sfx_streams[String(key)] = wav
			authored_audio_loaded_count += 1


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		bytes.encode_s16(i * 2, clampi(int(samples[i] * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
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
	_synthesize_campus_bank()
	_synthesize_expedition_extras()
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

	# Chapter V-VIII procedural surface footsteps (Innsmouth wet wharf, Dunwich dry leaves, Commoriom obsidian, Stregoicavar shale)
	var wharf_st := _gen_filtered_noise(0.13, 0.26, 0.44, true)
	_mix_into(wharf_st, _gen_tone(0.12, 132.0, 74.0, "sine", 0.38))
	_mix_into(wharf_st, _gen_tone(0.06, 310.0, 190.0, "tri", 0.16), 0.015)
	_sfx_streams["step_wharf"] = _make_wav(wharf_st)

	var leaves_st := _gen_filtered_noise(0.15, 0.56, 0.48, true)
	_mix_into(leaves_st, _gen_filtered_noise(0.08, 0.78, 0.28, true), 0.03)
	_sfx_streams["step_leaves"] = _make_wav(leaves_st)

	var obs_st := _gen_filtered_noise(0.09, 0.48, 0.38, true)
	_mix_into(obs_st, _gen_tone(0.07, 1180.0, 740.0, "tri", 0.22))
	_mix_into(obs_st, _gen_tone(0.08, 175.0, 86.0, "sine", 0.26))
	_sfx_streams["step_obsidian"] = _make_wav(obs_st)

	var shale_st := _gen_filtered_noise(0.14, 0.42, 0.46, true)
	_mix_into(shale_st, _gen_tone(0.05, 520.0, 290.0, "tri", 0.18), 0.02)
	_mix_into(shale_st, _gen_filtered_noise(0.06, 0.62, 0.26, true), 0.05)
	_sfx_streams["step_shale"] = _make_wav(shale_st)

	# Sculpted hero-prop foley: potbelly stove kettle simmer, bulkhead counterweight lever clank, ice-pick ledge bite
	var kettle := _blank(0.55)
	_mix_into(kettle, _gen_filtered_noise(0.48, 0.72, 0.18, true), 0.02)
	_mix_into(kettle, _gen_tone(0.32, 1680.0, 1740.0, "sine", 0.07), 0.06)
	_sfx_streams["kettle_simmer"] = _make_wav(kettle)

	var lever := _blank(0.34)
	_mix_into(lever, _gen_tone(0.06, 480.0, 210.0, "square", 0.28), 0.0)
	_mix_into(lever, _gen_tone(0.18, 128.0, 58.0, "sine", 0.42), 0.04)
	_mix_into(lever, _gen_filtered_noise(0.16, 0.22, 0.34, true), 0.06)
	_sfx_streams["lever_clank"] = _make_wav(lever)

	var mantle := _blank(0.18)
	_mix_into(mantle, _gen_tone(0.045, 1620.0, 920.0, "tri", 0.30), 0.0)
	_mix_into(mantle, _gen_filtered_noise(0.11, 0.58, 0.34, true), 0.015)
	_sfx_streams["mantle_pick"] = _make_wav(mantle)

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


# ----------------------------------------------------------------------------
# Campus ambience, foley and the newer expedition cues (all synthesized here)
# ----------------------------------------------------------------------------

## Noise burst with its own attack time and decay curve.
func _gen_burst(dur: float, alpha: float, amp: float, attack: float = 0.004, decay_pow: float = 2.0) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var att := maxf(1.0, attack * SAMPLE_RATE)
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		lp = lp + alpha * (randf_range(-1.0, 1.0) - lp)
		out[i] = lp * minf(1.0, float(i) / att) * pow(1.0 - t, decay_pow) * amp
	return out


## Folds the tail of a buffer into its head so it loops without a click.
func _loopable(buf: PackedFloat32Array, fade_sec: float = 0.08) -> PackedFloat32Array:
	var fade := mini(int(fade_sec * SAMPLE_RATE), buf.size() / 3)
	var n := buf.size() - fade
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = buf[i]
	for i in range(fade):
		var t := float(i) / float(fade)
		out[i] = buf[i] * t + buf[n + i] * (1.0 - t)
	return out


func _blank(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * SAMPLE_RATE))
	return out


func _synthesize_campus_bank() -> void:
	# Rain on leaded glass: a soft hiss with single drops ticking on the panes
	var rain := _blank(3.2)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(rain.size()):
		var w := randf_range(-1.0, 1.0)
		lp = lp + 0.55 * (w - lp)
		lp2 = lp2 + 0.08 * (w - lp2)
		rain[i] = (lp - lp2) * 0.20
	for d in range(64):
		_mix_into(rain, _gen_tone(randf_range(0.008, 0.020), randf_range(1900.0, 4200.0), randf_range(1200.0, 2600.0), "sine", randf_range(0.03, 0.10)), randf_range(0.0, 3.1))
	_sfx_streams["amb_rain"] = _make_wav(_loopable(rain), true)

	# Hearth: a low breathing roar with wood popping over it
	var fire := _blank(3.8)
	var flp := 0.0
	var hiss := 0.0
	for i in range(fire.size()):
		var t := float(i) / float(SAMPLE_RATE)
		var w2 := randf_range(-1.0, 1.0)
		flp = flp + 0.022 * (w2 - flp)
		hiss = hiss + 0.32 * (w2 - hiss)
		fire[i] = flp * (1.55 + 0.45 * sin(t * 2.1) + 0.25 * sin(t * 5.3)) + (hiss - flp) * 0.035
	for c in range(30):
		_mix_into(fire, _gen_burst(randf_range(0.006, 0.022), 0.75, randf_range(0.10, 0.34), 0.0005, 2.6), randf_range(0.0, 3.7))
	_sfx_streams["amb_fire"] = _make_wav(_loopable(fire), true)

	# Tube radio: mains hum and its harmonics under a breath of valve hiss (whole cycles, so it loops cleanly)
	var hum := _blank(1.0)
	var hl := 0.0
	for i in range(hum.size()):
		var t2 := float(i) / float(SAMPLE_RATE)
		hl = hl + 0.5 * (randf_range(-1.0, 1.0) - hl)
		hum[i] = sin(TAU * 60.0 * t2) * 0.20 + sin(TAU * 120.0 * t2) * 0.13 + sin(TAU * 180.0 * t2) * 0.05 + hl * 0.018
	_sfx_streams["amb_hum"] = _make_wav(hum, true)

	# Longcase clock
	var tick := _gen_tone(0.030, 2300.0, 1500.0, "tri", 0.30)
	_mix_into(tick, _gen_burst(0.012, 0.8, 0.22, 0.0003, 3.0))
	_sfx_streams["clock_tick"] = _make_wav(tick)
	var tock := _gen_tone(0.036, 1500.0, 950.0, "tri", 0.32)
	_mix_into(tock, _gen_burst(0.014, 0.6, 0.20, 0.0003, 3.0))
	_sfx_streams["clock_tock"] = _make_wav(tock)

	var pop := _gen_burst(0.016, 0.8, 0.55, 0.0003, 2.4)
	_mix_into(pop, _gen_tone(0.05, 170.0, 80.0, "sine", 0.22))
	_sfx_streams["fire_pop"] = _make_wav(pop)

	# Distant thunder rolling over Arkham
	var th := _blank(2.8)
	var tl := 0.0
	for i in range(th.size()):
		var u := float(i) / float(th.size())
		tl = tl + 0.010 * (randf_range(-1.0, 1.0) - tl)
		var env := minf(1.0, u * 7.0) * pow(1.0 - u, 1.5) * (0.65 + 0.35 * sin(u * 31.0))
		th[i] = clampf(tl * env * 5.5, -0.9, 0.9)
	_sfx_streams["thunder_far"] = _make_wav(th)

	# Old timbers settling: a slow stick-slip groan
	var creak := _blank(0.8)
	var ph := 0.0
	var cl := 0.0
	for i in range(creak.size()):
		var u2 := float(i) / float(creak.size())
		ph += TAU * lerpf(92.0, 138.0, u2) / float(SAMPLE_RATE)
		var slip := 0.35 + 0.65 * maxf(0.0, sin(u2 * TAU * 9.0 + sin(u2 * 40.0)))
		cl = cl + 0.25 * ((fmod(ph / PI, 2.0) - 1.0) - cl)
		creak[i] = cl * slip * sin(u2 * PI) * 0.34
	_sfx_streams["timber_creak"] = _make_wav(creak)

	# Paper and catalogue foley
	var page := _blank(0.30)
	var pl := 0.0
	for i in range(page.size()):
		var u3 := float(i) / float(page.size())
		pl = pl + 0.5 * (randf_range(-1.0, 1.0) - pl)
		page[i] = pl * pow(sin(u3 * PI), 1.6) * (0.75 + 0.25 * sin(u3 * 90.0)) * 0.30
	_mix_into(page, _gen_burst(0.03, 0.7, 0.16, 0.001, 2.0), 0.24)
	_sfx_streams["page_turn"] = _make_wav(page)

	var drawer := _blank(0.50)
	_mix_into(drawer, _gen_burst(0.34, 0.09, 0.42, 0.05, 0.8), 0.0)
	_mix_into(drawer, _gen_tone(0.07, 230.0, 120.0, "tri", 0.34), 0.33)
	_mix_into(drawer, _gen_tone(0.035, 1900.0, 1500.0, "tri", 0.14), 0.36)
	_sfx_streams["card_drawer"] = _make_wav(drawer)

	var latch := _blank(0.16)
	_mix_into(latch, _gen_tone(0.022, 980.0, 520.0, "square", 0.20), 0.0)
	_mix_into(latch, _gen_tone(0.030, 720.0, 380.0, "square", 0.22), 0.075)
	_mix_into(latch, _gen_burst(0.02, 0.6, 0.14, 0.0005, 2.5), 0.075)
	_sfx_streams["latch"] = _make_wav(latch)

	# Wrought-iron cage gate shaken on its lock
	var gate := _blank(0.62)
	for g in range(7):
		var gf: float = float([1240.0, 1730.0, 2110.0, 860.0][g % 4]) * randf_range(0.97, 1.03)
		_mix_into(gate, _gen_tone(randf_range(0.07, 0.14), gf, gf * 0.985, "tri", randf_range(0.08, 0.16)), float(g) * 0.055 + randf_range(0.0, 0.03))
	_mix_into(gate, _gen_tone(0.12, 150.0, 70.0, "tri", 0.36), 0.0)
	_mix_into(gate, _gen_tone(0.10, 130.0, 64.0, "tri", 0.28), 0.30)
	_sfx_streams["gate_rattle"] = _make_wav(gate)

	# Door: brass latch, a slow hinge, the leaf settling home
	var door := _blank(0.95)
	_mix_into(door, _gen_tone(0.025, 900.0, 480.0, "square", 0.20), 0.0)
	var dph := 0.0
	var dl := 0.0
	var d0 := int(0.08 * SAMPLE_RATE)
	var dn := int(0.52 * SAMPLE_RATE)
	for i in range(dn):
		var u4 := float(i) / float(dn)
		dph += TAU * (210.0 + 70.0 * u4 + 14.0 * sin(u4 * 55.0)) / float(SAMPLE_RATE)
		dl = dl + 0.22 * ((fmod(dph / PI, 2.0) - 1.0) - dl)
		door[d0 + i] = clampf(door[d0 + i] + dl * sin(u4 * PI) * (0.5 + 0.5 * maxf(0.0, sin(u4 * TAU * 13.0))) * 0.20, -0.95, 0.95)
	_mix_into(door, _gen_tone(0.16, 95.0, 48.0, "sine", 0.42), 0.68)
	_mix_into(door, _gen_burst(0.05, 0.2, 0.20, 0.001, 2.0), 0.68)
	_sfx_streams["door_open"] = _make_wav(door)

	# China: cup set on saucer, a spoon against the rim
	var tea := _blank(0.55)
	_mix_into(tea, _gen_tone(0.20, 2640.0, 2610.0, "sine", 0.20), 0.0)
	_mix_into(tea, _gen_tone(0.14, 3960.0, 3930.0, "sine", 0.10), 0.0)
	_mix_into(tea, _gen_tone(0.22, 3120.0, 3100.0, "sine", 0.16), 0.17)
	_mix_into(tea, _gen_tone(0.12, 4680.0, 4650.0, "sine", 0.07), 0.17)
	_mix_into(tea, _gen_tone(0.10, 2380.0, 2370.0, "sine", 0.09), 0.36)
	_sfx_streams["tea_clink"] = _make_wav(tea)

	# Shortwave: a heterodyne whistle swept through static, with a few stray dots
	var tune := _blank(0.70)
	_mix_into(tune, _gen_filtered_noise(0.66, 0.5, 0.13, true), 0.0)
	_mix_into(tune, _gen_tone(0.55, 2600.0, 520.0, "sine", 0.12), 0.04)
	for b in range(4):
		_mix_into(tune, _gen_tone(0.035, 840.0, 840.0, "sine", 0.12), 0.30 + float(b) * 0.075)
	_sfx_streams["radio_tune"] = _make_wav(tune)

	# Needle set down on shellac
	var needle := _blank(0.30)
	_mix_into(needle, _gen_tone(0.05, 160.0, 70.0, "sine", 0.40), 0.0)
	_mix_into(needle, _gen_burst(0.26, 0.6, 0.16, 0.002, 1.2), 0.02)
	_sfx_streams["needle_drop"] = _make_wav(needle)

	# Campus footsteps: wool rug, oak boards, library flagstone
	var rug := _gen_burst(0.09, 0.05, 0.75, 0.004, 2.0)
	_mix_into(rug, _gen_tone(0.08, 92.0, 58.0, "sine", 0.22))
	_sfx_streams["step_rug"] = _make_wav(rug)
	var wood := _gen_tone(0.075, 195.0, 108.0, "tri", 0.34)
	_mix_into(wood, _gen_burst(0.03, 0.34, 0.26, 0.0005, 2.4))
	_mix_into(wood, _gen_tone(0.05, 410.0, 300.0, "sine", 0.08), 0.004)
	_sfx_streams["step_wood"] = _make_wav(wood)
	var flag := _gen_burst(0.05, 0.55, 0.32, 0.0004, 2.6)
	_mix_into(flag, _gen_tone(0.06, 330.0, 190.0, "tri", 0.22))
	_mix_into(flag, _gen_tone(0.09, 760.0, 700.0, "sine", 0.05), 0.01)
	_sfx_streams["step_flag"] = _make_wav(flag)


## A slow original waltz in A minor, as heard through a 1931 acoustic horn:
## thin, wavering, and crackling. Eight bars, pressed the first time the record is played.
func _gen_gramophone_record() -> AudioStreamWAV:
	var beat := 0.50
	var bars := 8
	var total := beat * 3.0 * float(bars)
	var n := int(total * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	# melody: [beat offset, length in beats, frequency]
	var a4 := 440.0
	var mel: Array = [
		[0.0, 2.0, a4], [2.0, 1.0, 523.25],
		[3.0, 2.0, 659.25], [5.0, 1.0, 587.33],
		[6.0, 1.0, 523.25], [7.0, 1.0, 493.88], [8.0, 1.0, a4],
		[9.0, 3.0, 415.30],
		[12.0, 2.0, 349.23], [14.0, 1.0, a4],
		[15.0, 2.0, 523.25], [17.0, 1.0, 493.88],
		[18.0, 1.0, a4], [19.0, 1.0, 415.30], [20.0, 1.0, 493.88],
		[21.0, 3.0, a4],
	]
	# oom-pah-pah: bass note then two soft chords per bar
	var bass: Array = [110.0, 110.0, 146.83, 164.81, 87.31, 130.81, 164.81, 110.0]
	var chords: Array = [
		[261.63, 329.63], [261.63, 329.63], [293.66, 349.23], [246.94, 329.63],
		[261.63, 349.23], [261.63, 329.63], [246.94, 329.63], [261.63, 329.63],
	]
	var voices: Array = []
	for m in mel:
		voices.append([float(m[0]) * beat, float(m[1]) * beat * 0.96, float(m[2]), 0.30, true])
	for b in range(bars):
		var t0 := float(b) * 3.0 * beat
		voices.append([t0, beat * 0.9, float(bass[b]) * 2.0, 0.20, false])
		for k in [1.0, 2.0]:
			for cf in chords[b]:
				voices.append([t0 + k * beat, beat * 0.55, float(cf), 0.085, false])
	for v in voices:
		var start := int(float(v[0]) * SAMPLE_RATE)
		var m_n := int(float(v[1]) * SAMPLE_RATE)
		var f: float = v[2]
		var amp: float = v[3]
		var lead: bool = v[4]
		var ph1 := 0.0
		var ph2 := 0.0
		for i in range(m_n):
			var idx := start + i
			if idx >= n:
				break
			var u := float(i) / float(maxi(1, m_n - 1))
			var tt := float(idx) / float(SAMPLE_RATE)
			# wow from an off-centre record, and a little vibrato on the fiddle line
			var freq := f * (1.0 + 0.004 * sin(tt * TAU * 0.55)) * ((1.0 + 0.006 * sin(tt * TAU * 5.6)) if lead else 1.0)
			ph1 += TAU * freq / float(SAMPLE_RATE)
			ph2 += TAU * freq * 2.0 / float(SAMPLE_RATE)
			var env := minf(1.0, u * (14.0 if lead else 40.0)) * (pow(1.0 - u, 0.6) if lead else pow(1.0 - u, 1.8))
			buf[idx] += (sin(ph1) * 0.72 + sin(ph2) * 0.22 + sin(ph1 * 3.0) * 0.10) * env * amp
	# the horn: no bass and no top, then surface hiss and crackle
	var lo := 0.0
	var hi := 0.0
	var hs := 0.0
	for i in range(n):
		hi = hi + 0.36 * (buf[i] - hi)
		lo = lo + 0.045 * (hi - lo)
		hs = hs + 0.6 * (randf_range(-1.0, 1.0) - hs)
		var s := (hi - lo) * 1.5 + hs * 0.022
		if randf() < 0.0011:
			s += randf_range(-0.35, 0.35)
		buf[i] = clampf(s, -0.9, 0.9)
	return _make_wav(_loopable(buf, 0.03), true)


func _synthesize_expedition_extras() -> void:
	# Katabatic gust: wind that arrives, howls and passes
	var gust := _blank(1.7)
	var gl := 0.0
	for i in range(gust.size()):
		var u := float(i) / float(gust.size())
		var alpha := 0.02 + 0.10 * sin(u * PI)
		gl = gl + alpha * (randf_range(-1.0, 1.0) - gl)
		gust[i] = clampf(gl * pow(sin(u * PI), 1.4) * 1.5, -0.9, 0.9)
	_sfx_streams["gust_whoosh"] = _make_wav(gust)

	# Ice working under its own weight: a dry crack and a falling squeal
	var ice := _blank(0.9)
	_mix_into(ice, _gen_burst(0.05, 0.85, 0.5, 0.0003, 2.2), 0.0)
	_mix_into(ice, _gen_tone(0.55, 1750.0, 520.0, "tri", 0.13), 0.03)
	_mix_into(ice, _gen_tone(0.30, 2900.0, 1300.0, "sine", 0.07), 0.05)
	_mix_into(ice, _gen_burst(0.03, 0.8, 0.3, 0.0003, 2.2), 0.42)
	_mix_into(ice, _gen_tone(0.4, 96.0, 44.0, "sine", 0.30), 0.02)
	_sfx_streams["ice_creak"] = _make_wav(ice)

	# Flying Polyp: a whistling that is half wind and half voice
	var polyp := _blank(1.5)
	var pph := 0.0
	var pl := 0.0
	for i in range(polyp.size()):
		var u2 := float(i) / float(polyp.size())
		var f := 1500.0 + 520.0 * sin(u2 * TAU * 1.5) + 180.0 * sin(u2 * TAU * 7.0)
		pph += TAU * f / float(SAMPLE_RATE)
		pl = pl + 0.30 * (randf_range(-1.0, 1.0) - pl)
		polyp[i] = (sin(pph) * 0.22 + pl * 0.16 * (0.5 + 0.5 * sin(u2 * TAU * 3.0))) * sin(u2 * PI)
	_sfx_streams["polyp_whistle"] = _make_wav(polyp)

	# Brown Jenkin: a quick, thin tittering
	var titter := _blank(0.62)
	for j in range(6):
		var jf := randf_range(2300.0, 3300.0)
		_mix_into(titter, _gen_tone(0.07, jf, jf * randf_range(1.15, 1.4), "saw", 0.16), float(j) * 0.09 + randf_range(0.0, 0.02))
	_sfx_streams["jenkin_titter"] = _make_wav(titter)
	var skitter := _blank(0.36)
	for k in range(9):
		_mix_into(skitter, _gen_burst(0.014, 0.7, 0.24, 0.0003, 2.5), float(k) * 0.036 + randf_range(0.0, 0.008))
	_sfx_streams["jenkin_skitter"] = _make_wav(skitter)

	# Night-Gaunt: two slow leathery wingbeats and nothing else, for they have no voice
	var wing := _blank(0.95)
	for wv in range(2):
		_mix_into(wing, _gen_burst(0.34, 0.035, 1.6, 0.09, 1.3), float(wv) * 0.46)
		_mix_into(wing, _gen_burst(0.10, 0.28, 0.22, 0.01, 2.0), float(wv) * 0.46 + 0.10)
	_sfx_streams["nightgaunt_wing"] = _make_wav(wing)

	# Mi-Go: the buzzing imitation of speech, closer and clearer than the radio ghost
	var migo := _blank(0.9)
	var mph := 0.0
	for i in range(migo.size()):
		var u3 := float(i) / float(migo.size())
		var mf := 118.0 + 26.0 * sin(u3 * TAU * 4.0) + 60.0 * floorf(u3 * 5.0) / 5.0
		mph += TAU * mf / float(SAMPLE_RATE)
		var form := 0.55 + 0.45 * sin(u3 * TAU * 6.5)
		migo[i] = (fmod(mph / PI, 2.0) - 1.0) * (0.5 + 0.5 * sin(mph * 7.0)) * form * sin(u3 * PI) * 0.26
	_sfx_streams["migo_drone"] = _make_wav(migo)

	# A blow that lands: short, dry, with weight under it (hit-stop accompanies it)
	var thwack := _blank(0.16)
	_mix_into(thwack, _gen_burst(0.05, 0.5, 0.6, 0.0003, 2.2), 0.0)
	_mix_into(thwack, _gen_tone(0.13, 150.0, 52.0, "sine", 0.55), 0.0)
	_sfx_streams["impact_thwack"] = _make_wav(thwack)

	# Predator telegraph: a rising two-note warning that sits above the wind
	var tele := _blank(0.36)
	_mix_into(tele, _gen_tone(0.16, 540.0, 620.0, "tri", 0.26), 0.0)
	_mix_into(tele, _gen_tone(0.18, 720.0, 880.0, "tri", 0.28), 0.15)
	_sfx_streams["telegraph"] = _make_wav(tele)

	# Dunwich night-bird: classic three-note whippoorwill call (silences when the Horror nears)
	var whip := _blank(0.55)
	_mix_into(whip, _gen_tone(0.11, 1180.0, 1080.0, "sine", 0.16), 0.0)
	_mix_into(whip, _gen_tone(0.09, 890.0, 860.0, "sine", 0.12), 0.14)
	_mix_into(whip, _gen_tone(0.18, 1040.0, 1480.0, "sine", 0.18), 0.26)
	_sfx_streams["whippoorwill"] = _make_wav(whip)

	# Innsmouth coastal surf swell (volume scales dynamically with Spring Tide level)
	var surf := _gen_filtered_noise(1.6, 0.04, 0.26, true)
	_sfx_streams["surf_swell"] = _make_wav(surf)

	# Low-Sanity dynamic heartbeat pulse (sub-bass lub-dub)
	var hb := _blank(0.42)
	_mix_into(hb, _gen_tone(0.11, 62.0, 44.0, "sine", 0.42), 0.0)
	_mix_into(hb, _gen_tone(0.13, 52.0, 38.0, "sine", 0.34), 0.18)
	_sfx_streams["heartbeat_pulse"] = _make_wav(hb)

	# Distant Stregoicavar iron midnight bell toll
	var bell := _blank(1.4)
	_mix_into(bell, _gen_tone(1.3, 184.0, 182.0, "sine", 0.24), 0.0)
	_mix_into(bell, _gen_tone(0.9, 368.0, 364.0, "tri", 0.12), 0.0)
	_sfx_streams["stregoicavar_bell"] = _make_wav(bell)

	# Seamless 4.0s procedural Shepard-Tone infinite dread stem (4 gliding octaves with raised-cosine spectral bell)
	var sh_dur := 4.0
	var sh_n := int(sh_dur * float(SAMPLE_RATE))
	var shep := PackedFloat32Array()
	shep.resize(sh_n)
	var ph := [0.0, 0.0, 0.0, 0.0]
	for i in range(sh_n):
		var u := float(i) / float(sh_n)
		var acc := 0.0
		for v in range(4):
			var oct_pos := fmod(u + float(v) * 0.25, 1.0)
			var freq := 55.0 * pow(2.0, oct_pos * 4.0)
			var bell_env := 0.5 - 0.5 * cos(oct_pos * TAU)
			ph[v] = float(ph[v]) + TAU * freq / float(SAMPLE_RATE)
			acc += sin(float(ph[v])) * bell_env * 0.075
		shep[i] = acc
	_sfx_streams["shepard_loop"] = _make_wav(shep, true)

	# Stregoicavar ritual frame-drum thump (ramps dynamically from 72 BPM to 144 BPM before midnight)
	var drum := _blank(0.28)
	_mix_into(drum, _gen_tone(0.24, 92.0, 48.0, "sine", 0.36), 0.0)
	_mix_into(drum, _gen_burst(0.04, 0.25, 0.16, 0.002, 2.5), 0.0)
	_sfx_streams["stregoicavar_drum"] = _make_wav(drum)

	# Dunwich Ibn-Ghazi mineral powder crystalline shimmer
	var shim := _blank(0.95)
	_mix_into(shim, _gen_tone(0.85, 2240.0, 2680.0, "sine", 0.14), 0.0)
	_mix_into(shim, _gen_tone(0.75, 3360.0, 3120.0, "tri", 0.10), 0.08)
	_mix_into(shim, _gen_burst(0.45, 0.65, 0.12, 0.04, 1.6), 0.02)
	_sfx_streams["ibn_ghazi_shimmer"] = _make_wav(shim)

	# Commoriom (Ch. VII) glacial sub-arctic harmonic resonance
	var glac := _blank(1.6)
	_mix_into(glac, _gen_tone(1.5, 110.0, 108.5, "sine", 0.18), 0.0)
	_mix_into(glac, _gen_tone(1.3, 440.0, 446.0, "tri", 0.09), 0.12)
	_sfx_streams["commoriom_resonance"] = _make_wav(glac)

	# Stregoicavar (Ch. VIII) thin maddening Carpathian flute overtones near midnight
	var flute := PackedFloat32Array()
	flute.resize(int(1.65 * SAMPLE_RATE))
	_mix_into(flute, _gen_tone(0.65, 659.0, 698.0, "sine", 0.11), 0.0)
	_mix_into(flute, _gen_tone(0.55, 784.0, 740.0, "tri", 0.08), 0.55)
	_mix_into(flute, _gen_tone(0.50, 988.0, 932.0, "sine", 0.06), 1.05)
	_sfx_streams["carpathian_flute"] = _make_wav(flute)

	# Low-battery Carbide Headlamp dry sputter hiss
	var sput := PackedFloat32Array()
	sput.resize(int(0.42 * SAMPLE_RATE))
	_mix_into(sput, _gen_filtered_noise(0.14, 0.35, 0.12, true), 0.0)
	_mix_into(sput, _gen_tone(0.08, 920.0, 480.0, "sine", 0.05), 0.04)
	_mix_into(sput, _gen_filtered_noise(0.18, 0.42, 0.09, true), 0.19)
	_sfx_streams["carbide_sputter"] = _make_wav(sput)


var last_strego_drum_msec: int = 0


func tick_expedition_ambience(dt: float, chapter: int, sanity: float, tide_level: float = 0.0, dunwich_dist: float = 99.0, midnight_timer: float = 120.0) -> String:
	if chapter == 0 or GameState.muted:
		_target_shepard_db = -80.0
		return ""
	# Shepard-Tone infinite dread fades in at Fractured/Awakened Insight (>= 50) or low Sanity (< 35)
	var dread := maxf(clampf((GameState.insight - 50.0) / 50.0, 0.0, 1.0), clampf((35.0 - sanity) / 35.0, 0.0, 1.0))
	_target_shepard_db = lerpf(-34.0, -14.0, dread) if dread > 0.02 else -80.0
	var played := ""
	# Stregoicavar (Ch. VIII) 72-to-144 BPM drum ramp as midnight approaches
	if chapter == 8 and midnight_timer > 0.0:
		var ramp := clampf(1.0 - (midnight_timer / 90.0), 0.0, 1.0)
		var bpm := lerpf(72.0, 144.0, ramp)
		_strego_drum_timer -= dt
		if _strego_drum_timer <= 0.0:
			_strego_drum_timer = 60.0 / bpm
			last_strego_drum_msec = Time.get_ticks_msec()
			play_sfx("stregoicavar_drum", lerpf(-18.0, -9.0, ramp), lerpf(0.95, 1.08, ramp))
			campus_cue_counts["stregoicavar_drum"] = int(campus_cue_counts.get("stregoicavar_drum", 0)) + 1
			played = "stregoicavar_drum"
	# Dynamic low-Sanity heartbeat (pulses faster as Sanity falls below 38)
	if sanity < 38.0:
		_heartbeat_timer -= dt
		if _heartbeat_timer <= 0.0:
			var panic := clampf((38.0 - sanity) / 38.0, 0.0, 1.0)
			_heartbeat_timer = lerpf(1.35, 0.52, panic)
			play_sfx("heartbeat_pulse", lerpf(-16.0, -5.0, panic), lerpf(0.95, 1.12, panic))
			campus_cue_counts["heartbeat_pulse"] = int(campus_cue_counts.get("heartbeat_pulse", 0)) + 1
			played = "heartbeat_pulse"
	else:
		_heartbeat_timer = minf(_heartbeat_timer, 0.8)

	# Chapter-specific ambient storytelling cues
	_exp_ambient_timer -= dt
	if _exp_ambient_timer <= 0.0:
		match chapter:
			5:
				# Innsmouth surf swells louder with the rising October spring tide
				var surf_db := lerpf(-22.0, -7.0, clampf(tide_level / 2.2, 0.0, 1.0))
				play_sfx("surf_swell", surf_db, randf_range(0.92, 1.06))
				campus_cue_counts["surf_swell"] = int(campus_cue_counts.get("surf_swell", 0)) + 1
				_exp_ambient_timer = 4.6
				played = "surf_swell"
			6:
				# Dunwich whippoorwills call in the valley — going dead silent when the Horror closes within 14m!
				if dunwich_dist > 14.0:
					play_sfx_at("whippoorwill", randf_range(-10.0, 10.0), -11.0, randf_range(0.96, 1.05))
					campus_cue_counts["whippoorwill"] = int(campus_cue_counts.get("whippoorwill", 0)) + 1
					played = "whippoorwill"
				_exp_ambient_timer = 5.2
			7:
				# Commoriom glacial sub-arctic harmonic resonance
				play_sfx("commoriom_resonance", -13.0, randf_range(0.96, 1.04))
				campus_cue_counts["commoriom_resonance"] = int(campus_cue_counts.get("commoriom_resonance", 0)) + 1
				_exp_ambient_timer = 6.2
				played = "commoriom_resonance"
			8:
				# Stregoicavar distant iron bell (< 45s) layered with thin Carpathian flutes (< 30s)
				if midnight_timer < 45.0:
					play_sfx("stregoicavar_bell", -10.0, 0.98)
					campus_cue_counts["stregoicavar_bell"] = int(campus_cue_counts.get("stregoicavar_bell", 0)) + 1
					played = "stregoicavar_bell"
					if midnight_timer < 30.0:
						play_sfx("carpathian_flute", -12.0, randf_range(0.96, 1.05))
						campus_cue_counts["carpathian_flute"] = int(campus_cue_counts.get("carpathian_flute", 0)) + 1
				_exp_ambient_timer = 6.5
			_:
				_exp_ambient_timer = 5.0
	return played

