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
var _radio_scale: Control # the hand-drawn tuning scale under the frequency window
var _hint_box: HBoxContainer # footer control hints
var _band_tags: Array = [] # the ARKHAM / LAKE / ABYSS / GHOST BANDS tags
var _companion_row: HBoxContainer
var _companion_consult_btn: Button
var _companion_directive_btn: Button

const SCALE_INSET := 8 # px kept clear at each end of the scale, matching the slider


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_radio() -> void:
	var case := ApparatusKit.build_case(ui, "REC-4 · SHORTWAVE TRANSCEIVER", "Sweep the dial; a rising signal bar means a carrier is near.")
	_radio_overlay = case["overlay"]
	_radio_card = case["card"]
	_radio_style = case["style"]
	_radio_head = case["head"]
	_radio_close_btn = case["back"]
	_radio_close_btn.pressed.connect(func(): toggle_radio(false))
	_hint_box = case["hints"]
	var body: VBoxContainer = case["body"]

	# The receiver face: frequency window, signal gauge, tuning scale, logged bands.
	var face := ApparatusKit.well()
	body.add_child(face)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 10)
	face.add_child(pad)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	pad.add_child(vb)

	_radio_freq_lbl = Label.new()
	_radio_freq_lbl.text = "92.4 kHz"
	_radio_freq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuStyle.style_label(_radio_freq_lbl, "display", MenuStyle.COL_VELLUM)
	_radio_freq_lbl.add_theme_font_size_override("font_size", MenuStyle.FS_TITLE_COMPACT)
	vb.add_child(_radio_freq_lbl)

	var sig_row := HBoxContainer.new()
	sig_row.add_theme_constant_override("separation", MenuStyle.GAP)
	vb.add_child(sig_row)
	sig_row.add_child(ApparatusKit.engraved("SIGNAL"))
	_radio_meter = ProgressBar.new()
	_radio_meter.max_value = 100.0
	_radio_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ApparatusKit.style_meter(_radio_meter)
	sig_row.add_child(_radio_meter)

	# Tuning scale: drawn by hand, with an invisible slider laid over it so the
	# mouse can still drag the needle.
	_radio_scale = Control.new()
	_radio_scale.custom_minimum_size = Vector2(0, 50)
	_radio_scale.draw.connect(_draw_scale)
	vb.add_child(_radio_scale)

	_radio_slider = HSlider.new()
	_radio_slider.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radio_slider.min_value = 880.0
	_radio_slider.max_value = 1080.0
	_radio_slider.step = 2.0
	_radio_slider.value = 924.0
	_radio_slider.focus_mode = Control.FOCUS_NONE
	_radio_slider.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	var blank_img := Image.create(SCALE_INSET * 2, SCALE_INSET * 2, false, Image.FORMAT_RGBA8)
	blank_img.fill(Color(0, 0, 0, 0))
	var blank := ImageTexture.create_from_image(blank_img)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled", "tick"]:
		_radio_slider.add_theme_icon_override(icon, blank)
	for box in ["slider", "grabber_area", "grabber_area_highlight"]:
		_radio_slider.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	_radio_slider.value_changed.connect(func(_v: float): update_radio_signal())
	_radio_scale.add_child(_radio_slider)

	# Logged bands, as small tags under the scale.
	var tags := HBoxContainer.new()
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	vb.add_child(tags)
	for band in ["ARKHAM", "LAKE", "ABYSS", "GHOST BANDS"]:
		var tag := MenuStyle.pill(band, MenuStyle.COL_BRASS_HI)
		tags.add_child(tag)
		_band_tags.append(tag)

	# v5.2: Companion Shortwave Relay (consult tactical callout + 1x/chapter active directive)
	_companion_row = HBoxContainer.new()
	_companion_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_companion_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	vb.add_child(_companion_row)

	_companion_consult_btn = Button.new()
	_companion_consult_btn.text = "CONSULT COMPANION"
	MenuStyle.style_button_subtle(_companion_consult_btn)
	_companion_consult_btn.pressed.connect(_on_consult_companion)
	_companion_row.add_child(_companion_consult_btn)

	_companion_directive_btn = Button.new()
	_companion_directive_btn.text = "FIELD DIRECTIVE (1X/CH)"
	MenuStyle.style_button_primary(_companion_directive_btn)
	_companion_directive_btn.pressed.connect(func(): trigger_companion_directive_from_radio())
	_companion_row.add_child(_companion_directive_btn)

	# What the headphones give: one readout under the receiver face.
	_radio_readout = case["status"]
	_radio_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_radio_readout.custom_minimum_size = Vector2(0, 88)

	# Kept for anything that still reads the one-line band summary; the tags show it.
	_radio_bands_lbl = Label.new()
	_radio_bands_lbl.visible = false
	body.add_child(_radio_bands_lbl)
	refresh_hints()


## Draws the tuning scale: a tick per kHz, numbers every 4 kHz, a marker for
## each band already logged, and the needle.
func _draw_scale() -> void:
	var w := _radio_scale.size.x
	var x0 := float(SCALE_INSET)
	var x1 := w - float(SCALE_INSET)
	var base_y := 20.0
	_radio_scale.draw_line(Vector2(x0, base_y), Vector2(x1, base_y), MenuStyle.COL_BRASS_DIM, 1.0)
	for k in range(21):
		var x := lerpf(x0, x1, float(k) / 20.0)
		var major := k % 4 == 0
		_radio_scale.draw_line(Vector2(x, base_y - (9.0 if major else 5.0)), Vector2(x, base_y), MenuStyle.COL_BRASS if major else MenuStyle.COL_BRASS_DIM, 1.5 if major else 1.0)
		if major:
			ApparatusKit.draw_text(_radio_scale, Vector2(x - 20.0, base_y + 18.0), str(88 + k), MenuStyle.FS_MICRO, MenuStyle.COL_VELLUM_DIM, 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	for band in GameState.radio_freqs.keys():
		if bool(GameState.radio_used.get(band, false)):
			var bx := lerpf(x0, x1, clampf((float(GameState.radio_freqs[band]) - 88.0) / 20.0, 0.0, 1.0))
			_radio_scale.draw_colored_polygon(PackedVector2Array([Vector2(bx, base_y + 2.0), Vector2(bx - 4.0, base_y + 8.0), Vector2(bx + 4.0, base_y + 8.0)]), ApparatusKit.COL_SIGNAL)
	var nx := lerpf(x0, x1, _radio_slider.get_as_ratio())
	var needle := ApparatusKit.COL_SIGNAL if _radio_base_strength >= 91.0 else MenuStyle.COL_VELLUM
	_radio_scale.draw_line(Vector2(nx, 2.0), Vector2(nx, base_y + 1.0), needle, 2.0)
	_radio_scale.draw_colored_polygon(PackedVector2Array([Vector2(nx - 5.0, 0.0), Vector2(nx + 5.0, 0.0), Vector2(nx, 7.0)]), needle)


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
		_refresh_companion_controls()
		update_radio_signal()
	else:
		AudioEngine.set_radio_static(0.0)


func _refresh_companion_controls() -> void:
	if not _companion_row:
		return
	var comp_id := GameState.equipped_companion
	var has_comp := comp_id != "none" and GameState.ScholarRPGScript.COMPANIONS.has(comp_id)
	_companion_row.visible = has_comp and GameState.chapter >= 1
	if not _companion_row.visible:
		return
	var comp: Dictionary = GameState.ScholarRPGScript.COMPANIONS[comp_id]
	var cname := String(comp.get("name", comp_id.to_upper()))
	var dname := String(comp.get("directive_name", "FIELD DIRECTIVE"))
	_companion_consult_btn.text = "CALL %s" % cname
	var ready := GameState.can_trigger_companion_directive()
	_companion_directive_btn.disabled = not ready
	_companion_directive_btn.text = "%s (1X/CH)" % dname if ready else "%s [SPENT]" % dname


func _on_consult_companion() -> void:
	var line := GameState.get_companion_field_callout(GameState.chapter)
	if line == "":
		return
	AudioEngine.play_sfx("radio_tune")
	_radio_readout.text = "%s\n\n[SHORTWAVE RELAY · CH. %d]" % [line, GameState.chapter]
	_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)


func trigger_companion_directive_from_radio() -> Dictionary:
	var res := GameState.trigger_companion_directive()
	if bool(res.get("ok", false)):
		var line := String(res.get("line", ""))
		var toast := String(res.get("toast", ""))
		_radio_readout.text = "%s\n\n[%s]" % [line, toast]
		_radio_readout.add_theme_color_override("font_color", ApparatusKit.COL_SIGNAL)
		_refresh_companion_controls()
	return res


func refresh_hints() -> void:
	if _radio_close_btn:
		_radio_close_btn.text = ui.focus.hint("CLOSE [ESC]", "CLOSE [B]")
	if _hint_box:
		ApparatusKit.set_hints(_hint_box, [
			[ui.focus.hint("A · D", "◀  ▶"), "Tune the dial", func(): _nudge_dial(-1), func(): _nudge_dial(1)],
			[ui.focus.hint("DRAG", "HOLD"), ui.focus.hint("Sweep the scale", "Sweep faster")],
		])
	if GameState.radio_open:
		update_radio_signal()


func focus_root() -> Control:
	return _radio_overlay


func update(delta: float) -> void:
	if GameState.radio_open:
		drive_dial(Input.get_axis("move_left", "move_right"), delta)


## One notch left or right, for a click on the footer's key badge.
func _nudge_dial(notches: int) -> void:
	_radio_slider.value = clampf(_radio_slider.value + float(notches) * _radio_slider.step, _radio_slider.min_value, _radio_slider.max_value)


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
		var static_msg := "[STATIC] Nothing but hiss between the bands."
		if ui.psychosis.get_psychosis_tier() >= 2:
			static_msg = "[STATIC] ...faint five-note breathing between the bands..."
		_radio_readout.text = static_msg
		_radio_readout.add_theme_color_override("font_color", Color(0.72, 0.56, 0.54) if ui.psychosis.get_psychosis_tier() >= 2 else MenuStyle.COL_VELLUM_DIM)
		AudioEngine.set_radio_static(0.045)

	var s_txt := ("ARKHAM: %.1f" % float(GameState.radio_freqs["ship"])) if bool(GameState.radio_used["ship"]) else "ARKHAM: SCAN"
	var l_txt := ("LAKE: %.1f" % float(GameState.radio_freqs["lake"])) if bool(GameState.radio_used["lake"]) else "LAKE: SCAN"
	var a_txt := ("ABYSS: %.1f" % float(GameState.radio_freqs["abyss"])) if bool(GameState.radio_used["abyss"]) else "ABYSS: SCAN"
	var g_txt := "GHOST BANDS: %d/%d" % [GameState.ghost_bands_found(), GameState.GHOST_BANDS.size()]
	_radio_readout.text = GameState.key_text(_radio_readout.text)
	_radio_bands_lbl.text = "%s  ·  %s  ·  %s  ·  %s" % [s_txt, l_txt, a_txt, g_txt]
	# Tags under the scale: dim until the band has been found, then lit with its frequency.
	var tag_txt := [s_txt, l_txt, a_txt, g_txt]
	var tag_lit := [bool(GameState.radio_used["ship"]), bool(GameState.radio_used["lake"]), bool(GameState.radio_used["abyss"]), GameState.ghost_bands_found() > 0]
	for i in range(_band_tags.size()):
		var tag: Control = _band_tags[i]
		(tag.get_node("Tag") as Label).text = String(tag_txt[i]).replace(": SCAN", " · —").replace(": ", " · ")
		tag.modulate.a = 1.0 if tag_lit[i] else 0.5
	_radio_scale.queue_redraw()


# Ghost bands: faint relays from elsewhere in the Mythos. Each pays out once per
# run, the first time it is locked with the radio open; after that it only replays.
func _tune_ghost_band(band: String, f: float) -> void:
	var first_lock: bool = not bool(GameState.radio_used.get(band, false)) and GameState.started and GameState.radio_open
	if first_lock:
		GameState.radio_used[band] = true
	var head := ""
	var quote := ""
	var payoff := ""
	var col := ApparatusKit.COL_SIGNAL
	var static_level := 0.03
	match band:
		"wilmarth":
			head = "[BRATTLEBORO RELAY · BUZZING VOICE]"
			quote = "...Tell Professor Dyer not to disturb the upper Yuggoth galleries. Our treaty with the Crinoid Ones still holds..."
			col = MenuStyle.COL_BRASS_HI
			static_level = 0.035
			if first_lock:
				GameState.upper_caches_marked = true
				GameState.insight = minf(100.0, GameState.insight + 5.0)
				GameState.sanity = maxf(1.0, GameState.sanity - 5.0)
				AudioEngine.play_sfx("migo_buzz")
				payoff = "YUGGOTH RELAY: Upper-Catwalk Caches Marked on Surveyor Strip · +5 Insight · -5 Sanity"
				GameState.add_journal_note("radio_wilmarth", "mural", "BRATTLEBORO BUZZING RELAY (%.1f kHz)" % f, "1930 Vermont", "A flat buzzing voice imitating Prof. Albert Wilmarth lets slip where caches were left on the elevated galleries.")
		"devils_reef":
			head = "[USCG CUTTER · DEVIL'S REEF TRENCH]"
			quote = "...depth charges dropped off Innsmouth... sonar tracks massive protoplasmic mass migrating SOUTH beneath the shelf..."
			static_level = 0.025
			if first_lock:
				GameState.sonar_bonus_sec = 3.5
				GameState.sonar_ping_timer = maxf(GameState.sonar_ping_timer, 8.5)
				GameState.insight = minf(100.0, GameState.insight + 5.0)
				AudioEngine.play_sfx("sonar")
				payoff = "DEVIL'S REEF HYDROPHONE: Shoggoth Sonar Duration +3.5s · +5 Insight"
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
				GameState.insight = minf(100.0, GameState.insight + 5.0)
				AudioEngine.play_sfx("morse_ping")
				payoff = "U-29 CARRIER: %s · +5 Insight" % ("An Elder Beacon Pre-Charged!" if pre_lit else "+1 Flare")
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
				GameState.insight = minf(100.0, GameState.insight + 5.0)
				GameState.sanity = maxf(1.0, GameState.sanity - 6.0)
				AudioEngine.play_sfx("beacon", -2.0, 0.84)
				payoff = "1935 TEMPORAL DRIFT: Inner Seal III is [ %s ] · +5 Insight · -6 Sanity" % seal_3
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
