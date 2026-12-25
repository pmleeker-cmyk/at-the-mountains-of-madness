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
	_radio_close_btn.text = "CLOSE [ESC]"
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
		ui.dialog.close_log()
		update_radio_signal()
	else:
		AudioEngine.set_radio_static(0.0)


func set_radio_frequency_khz(khz: float) -> void:
	if _radio_slider:
		_radio_slider.value = roundf(khz * 10.0)
		update_radio_signal()


func update_radio_signal() -> void:
	var f: float = _radio_slider.value / 10.0
	_radio_freq_lbl.text = "%.1f kHz" % f
	var d_s := absf(f - float(GameState.radio_freqs["ship"]))
	var d_l := absf(f - float(GameState.radio_freqs["lake"]))
	var d_a := absf(f - float(GameState.radio_freqs["abyss"]))
	var best := minf(d_s, minf(d_l, d_a))
	var strength := clampf(100.0 - best * 22.0, 4.0, 100.0)
	_radio_base_strength = strength
	_radio_meter.value = strength

	if d_s <= 0.4:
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
	elif d_l <= 0.4:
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
	elif d_a <= 0.4:
		var dist_m := maxi(1, roundi(absf(GameState.shoggoth_x - GameState.player_x) * 4.0))
		var dir_lbl := "EAST (AHEAD)" if GameState.shoggoth_x >= GameState.player_x else "WEST (BEHIND)"
		_radio_readout.text = "[SUBTERRANEAN · TEKELI-LI]\n\"...the piping is inside the stone... IT HEARS YOU...\"\n\n[SONAR ECHO: SHOGGOTH ~%dM %s · +ECHO]" % [dist_m, dir_lbl]
		_radio_readout.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		AudioEngine.set_radio_static(0.06)
		if GameState.started and GameState.radio_open and GameState.sonar_ping_timer <= 0.2:
			GameState.radio_used["abyss"] = true
			GameState.sonar_ping_timer = 5.0
			GameState.shoggoth_flash = maxf(GameState.shoggoth_flash, 3.0)
			GameState.emit_echo(GameState.player_x, 10.0, 5.0)
			AudioEngine.play_sfx("sonar")
			AudioEngine.play_tekeli_li("mimic", 0.85, GameState.shoggoth_x - GameState.player_x)
	else:
		var static_msg := "[STATIC] Watch the signal bar to lock onto Arkham, Lake, or subterranean frequencies..."
		if ui.psychosis.get_psychosis_tier() >= 2:
			static_msg = "[STATIC] ...faint five-note breathing between the bands... Sweep the dial to lock a frequency."
		_radio_readout.text = static_msg
		_radio_readout.add_theme_color_override("font_color", Color(0.55, 0.46, 0.48) if ui.psychosis.get_psychosis_tier() >= 2 else Color(0.45, 0.52, 0.56))
		AudioEngine.set_radio_static(0.045)

	var s_txt := ("ARKHAM: %.1f" % float(GameState.radio_freqs["ship"])) if bool(GameState.radio_used["ship"]) else "ARKHAM: SCAN"
	var l_txt := ("LAKE: %.1f" % float(GameState.radio_freqs["lake"])) if bool(GameState.radio_used["lake"]) else "LAKE: SCAN"
	var a_txt := ("ABYSS: %.1f" % float(GameState.radio_freqs["abyss"])) if bool(GameState.radio_used["abyss"]) else "ABYSS: SCAN"
	_radio_bands_lbl.text = "%s    ·    %s    ·    %s" % [s_txt, l_txt, a_txt]
