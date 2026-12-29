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

# Dial feel. Held speed eases from TUNE_SLOW to TUNE_FAST between the two hold
# times, and is braked near a carrier so the needle catches on it.
const TUNE_SLOW := 4.0 # notches per second just after the first tap
const TUNE_FAST := 28.0 # notches per second at full sweep
const TUNE_RAMP_START := 0.20 # seconds held before the dial starts to speed up
const TUNE_RAMP_END := 0.90 # seconds held at which it reaches full sweep
const CATCH_STRENGTH := 65.0 # signal strength above which the carrier starts to brake the dial
const CATCH_MIN_SPEED := 0.40 # share of the sweep speed left at the very peak
const LOCK_DWELL_SEC := 0.45 # how long the needle must rest on a carrier before the band locks
## The three expedition bands, in the order of their tags under the scale.
const QUICK_BANDS: Array[String] = ["ship", "lake", "abyss"]
## What the sunless-sea band hears in the later chapters, in place of the Shoggoth.
const ABYSS_THREATS := {
	5: {"name": "DEEP ONE", "head": "INNSMOUTH HARBOUR · UNDERTOW", "quote": "...wet feet on the piling stairs... they count the lamps along the wharf... THEY HEAR YOU..."},
	6: {"name": "UNSEEN HORROR", "head": "SENTINEL HILL · WHIPPOORWILLS", "quote": "...the birds are keeping time with a breath as wide as a barn... IT HEARS YOU..."},
	7: {"name": "VOORMIS", "head": "COMMORIOM ICE · HOWLING", "quote": "...something shaggy paces you beyond the columns, patient as the glacier... IT HEARS YOU..."},
	8: {"name": "BLACK STONE ENTITY", "head": "STREGOICAVAR · MIDSUMMER DRUMS", "quote": "...the drum under the monolith has found your heartbeat... IT HEARS YOU..."},
}

var _last_chirp_ms: int = 0 # when the last heterodyne chirp was played
var _cycle_was_down: bool = false # band-cycle key edge detection
var _dwell_t: float = 0.0 # seconds the needle has rested since it last moved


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
	_radio_slider.value_changed.connect(func(_v: float):
		_dwell_t = 0.0 # a moving needle locks nothing: sweeping past a carrier is not tuning it
		update_radio_signal()
		_sweep_chirp())
	_radio_scale.add_child(_radio_slider)

	# Logged bands, as small tags under the scale.
	var tags := HBoxContainer.new()
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	vb.add_child(tags)
	var band_names := ["ARKHAM", "LAKE", "ABYSS", "GHOST BANDS"]
	for bi in range(band_names.size()):
		var tag := MenuStyle.pill(band_names[bi], MenuStyle.COL_BRASS_HI)
		tags.add_child(tag)
		_band_tags.append(tag)
		# The three expedition bands double as quick-tune buttons once logged
		if bi < QUICK_BANDS.size():
			tag.mouse_filter = Control.MOUSE_FILTER_STOP
			tag.gui_input.connect(_on_band_tag_input.bind(bi))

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
		if GameState.chapter != 0 and GameState.phantom_radio_freq > 0.0 and not GameState.fx_steady_instruments and _radio_slider:
			_radio_slider.value = clampf(roundf(GameState.phantom_radio_freq * 10.0), _radio_slider.min_value, _radio_slider.max_value)
		update_radio_signal()
		ApparatusKit.apply_responsive_scale(_radio_card)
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
	var consult_badge := " [X]" if ui.focus.using_controller else ""
	var dir_badge := " [Y]" if ui.focus.using_controller else ""
	_companion_consult_btn.text = "CALL %s%s" % [cname, consult_badge]
	var ready := GameState.can_trigger_companion_directive()
	_companion_directive_btn.disabled = not ready
	_companion_directive_btn.text = ("%s%s (1X/CH)" % [dname, dir_badge]) if ready else "%s [SPENT]" % dname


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
	_refresh_companion_controls()
	if _hint_box:
		var lr := "%s · %s" % [GameState.key_label("move_left"), GameState.key_label("move_right")]
		var ud := "%s · %s" % [GameState.key_label("jump"), GameState.key_label("sneak")]
		ApparatusKit.set_hints(_hint_box, [
			[ui.focus.hint(lr, "◀  ▶"), "Tune the dial", func(): _nudge_dial(-1), func(): _nudge_dial(1)],
			[ui.focus.hint("DRAG", "HOLD"), ui.focus.hint("Sweep the scale", "Sweep faster")],
			[ui.focus.hint(ud, "LB · RB"), "Logged bands", func(): cycle_logged_band(1), func(): cycle_logged_band(-1)],
		])
	if GameState.radio_open:
		update_radio_signal()


func focus_root() -> Control:
	return _radio_overlay


func update(delta: float) -> void:
	if GameState.radio_open:
		drive_dial(Input.get_axis("move_left", "move_right"), delta)
		_poll_band_cycle()
		# The needle at rest on a carrier: after a moment the band locks
		if _dwell_t < LOCK_DWELL_SEC:
			_dwell_t += delta
			if _dwell_t >= LOCK_DWELL_SEC and _radio_base_strength >= 91.0:
				update_radio_signal()


## Jump / Sneak (W / S, custom binds, arrows, or LB / RB) hop between logged bands.
func _poll_band_cycle() -> void:
	var dir := 0
	if ui.focus.using_controller:
		for pad in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER):
				dir = 1
			elif Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER):
				dir = -1
	else:
		if Input.is_action_pressed("jump") or Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_UP):
			dir = 1
		elif Input.is_action_pressed("sneak") or Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_DOWN):
			dir = -1
	if dir != 0 and not _cycle_was_down:
		cycle_logged_band(dir)
	_cycle_was_down = dir != 0


## The expedition bands logged so far, in dial order (lowest frequency first).
func logged_bands() -> Array[String]:
	var out: Array[String] = []
	if GameState.chapter == 0:
		return out
	for band in QUICK_BANDS:
		if bool(GameState.radio_used.get(band, false)):
			out.append(band)
	out.sort_custom(func(a, b): return float(GameState.radio_freqs[a]) < float(GameState.radio_freqs[b]))
	return out


## Snaps the dial straight to a band that is already in the log. Returns false
## (and leaves the dial alone) for a band not yet found by ear.
func quick_tune_band(band: String) -> bool:
	if not GameState.radio_open or not logged_bands().has(band):
		return false
	AudioEngine.play_sfx("radio_tune", -4.0)
	GameState.pulse_haptics(0.10, 0.06, 0.04)
	set_radio_frequency_khz(float(GameState.radio_freqs[band]))
	return true


## Steps to the next (dir > 0) or previous logged band from where the needle
## stands, wrapping round the dial. Returns the band tuned, or "" if none are logged.
func cycle_logged_band(dir: int) -> String:
	var bands := logged_bands()
	if bands.is_empty() or not GameState.radio_open:
		return ""
	var f: float = _radio_slider.value / 10.0
	var pick := ""
	if dir >= 0:
		for band in bands:
			if float(GameState.radio_freqs[band]) > f + 0.05:
				pick = band
				break
		if pick == "":
			pick = bands[0]
	else:
		for i in range(bands.size() - 1, -1, -1):
			if float(GameState.radio_freqs[bands[i]]) < f - 0.05:
				pick = bands[i]
				break
		if pick == "":
			pick = bands[bands.size() - 1]
	quick_tune_band(pick)
	return pick


func _on_band_tag_input(event: InputEvent, idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if quick_tune_band(QUICK_BANDS[idx]):
			(_band_tags[idx] as Control).accept_event()


## Notches per second for a dial held `hold` seconds at signal `strength`.
func dial_speed(hold: float, strength: float) -> float:
	var per_sec := lerpf(TUNE_SLOW, TUNE_FAST, smoothstep(TUNE_RAMP_START, TUNE_RAMP_END, hold))
	if strength > CATCH_STRENGTH:
		var near := (strength - CATCH_STRENGTH) / (100.0 - CATCH_STRENGTH)
		per_sec *= lerpf(1.0, CATCH_MIN_SPEED, near * near * near)
	return maxf(TUNE_SLOW * 0.75, per_sec)


## One notch left or right, for a click on the footer's key badge.
func _nudge_dial(notches: int) -> void:
	_radio_slider.value = clampf(_radio_slider.value + float(notches) * _radio_slider.step, _radio_slider.min_value, _radio_slider.max_value)


## Turns the dial while left/right is held (A/D, arrows, D-pad or left stick):
## one notch at once, then easing up to a full sweep, and braking as a carrier
## comes up, so a band can be both reached and landed on. `axis` runs from -1
## (left) to 1 (right).
func drive_dial(axis: float, delta: float) -> void:
	if absf(axis) < 0.3:
		_tune_hold = 0.0
		_tune_carry = 0.0
		return
	var notches := 0
	if _tune_hold == 0.0:
		notches = 1 if axis > 0.0 else -1
	else:
		_tune_carry += axis * dial_speed(_tune_hold, _radio_base_strength) * delta
		notches = int(_tune_carry)
		_tune_carry -= float(notches)
	_tune_hold += delta
	if notches != 0:
		_radio_slider.value = clampf(_radio_slider.value + float(notches) * _radio_slider.step, _radio_slider.min_value, _radio_slider.max_value)


## The heterodyne whistle of a carrier sliding past: quiet and high far off,
## louder and falling toward zero-beat as the needle closes on it.
func _sweep_chirp() -> void:
	if not GameState.radio_open or GameState.chapter == 0:
		return
	var prox := signal_proximity()
	if prox < 0.25 or _radio_base_strength >= 91.0:
		return
	var now := Time.get_ticks_msec()
	if now - _last_chirp_ms < 110:
		return
	_last_chirp_ms = now
	AudioEngine.play_sfx("radio_tune", lerpf(-26.0, -11.0, prox), lerpf(1.7, 0.72, prox))


## 0 (dead air) .. 1 (on a carrier): how close the needle is to the nearest band.
func signal_proximity() -> float:
	return clampf((_radio_base_strength - 4.0) / 96.0, 0.0, 1.0)


## Hiss between the bands thins out as a carrier comes up under it.
func static_level_for(prox: float) -> float:
	return lerpf(0.055, 0.018, clampf(prox, 0.0, 1.0))


func set_radio_frequency_khz(khz: float) -> void:
	if _radio_slider:
		_radio_slider.value = roundf(khz * 10.0)
		_dwell_t = LOCK_DWELL_SEC # set straight onto the frequency (quick-tune): no settling needed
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
	var on_carrier := best <= 0.4
	var locked_band := best_band if on_carrier and _dwell_t >= LOCK_DWELL_SEC else ""
	# Chapter 0: the field set is still crated in Arkham. No Antarctic band fires from the campus.
	if GameState.chapter == 0:
		_radio_base_strength = 4.0
		_radio_meter.value = 4.0
		_radio_readout.text = "[REC-4 · FIELD SET CRATED FOR THE VOYAGE]\nNo carrier reaches the portable set from Arkham. The cathedral shortwave on the Study sideboard is the one that takes the 1931 broadcasts and Lake's wire: tune that one before sailing."
		_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		AudioEngine.set_radio_static(0.03)
		for tag in _band_tags:
			(tag as Control).modulate.a = 0.35
			(tag as Control).mouse_default_cursor_shape = Control.CURSOR_ARROW
		_radio_scale.queue_redraw()
		return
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
			GameState.add_journal_note("radio_lake", "mural", "LAKE'S RELAY (%.1f kHz)" % float(GameState.radio_freqs["lake"]), "Intel", "Lake's last frequency intercepted.%s%s He also reads off the prism mark of his survey transit: worth having if you find the instrument." % [cache_line, glyph_line])
			GameState.state_changed.emit()
		elif bool(GameState.radio_used["lake"]):
			intel = "\n\n[LOGGED IN FIELD JOURNAL]"
		_radio_readout.text = "[LAKE'S LAST LOG · LOCKED]\n\"...use the Ice Pick [X] to sever tendrils! Decode murals before aligning the Five-Pointed Star Lock.\"%s" % intel
		_radio_readout.add_theme_color_override("font_color", Color(0.75, 0.82, 0.85))
		AudioEngine.set_radio_static(0.025)
	elif locked_band == "abyss":
		var threat := abyss_threat()
		var threat_x: float = float(threat["x"])
		var dist_m := maxi(1, roundi(absf(threat_x - GameState.player_x) * 4.0))
		var dir_lbl := "EAST (AHEAD)" if threat_x >= GameState.player_x else "WEST (BEHIND)"
		_radio_readout.text = "[%s]\n\"%s\"\n\n[SONAR ECHO: %s ~%dM %s · +ECHO]" % [String(threat["head"]), String(threat["quote"]), String(threat["name"]), dist_m, dir_lbl]
		_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		AudioEngine.set_radio_static(0.06)
		if GameState.started and GameState.radio_open and GameState.sonar_ping_timer <= 0.2:
			GameState.radio_used["abyss"] = true
			GameState.sonar_ping_timer = 5.0 + GameState.sonar_bonus_sec
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 3.0)
			GameState.emit_echo(GameState.player_x, 10.0, 5.0)
			AudioEngine.play_sfx("sonar")
			if not ABYSS_THREATS.has(GameState.chapter):
				AudioEngine.play_tekeli_li("mimic", 0.85, threat_x - GameState.player_x)
	elif locked_band in GameState.GHOST_BANDS:
		_tune_ghost_band(locked_band, f)
	else:
		var on_phantom := GameState.phantom_radio_freq > 0.0 and not GameState.fx_steady_instruments and absf(f - GameState.phantom_radio_freq) <= 0.45
		if GameState.phantom_radio_freq > 0.0 and absf(f - GameState.phantom_radio_freq) > 1.2:
			GameState.phantom_radio_freq = -1.0
			GameState.phantom_radio_text = ""
		if on_phantom and GameState.phantom_radio_text != "":
			_radio_readout.text = "[PHANTOM CARRIER · UNLOGGED FREQUENCY]\n%s\n\n(The needle was not here when you closed the set. Tune away to clear.)" % GameState.phantom_radio_text
			_radio_readout.add_theme_color_override("font_color", Color(0.92, 0.54, 0.50))
			AudioEngine.set_radio_static(0.028)
		else:
			var static_msg := "[STATIC] Nothing but hiss between the bands."
			if on_carrier:
				static_msg = "[CARRIER] A voice is coming up under the hiss. Hold the needle steady..."
			if ui.psychosis.get_psychosis_tier() >= 2:
				static_msg = "[STATIC] ...faint five-note breathing between the bands..."
			_radio_readout.text = static_msg
			_radio_readout.add_theme_color_override("font_color", Color(0.72, 0.56, 0.54) if ui.psychosis.get_psychosis_tier() >= 2 else MenuStyle.COL_VELLUM_DIM)
			AudioEngine.set_radio_static(static_level_for(signal_proximity()))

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
		# A logged expedition band is a button: say so with the pointer and a tooltip
		if i < QUICK_BANDS.size():
			tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if tag_lit[i] else Control.CURSOR_ARROW
			tag.tooltip_text = "Tune straight to this band" if tag_lit[i] else "Not yet found: sweep the dial"
	_radio_scale.queue_redraw()


## What the abyss band is tracking in this chapter: the Shoggoth in the Antarctic
## chapters, the chapter's own stalker from Innsmouth onward. Returns its name,
## the band's header and quote, and its position along the traverse.
func abyss_threat() -> Dictionary:
	var out := {"name": "SHOGGOTH", "head": "SUBTERRANEAN · TEKELI-LI", "quote": "...the piping is inside the stone... IT HEARS YOU...", "x": GameState.shoggoth_x}
	if ABYSS_THREATS.has(GameState.chapter):
		var t: Dictionary = ABYSS_THREATS[GameState.chapter]
		out["name"] = t["name"]
		out["head"] = t["head"]
		out["quote"] = t["quote"]
		# Where the chapter's stalker really stands, if it is abroad; the old bearing otherwise
		var mg := ui._main_game()
		if mg != null and mg.mythos != null and not mg.mythos.stalker.is_empty():
			out["x"] = float(mg.mythos.stalker.get("x", GameState.shoggoth_x))
	return out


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
				GameState.add_journal_note("radio_u29", "mural", "SUBMARINE U-29 · 1917 (%.1f kHz)" % f, "The Temple", "Klt. von Altberg-Ehrenstein's dead 1917 hydrophone still transmits from a glowing seafloor shrine. You log the quarter its carrier comes from, for whenever you find a hydrophone to turn on it.")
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
