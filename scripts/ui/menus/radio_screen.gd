class_name RadioScreen
extends RefCounted
## The shortwave radio receiver and its tunable bands.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _radio_overlay: ColorRect
var _radio_card: PanelContainer
var _radio_style: StyleBoxFlat
var _radio_head: Label
var _radio_close_btn: Button
var _radio_freq_lbl: Label
var _radio_meter: ProgressBar
var _radio_slider: HSlider
var _radio_readout: Label
var _radio_bands_lbl: Label
var _ghost_payoff_shown: Dictionary = {} # the ghost band just unlocked and its payoff line
var _tune_hold: float = 0.0 # how long left/right has been held on the dial
var _tune_carry: float = 0.0 # fraction of a dial step not yet applied
var _radio_base_strength: float = 5.0


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_radio() -> void:
	_radio_overlay = ColorRect.new()
	_radio_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radio_overlay.color = Color(0.02, 0.025, 0.03, 0.84)
	_radio_overlay.visible = false
	ui.add_child(_radio_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radio_overlay.add_child(center)

	_radio_card = PanelContainer.new()
	_radio_card.custom_minimum_size = Vector2(490, 320)
	_radio_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.10, 0.09, 0.08, 0.98))
	_radio_card.add_theme_stylebox_override("panel", _radio_style)
	center.add_child(_radio_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_radio_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_radio_head = Label.new()
	_radio_head.text = "REC-4 · SHORTWAVE TRANSCEIVER"
	_radio_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radio_head.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	top.add_child(_radio_head)
	_radio_close_btn = Button.new()
	_radio_close_btn.focus_mode = Control.FOCUS_NONE
	MenuStyle.style_button(_radio_close_btn)
	_radio_close_btn.pressed.connect(func(): toggle_radio(false))
	top.add_child(_radio_close_btn)

	_radio_freq_lbl = Label.new()
	_radio_freq_lbl.text = "92.4 kHz"
	_radio_freq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_freq_lbl.add_theme_font_size_override("font_size", 28)
	_radio_freq_lbl.add_theme_color_override("font_color", Color(0.97, 0.86, 0.65))
	vb.add_child(_radio_freq_lbl)

	_radio_meter = ProgressBar.new()
	_radio_meter.max_value = 100.0
	_radio_meter.show_percentage = false
	_radio_meter.custom_minimum_size = Vector2(0, 8)
	vb.add_child(_radio_meter)

	_radio_slider = HSlider.new()
	_radio_slider.min_value = 880.0
	_radio_slider.max_value = 1080.0
	_radio_slider.step = 2.0
	_radio_slider.value = 924.0
	_radio_slider.focus_mode = Control.FOCUS_NONE
	_radio_slider.value_changed.connect(func(_v: float): update_radio_signal())
	vb.add_child(_radio_slider)

	_radio_readout = Label.new()
	_radio_readout.custom_minimum_size = Vector2(0, 96)
	_radio_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_readout.add_theme_font_size_override("font_size", 12)
	vb.add_child(_radio_readout)

	_radio_bands_lbl = Label.new()
	_radio_bands_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_bands_lbl.add_theme_font_size_override("font_size", 11)
	_radio_bands_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	vb.add_child(_radio_bands_lbl)


func toggle_radio(force = null) -> void:
	if not GameState.started or GameState.ended:
		return
	var next: bool = (not GameState.radio_open) if force == null else bool(force)
	if next != GameState.radio_open:
		AudioEngine.play_sfx("brass")
		if next and ui.psychosis.get_psychosis_tier() >= 2:
			AudioEngine.play_sfx("pipe_beckon", -22.0, 0.90)
	GameState.radio_open = next
	_radio_overlay.visible = next
	if next:
		ui.journal.toggle_journal(false)
		ui.rubbing.close_mural_rubbing()
		ui.star_lock.close_star_lock()
		ui.puzzle.close_puzzle()
		ui.dialog.close_log()
		update_radio_signal()
	else:
		AudioEngine.set_radio_static(0.0)


func refresh_hints() -> void:
	if _radio_close_btn:
		_radio_close_btn.text = ui.focus.hint("CLOSE [ESC]", "CLOSE [B]")
	if GameState.radio_open:
		update_radio_signal()


func focus_root() -> Control:
	return _radio_overlay


func update(delta: float) -> void:
	if GameState.radio_open:
		drive_dial(Input.get_axis("move_left", "move_right"), delta)


## Turns the dial while left/right is held (A/D, arrows, D-pad or left stick):
## one notch at once, then slowly, then quickly, so a band can be both reached
## and landed on. `axis` runs from -1 (left) to 1 (right).
func drive_dial(axis: float, delta: float) -> void:
	if absf(axis) < 0.3:
		_tune_hold = 0.0
		_tune_carry = 0.0
		return
	var notches := 0
	if _tune_hold == 0.0:
		notches = 1 if axis > 0.0 else -1
	else:
		var per_sec := 4.0 if _tune_hold < 0.7 else 22.0
		_tune_carry += axis * per_sec * delta
		notches = int(_tune_carry)
		_tune_carry -= float(notches)
	_tune_hold += delta
	if notches != 0:
		_radio_slider.value = clampf(_radio_slider.value + float(notches) * _radio_slider.step, _radio_slider.min_value, _radio_slider.max_value)


func set_radio_frequency_khz(khz: float) -> void:
	if _radio_slider:
		_radio_slider.value = roundf(khz * 10.0)
		update_radio_signal()


func update_radio_signal() -> void:
	var f: float = _radio_slider.value / 10.0
	_radio_freq_lbl.text = "%.1f kHz" % f
	# Nearest band on the dial. Bands are at least RADIO_BAND_GAP apart, so only one can lock.
	var best := 999.0
	var best_band := ""
	for band in GameState.radio_freqs.keys():
		var d := absf(f - float(GameState.radio_freqs[band]))
		if d < best:
			best = d
			best_band = String(band)
	var locked_band := best_band if best <= 0.4 else ""
	if String(_ghost_payoff_shown.get("band", "")) != locked_band:
		_ghost_payoff_shown = {}
	var strength := clampf(100.0 - best * 22.0, 4.0, 100.0)
	_radio_base_strength = strength
	_radio_meter.value = strength

	if locked_band == "ship":
		var extra := ""
		if not bool(GameState.radio_used["ship"]) and GameState.started and GameState.radio_open:
			GameState.radio_used["ship"] = true
			GameState.sanity = minf(100.0, GameState.sanity + 16.0)
			GameState.battery = minf(100.0, GameState.battery + 25.0)
			GameState.echo = maxf(0.0, GameState.echo - 15.0)
			AudioEngine.play_sfx("flask")
			extra = "\n\n[CARRIER STEADIED: +16 Sanity · +25% Battery · -15 Echo]"
			GameState.add_journal_note("radio_ship", "note", "ARKHAM SHIP (%.1f kHz)" % float(GameState.radio_freqs["ship"]), "Radio Lock", "\"Hold steady, Dyer. Slide or crouch into darkened alcoves with your lamp off when it sweeps. Use blasting charges on glacial barriers and fractured masonry.\"")
			GameState.state_changed.emit()
		_radio_readout.text = "[ARKHAM SHIP · LOCKED]\n\"Dyer, crouch [S/SHIFT] in dark alcoves with your lamp off [L] to let it pass. Blast ice walls & cracked masonry with charges [C].\"%s" % extra
		_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		AudioEngine.set_radio_static(0.015)
	elif locked_band == "lake":
		var intel := ""
		if not bool(GameState.radio_used["lake"]) and GameState.started and GameState.radio_open:
			GameState.radio_used["lake"] = true
			var cache_line := ""
			if GameState.secret_walls.size() > 0:
				var swx: float = float(GameState.secret_walls[0]["x"])
				for z in GameState.zones:
					if swx >= float(z["x0"]) and swx < float(z["x1"]):
						cache_line = " Cracked masonry cache lies in %s." % z["label"]
						break
			var glyph_line := ""
			for i in range(3):
				if String(GameState.known_glyphs[i]) == "":
					GameState.known_glyphs[i] = GameState.gate_code[i]
					glyph_line = " Star Seal %s is [ %s ]." % [["I", "II", "III"][i], GameState.gate_code[i]]
					break
			intel = "\n\n[INTEL DECODED:%s%s]" % [cache_line, glyph_line]
			AudioEngine.play_sfx("beacon")
			GameState.add_journal_note("radio_lake", "mural", "LAKE'S RELAY (%.1f kHz)" % float(GameState.radio_freqs["lake"]), "Intel", "Lake's last frequency intercepted.%s%s" % [cache_line, glyph_line])
			GameState.state_changed.emit()
		elif bool(GameState.radio_used["lake"]):
			intel = "\n\n[LOGGED IN FIELD JOURNAL]"
		_radio_readout.text = "[LAKE'S LAST LOG · LOCKED]\n\"...use the Ice Pick [X] to sever tendrils! Decode murals before aligning the Five-Pointed Star Lock.\"%s" % intel
		_radio_readout.add_theme_color_override("font_color", Color(0.75, 0.82, 0.85))
		AudioEngine.set_radio_static(0.025)
	elif locked_band == "abyss":
		var dist_m := maxi(1, roundi(absf(GameState.shoggoth_x - GameState.player_x) * 4.0))
		var dir_lbl := "EAST (AHEAD)" if GameState.shoggoth_x >= GameState.player_x else "WEST (BEHIND)"
		_radio_readout.text = "[SUBTERRANEAN · TEKELI-LI]\n\"...the piping is inside the stone... IT HEARS YOU...\"\n\n[SONAR ECHO: SHOGGOTH ~%dM %s · +ECHO]" % [dist_m, dir_lbl]
		_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		AudioEngine.set_radio_static(0.06)
		if GameState.started and GameState.radio_open and GameState.sonar_ping_timer <= 0.2:
			GameState.radio_used["abyss"] = true
			GameState.sonar_ping_timer = 5.0 + GameState.sonar_bonus_sec
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 3.0)
			GameState.emit_echo(GameState.player_x, 10.0, 5.0)
			AudioEngine.play_sfx("sonar")
			AudioEngine.play_tekeli_li("mimic", 0.85, GameState.shoggoth_x - GameState.player_x)
	elif locked_band in GameState.GHOST_BANDS:
		_tune_ghost_band(locked_band, f)
	else:
		var static_msg := "[STATIC] Sweep 88.0–108.0 kHz %s and watch the signal bar to lock Arkham, Lake, the Abyss, or fainter ghost relays..." % ui.focus.hint("[A/D or drag]", "[D-Pad / Stick]")
		if ui.psychosis.get_psychosis_tier() >= 2:
			static_msg = "[STATIC] ...faint five-note breathing between the bands... Sweep the dial to lock a frequency."
		_radio_readout.text = static_msg
		_radio_readout.add_theme_color_override("font_color", Color(0.55, 0.46, 0.48) if ui.psychosis.get_psychosis_tier() >= 2 else Color(0.45, 0.52, 0.56))
		AudioEngine.set_radio_static(0.045)

	var s_txt := ("ARKHAM: %.1f" % float(GameState.radio_freqs["ship"])) if bool(GameState.radio_used["ship"]) else "ARKHAM: SCAN"
	var l_txt := ("LAKE: %.1f" % float(GameState.radio_freqs["lake"])) if bool(GameState.radio_used["lake"]) else "LAKE: SCAN"
	var a_txt := ("ABYSS: %.1f" % float(GameState.radio_freqs["abyss"])) if bool(GameState.radio_used["abyss"]) else "ABYSS: SCAN"
	_radio_readout.text = GameState.key_text(_radio_readout.text)
	_radio_bands_lbl.text = "%s  ·  %s  ·  %s  ·  GHOST BANDS: %d/%d" % [s_txt, l_txt, a_txt, GameState.ghost_bands_found(), GameState.GHOST_BANDS.size()]


# Ghost bands: faint relays from elsewhere in the Mythos. Each pays out once per
# run, the first time it is locked with the radio open; after that it only replays.
func _tune_ghost_band(band: String, f: float) -> void:
	var first_lock: bool = not bool(GameState.radio_used.get(band, false)) and GameState.started and GameState.radio_open
	if first_lock:
		GameState.radio_used[band] = true
	var head := ""
	var quote := ""
	var payoff := ""
	var col := MenuStyle.COL_CYAN
	var static_level := 0.03
	match band:
		"wilmarth":
			head = "[BRATTLEBORO RELAY · BUZZING VOICE]"
			quote = "...Tell Professor Dyer not to disturb the upper Yuggoth galleries. Our treaty with the Crinoid Ones still holds..."
			col = MenuStyle.COL_BRASS_HI
			static_level = 0.035
			if first_lock:
				GameState.upper_caches_marked = true
				GameState.insight = minf(100.0, GameState.insight + 15.0)
				GameState.sanity = maxf(1.0, GameState.sanity - 5.0)
				AudioEngine.play_sfx("migo_buzz")
				payoff = "YUGGOTH RELAY: Upper-Catwalk Caches Marked on Surveyor Strip · +15 Insight · -5 Sanity"
				GameState.add_journal_note("radio_wilmarth", "mural", "BRATTLEBORO BUZZING RELAY (%.1f kHz)" % f, "1930 Vermont", "A flat buzzing voice imitating Prof. Albert Wilmarth lets slip where caches were left on the elevated galleries.")
		"devils_reef":
			head = "[USCG CUTTER · DEVIL'S REEF TRENCH]"
			quote = "...depth charges dropped off Innsmouth... sonar tracks massive protoplasmic mass migrating SOUTH beneath the shelf..."
			static_level = 0.025
			if first_lock:
				GameState.sonar_bonus_sec = 3.5
				GameState.sonar_ping_timer = maxf(GameState.sonar_ping_timer, 8.5)
				GameState.insight = minf(100.0, GameState.insight + 10.0)
				AudioEngine.play_sfx("sonar")
				payoff = "DEVIL'S REEF HYDROPHONE: Shoggoth Sonar Duration +3.5s · +10 Insight"
				GameState.add_journal_note("radio_devils_reef", "note", "USCG DEVIL'S REEF (%.1f kHz)" % f, "Innsmouth", "Naval depth-charge hydrophones track marine protoplasm migrating south beneath the continental shelf.")
		"u29":
			head = "[KAISERLICHE MARINE · U-29 HYDROPHONE]"
			quote = "...Hier Klt. von Altberg-Ehrenstein... batteries dead since 1917, yet the carved dolphin temple burns below our keel..."
			if first_lock:
				# Pre-charges a beacon, but never the last one: lighting that is the player's choice to make.
				var unlit: Array = []
				for b in GameState.beacons:
					if not bool(b["lit"]):
						unlit.append(b)
				var pre_lit := unlit.size() >= 2
				if pre_lit:
					unlit[0]["lit"] = true
				else:
					GameState.flares = mini(5, GameState.flares + 1)
				GameState.insight = minf(100.0, GameState.insight + 14.0)
				AudioEngine.play_sfx("morse_ping")
				payoff = "U-29 CARRIER: %s · +14 Insight" % ("An Elder Beacon Pre-Charged!" if pre_lit else "+1 Flare")
				GameState.add_journal_note("radio_u29", "mural", "SUBMARINE U-29 · 1917 (%.1f kHz)" % f, "The Temple", "Klt. von Altberg-Ehrenstein's dead 1917 hydrophone still transmits from a glowing seafloor shrine.")
		"aurora":
			head = "[GEOMAGNETIC AURORA · CONDENSER STATIC]"
			quote = "...Look not to the camp stove, geologist—keep your carbide burning near the asymmetric iron box in the dark..."
			col = MenuStyle.COL_BRASS_HI
			static_level = 0.045
			if first_lock:
				GameState.battery = 100.0
				GameState.lamp_on = true
				GameState.emit_echo(GameState.player_x, 20.0, 8.5)
				AudioEngine.play_sfx("crookes_zap")
				payoff = "INDUCTIVE SURGE: Headlamp Battery Recharged to 100% · +20 Echo"
				GameState.add_journal_note("radio_aurora", "note", "GEOMAGNETIC CONDENSER (%.1f kHz)" % f, "Nyarlathotep", "High-voltage polar aurora current recharged your battery while whispering of an asymmetric iron box.")
		"yith_1935":
			var seal_3 := String(GameState.gate_code[2]) if GameState.gate_code.size() >= 3 else "?"
			head = "[TEMPORAL ANOMALY · JULY 1935 · YOUR OWN VOICE]"
			quote = "...Peaslee, these metal cases hold Antarctic maps! Wait—William?! Seal III is [ %s ]." % seal_3
			if first_lock:
				if GameState.gate_code.size() >= 3:
					GameState.known_glyphs[2] = seal_3
				GameState.insight = minf(100.0, GameState.insight + 18.0)
				GameState.sanity = maxf(1.0, GameState.sanity - 6.0)
				AudioEngine.play_sfx("beacon", -2.0, 0.84)
				payoff = "1935 TEMPORAL DRIFT: Inner Seal III is [ %s ] · +18 Insight · -6 Sanity" % seal_3
				GameState.add_journal_note("radio_yith_1935", "mural", "GREAT SANDY DESERT · 1935 (%.1f kHz)" % f, "Shadow Out of Time", "Your own voice four years older calling to Prof. Peaslee in Australia. Inner Seal III confirmed: [ %s ]." % seal_3)
	# Keep showing what the band gave for as long as it stays tuned, however often the dial refreshes
	if payoff != "":
		_ghost_payoff_shown = {"band": band, "text": payoff}
	var tail := ""
	if String(_ghost_payoff_shown.get("band", "")) == band:
		tail = "\n\n[%s]" % String(_ghost_payoff_shown["text"])
	elif bool(GameState.radio_used.get(band, false)):
		tail = "\n\n[LOGGED IN FIELD JOURNAL]"
	_radio_readout.text = "%s\n\"%s\"%s" % [head, quote, tail]
	_radio_readout.add_theme_color_override("font_color", col)
	AudioEngine.set_radio_static(static_level)
	if first_lock:
		GameState.state_changed.emit()
