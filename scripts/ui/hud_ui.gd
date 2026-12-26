extends Control
class_name HudUI

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE := Color(0.79, 0.20, 0.15)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_OCHRE := Color(0.72, 0.52, 0.24)
const COL_CYAN := Color(0.61, 0.90, 0.93)
const COL_VIOLET := Color(0.80, 0.58, 1.0)
const COL_THERMITE := Color(0.68, 0.96, 1.0)

var _hud_root: Control
var _damage_rect: ColorRect
var _frost_rect: ColorRect
var _sanity_rect: ColorRect

var _vitals_box: VBoxContainer
var _heat_bar: ProgressBar
var _san_bar: ProgressBar
var _san_label: Label
var _echo_row: HBoxContainer
var _echo_bar: ProgressBar

var _zone_label: Label
var _lamp_btn: Button
var _radio_btn: Button
var _mute_btn: Button
var _journal_btn: Button

var _pack_label: Label
var _banner_label: Label
var _surveyor_strip: _SurveyorStrip
var _thought_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _danger_panel: PanelContainer
var _danger_label: Label
var _danger_style_hot: StyleBox
var _danger_style_calm: StyleBox
var _objective_label: Label
var actors: Actors3D # set by MainGame; the HUD reads rising tendrils and falling ice from it
var _float_root: Control
var _aim_overlay: _AimTrajectoryOverlay

var _toast_timer: float = 0.0
var _thought_timer: float = 0.0
var _hud_time: float = 0.0
var _float_items: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	set_gameplay_visible(false)

	GameState.toast_requested.connect(_on_toast)
	GameState.field_thought.connect(_on_field_thought)
	GameState.float_text_requested.connect(_on_float_text)
	GameState.input_device_changed.connect(refresh)


func _make_bar(fill_col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(92, 6)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.14)
	bar.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _make_panel_style(bg_col: Color, border_col: Color, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _build_hud() -> void:
	_frost_rect = ColorRect.new()
	_frost_rect.set_anchors_preset(PRESET_FULL_RECT)
	_frost_rect.color = Color(0.65, 0.85, 0.94, 0.0)
	_frost_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frost_rect)

	_sanity_rect = ColorRect.new()
	_sanity_rect.set_anchors_preset(PRESET_FULL_RECT)
	_sanity_rect.color = Color(0.28, 0.04, 0.04, 0.0)
	_sanity_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sanity_rect)

	_damage_rect = ColorRect.new()
	_damage_rect.set_anchors_preset(PRESET_FULL_RECT)
	_damage_rect.color = Color(0.80, 0.18, 0.14, 0.0)
	_damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_rect)

	_float_root = Control.new()
	_float_root.set_anchors_preset(PRESET_FULL_RECT)
	_float_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_root)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	_aim_overlay = _AimTrajectoryOverlay.new()
	_aim_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_aim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_aim_overlay)

	# Top-left vitals
	_vitals_box = VBoxContainer.new()
	_vitals_box.position = Vector2(22, 18)
	_vitals_box.add_theme_constant_override("separation", 6)
	_hud_root.add_child(_vitals_box)
	var vitals := _vitals_box

	var ink_out := Color(0.02, 0.03, 0.04, 0.94)
	for spec in [["HEAT", COL_OCHRE], ["SAN", COL_SNOW], ["ECHO", COL_FLARE_HI]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.text = spec[0]
		lbl.custom_minimum_size = Vector2(44, 0)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", COL_FLARE_HI if spec[0] == "ECHO" else Color(0.88, 0.84, 0.74, 0.94))
		lbl.add_theme_color_override("font_outline_color", ink_out)
		lbl.add_theme_constant_override("outline_size", 3)
		var bar := _make_bar(spec[1])
		row.add_child(lbl)
		row.add_child(bar)
		vitals.add_child(row)
		if spec[0] == "HEAT":
			_heat_bar = bar
		elif spec[0] == "SAN":
			_san_bar = bar
			_san_label = lbl
		else:
			_echo_row = row
			_echo_bar = bar
			_echo_row.visible = false

	# Top-right zone & micro actions
	var right_box := VBoxContainer.new()
	right_box.anchor_left = 1.0
	right_box.anchor_right = 1.0
	right_box.offset_left = -310
	right_box.offset_right = -22
	right_box.offset_top = 18
	right_box.offset_bottom = 86
	right_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_hud_root.add_child(right_box)

	_zone_label = Label.new()
	_zone_label.text = "LAKE'S CAMP"
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zone_label.add_theme_font_size_override("font_size", 13)
	_zone_label.add_theme_color_override("font_color", COL_SNOW)
	_zone_label.add_theme_color_override("font_outline_color", ink_out)
	_zone_label.add_theme_constant_override("outline_size", 3)
	right_box.add_child(_zone_label)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	right_box.add_child(actions)

	_lamp_btn = Button.new()
	_lamp_btn.focus_mode = Control.FOCUS_NONE
	_lamp_btn.text = "LAMP [L]"
	_lamp_btn.flat = true
	_lamp_btn.add_theme_font_size_override("font_size", 11)
	_lamp_btn.add_theme_color_override("font_outline_color", ink_out)
	_lamp_btn.add_theme_constant_override("outline_size", 3)
	_lamp_btn.pressed.connect(func():
		if GameState.is_menu_paused() or GameState.ended:
			return
		GameState.lamp_on = (not GameState.lamp_on) and GameState.battery > 0.0
		AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
		refresh()
	)
	actions.add_child(_lamp_btn)

	_radio_btn = Button.new()
	_radio_btn.focus_mode = Control.FOCUS_NONE
	_radio_btn.text = "RADIO [R]"
	_radio_btn.flat = true
	_radio_btn.add_theme_font_size_override("font_size", 11)
	_radio_btn.add_theme_color_override("font_outline_color", ink_out)
	_radio_btn.add_theme_constant_override("outline_size", 3)
	_radio_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.radio.toggle_radio()
	)
	actions.add_child(_radio_btn)

	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.text = "AUDIO"
	_mute_btn.flat = true
	_mute_btn.add_theme_font_size_override("font_size", 11)
	_mute_btn.add_theme_color_override("font_outline_color", ink_out)
	_mute_btn.add_theme_constant_override("outline_size", 3)
	_mute_btn.pressed.connect(func():
		GameState.muted = not GameState.muted
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		refresh()
	)
	actions.add_child(_mute_btn)

	# Top-center banner (climax / stealth / weather / windup / Chapter II)
	_banner_label = Label.new()
	_banner_label.anchor_left = 0.2
	_banner_label.anchor_right = 0.8
	_banner_label.offset_top = 14
	_banner_label.offset_bottom = 36
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 12)
	_banner_label.add_theme_color_override("font_outline_color", ink_out)
	_banner_label.add_theme_constant_override("outline_size", 3)
	_hud_root.add_child(_banner_label)

	# 1931 Brass Surveyor's Bearing Strip (diegetic expedition traverse & sonar strip)
	_surveyor_strip = _SurveyorStrip.new()
	_surveyor_strip.anchor_left = 0.28
	_surveyor_strip.anchor_right = 0.72
	_surveyor_strip.offset_top = 38
	_surveyor_strip.offset_bottom = 58
	_surveyor_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_surveyor_strip)

	# What to do next, always on screen, under the strip whose gold pointer shows where
	_objective_label = Label.new()
	_objective_label.anchor_left = 0.2
	_objective_label.anchor_right = 0.8
	_objective_label.offset_top = 60
	_objective_label.offset_bottom = 80
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.add_theme_font_size_override("font_size", 13)
	_objective_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
	_objective_label.add_theme_color_override("font_outline_color", ink_out)
	_objective_label.add_theme_constant_override("outline_size", 4)
	_hud_root.add_child(_objective_label)

	# Toast notification (below the goal line)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.22
	_toast_panel.anchor_right = 0.78
	_toast_panel.offset_top = 86
	_toast_panel.offset_bottom = 118
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.08, 0.07, 0.94), Color(0.72, 0.58, 0.34, 0.65)))
	_toast_panel.visible = false
	_hud_root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", COL_SNOW)
	_toast_panel.add_child(_toast_label)

	# Bottom-left pocket strip
	_pack_label = Label.new()
	_pack_label.anchor_top = 1.0
	_pack_label.anchor_bottom = 1.0
	_pack_label.offset_left = 22
	_pack_label.offset_right = 1030
	_pack_label.offset_top = -36
	_pack_label.offset_bottom = -14
	_pack_label.add_theme_font_size_override("font_size", 12)
	_pack_label.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82, 0.96))
	_pack_label.add_theme_color_override("font_outline_color", ink_out)
	_pack_label.add_theme_constant_override("outline_size", 3)
	_hud_root.add_child(_pack_label)

	# Bottom-right journal hint
	_journal_btn = Button.new()
	_journal_btn.focus_mode = Control.FOCUS_NONE
	_journal_btn.text = "[TAB] JOURNAL & NOTES"
	_journal_btn.flat = true
	_journal_btn.anchor_left = 1.0
	_journal_btn.anchor_right = 1.0
	_journal_btn.anchor_top = 1.0
	_journal_btn.anchor_bottom = 1.0
	_journal_btn.offset_left = -230
	_journal_btn.offset_right = -20
	_journal_btn.offset_top = -38
	_journal_btn.offset_bottom = -12
	_journal_btn.add_theme_font_size_override("font_size", 11)
	_journal_btn.add_theme_color_override("font_color", Color(0.90, 0.85, 0.76, 0.88))
	_journal_btn.add_theme_color_override("font_outline_color", ink_out)
	_journal_btn.add_theme_constant_override("outline_size", 3)
	_journal_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.journal.toggle_journal()
	)
	_hud_root.add_child(_journal_btn)

	# Solo Dyer field observation subtitle
	_thought_label = Label.new()
	_thought_label.anchor_left = 0.15
	_thought_label.anchor_right = 0.85
	_thought_label.anchor_top = 1.0
	_thought_label.anchor_bottom = 1.0
	_thought_label.offset_top = -66
	_thought_label.offset_bottom = -42
	_thought_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thought_label.add_theme_font_size_override("font_size", 13)
	_thought_label.add_theme_color_override("font_color", COL_SNOW)
	_thought_label.add_theme_color_override("font_outline_color", ink_out)
	_thought_label.add_theme_constant_override("outline_size", 3)
	_thought_label.visible = false
	_hud_root.add_child(_thought_label)

	# World-projected interaction prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.86), Color(0.72, 0.58, 0.34, 0.72)))
	_prompt_panel.visible = false
	_hud_root.add_child(_prompt_panel)
	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", 12)
	_prompt_label.add_theme_color_override("font_color", COL_SNOW)
	_prompt_panel.add_child(_prompt_label)

	# World-projected danger warning (red: never used for anything helpful)
	_danger_panel = PanelContainer.new()
	_danger_style_hot = _make_panel_style(Color(0.16, 0.04, 0.03, 0.90), COL_FLARE_HI)
	_danger_style_calm = _make_panel_style(Color(0.08, 0.07, 0.06, 0.86), Color(0.72, 0.58, 0.34, 0.72))
	_danger_panel.add_theme_stylebox_override("panel", _danger_style_hot)
	_danger_panel.visible = false
	_hud_root.add_child(_danger_panel)
	_danger_label = Label.new()
	_danger_label.add_theme_font_size_override("font_size", 12)
	_danger_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.80))
	_danger_panel.add_child(_danger_label)


func set_gameplay_visible(vis: bool) -> void:
	if _hud_root:
		_hud_root.visible = vis
	if not vis:
		for it in _float_items:
			var lbl: Label = it["label"]
			if is_instance_valid(lbl):
				lbl.queue_free()
		_float_items.clear()


func refresh() -> void:
	if not _heat_bar:
		return
	var in_study := GameState.chapter == 0
	if _vitals_box:
		_vitals_box.visible = not in_study
	_heat_bar.value = GameState.heat
	_san_bar.value = GameState.sanity
	_echo_bar.value = GameState.echo
	_echo_row.visible = (not in_study) and GameState.echo >= 5.0

	var z := GameState.get_current_zone()
	_zone_label.text = String(z.get("label", "LAKE'S CAMP"))
	_lamp_btn.visible = not in_study
	_lamp_btn.text = GameState.key_text("LAMP [L]" if (GameState.lamp_on and GameState.battery > 0.0) else "LAMP OFF [L]")
	_radio_btn.text = GameState.key_text("RADIO [R]")
	_mute_btn.text = "MUTED" if GameState.muted else "AUDIO"

	var flare_dots := ""
	for i in range(5):
		flare_dots += "●" if i < GameState.flares else "○"
	var lit_b := 0
	for b in GameState.beacons:
		if b["lit"]:
			lit_b += 1
	var att_p := 0
	for p in GameState.survey_pylons:
		if bool(p["attuned"]):
			att_p += 1
	var obj := "MURALS %d/3" % GameState.murals_decoded.size()
	if in_study:
		var ready_n := GameState.get_ready_letters().size()
		var mail_suffix := ("  ·  ✉ %d MAIL READY" % ready_n) if ready_n > 0 else ""
		obj = "%s  ·  MISKATONIC UNIVERSITY%s" % [GameState.get_campus_date_label(), mail_suffix]
	elif GameState.chapter == 8:
		obj = "THE BLACK STONE · STREGOICAVAR · MIDNIGHT %ds" % ceili(GameState.stregoicavar_midnight_timer)
	elif GameState.chapter == 7:
		obj = "EIBON THRESHOLD · COMMORIOM"
	elif GameState.chapter == 6:
		obj = GameState.dunwich_hud_status
	elif GameState.chapter == 5:
		obj = GameState.innsmouth_hud_status
	elif GameState.chapter == 4:
		obj = "WARDS %d/3" % lit_b
	elif GameState.chapter == 3:
		obj = "PYLONS %d/3" % att_p
	elif GameState.chapter == 2:
		obj = "BEACONS %d/3" % lit_b

	if in_study:
		_pack_label.text = obj
	else:
		var parts: Array[String] = ["FLARES %s" % flare_dots]
		if GameState.thermite_flares > 0:
			parts.append("THERMITE %d" % GameState.thermite_flares)
		parts.append("LAMP %d%%" % roundi(GameState.battery))
		parts.append("CAM [V] %d" % GameState.flashbulbs)
		parts.append(obj)
		if GameState.has_pickaxe:
			parts.append("TEMPERED PICK" if GameState.pick_tempered else "ICE PICK")
		if GameState.flasks > 0:
			parts.append("FLASK [Q] %d" % GameState.flasks)
		if GameState.charges > 0:
			parts.append("CHARGE [C] %d" % GameState.charges)
		_pack_label.text = GameState.key_text("  ·  ".join(parts))

	if GameState.aim_active:
		var is_therm_aim := GameState.aim_kind == "flare" and GameState.thermite_flares > 0
		var tool_lbl := "THERMITE FLARE [F]" if is_therm_aim else ("CRIMSON FLARE [F]" if GameState.aim_kind == "flare" else "BLASTING CHARGE [C]")
		_banner_label.text = "AIMING %s · STEER [MOUSE / W·A·S·D / R-STICK] · RELEASE TO THROW" % tool_lbl
		_banner_label.add_theme_color_override("font_color", COL_THERMITE if is_therm_aim else (COL_FLARE_HI if GameState.aim_kind == "flare" else COL_BRASS_HI))
	elif GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0:
		_banner_label.text = "SHOGGOTH LASHING CATWALK · DASH [SPACE], DROP [S+SPACE], FLASH [V], OR PICK [X]!"
		_banner_label.add_theme_color_override("font_color", COL_FLARE_HI)
	elif GameState.shoggoth_windup > 0.0:
		_banner_label.text = "SHOGGOTH COILING · DASH [SPACE], FLASH [V], OR FLARE [F]!"
		_banner_label.add_theme_color_override("font_color", COL_FLARE_HI)
	elif GameState.escape_active and GameState.escape_mode == "seal":
		var dist := maxi(0, roundi(GameState.player_x - GameState.stove_x))
		_banner_label.text = "COLLAPSE IN PROGRESS · FLEE TO LAKE'S CAMP (%dM)" % dist
		_banner_label.add_theme_color_override("font_color", COL_FLARE_HI)
	elif GameState.escape_active and GameState.escape_mode == "open":
		if not GameState.gate_opened:
			_banner_label.text = "GATE UNSEALING · HOLD THE THRESHOLD (%.1fS)" % maxf(0.0, GameState.gate_open_timer)
			_banner_label.add_theme_color_override("font_color", COL_FLARE_HI)
		else:
			_banner_label.text = "THE FIVE-POINTED GATE IS OPEN · STEP BEYOND"
			_banner_label.add_theme_color_override("font_color", COL_CYAN)
	elif GameState.gust_state == "active":
		_banner_label.text = "KATABATIC WHITEOUT · SHELTERED" if GameState.sheltered_wind else "KATABATIC WHITEOUT · SLIDE/CROUCH [S/SHIFT] OR SEEK CAIRN!"
		_banner_label.add_theme_color_override("font_color", COL_CYAN if GameState.sheltered_wind else COL_FLARE_HI)
	elif GameState.gust_state == "warn":
		_banner_label.text = "KATABATIC GALE RISING · TAKE COVER"
		_banner_label.add_theme_color_override("font_color", COL_OCHRE)
	elif GameState.in_low_tunnel:
		_banner_label.text = "CONCEALED IN LOW ARCH CULVERT"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	elif GameState.hidden_full:
		_banner_label.text = "HIDDEN IN SHADOW"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	elif GameState.hidden:
		_banner_label.text = "KILL HEADLAMP [L] TO HIDE"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	elif GameState.depth_cover_active:
		_banner_label.text = "DEPTH COVER (-35% ECHO)"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.84, 0.88))
	elif GameState.chapter == 0 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "MISKATONIC CAMPUS · ARKHAM, OCTOBER 1931"
		_banner_label.add_theme_color_override("font_color", COL_BRASS_HI)
	elif GameState.chapter == 4 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER IV · MISKATONIC CAMPUS WARDS (%d / 3)" % lit_b
		_banner_label.add_theme_color_override("font_color", COL_BRASS_HI)
	elif GameState.chapter == 3 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER III · ATTUNE ASTRAL PYLONS (%d / 3)" % att_p
		_banner_label.add_theme_color_override("font_color", COL_VIOLET)
	elif GameState.chapter == 2 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER II · IGNITE ELDER BEACONS (%d / 3)" % lit_b
		_banner_label.add_theme_color_override("font_color", COL_CYAN)
	else:
		_banner_label.text = ""
	_banner_label.text = GameState.key_text(_banner_label.text)
	if _surveyor_strip:
		_surveyor_strip.queue_redraw()


static func simulate_ballistic_arc(kind: String, vx: float, vy: float, steps: int = 26, step_dt: float = 0.05) -> Dictionary:
	var dir_sign := 1.0 if vx >= 0.0 else -1.0
	if absf(vx) < 0.01:
		dir_sign = float(GameState.player_dir)
	var start_x := clampf(GameState.player_x + dir_sign * (0.50 if kind == "flare" else 0.55), 1.2, maxf(2.0, GameState.world_len - 1.2))
	var start_y := GameState.player_y + (1.35 if kind == "flare" else 1.25)
	var pts := PackedVector2Array()
	pts.append(Vector2(start_x, start_y))
	var x := start_x
	var y := start_y
	var cur_vy := vy
	var hit_plat := ""
	for _s in range(steps):
		var prev_y := y
		x = clampf(x + vx * step_dt, 1.2, maxf(2.0, GameState.world_len - 1.2))
		y += cur_vy * step_dt
		cur_vy -= 16.0 * step_dt
		if cur_vy <= 0.0:
			for plat in GameState.platforms:
				var py: float = float(plat["y"])
				var surf_y := py + 0.14
				if x >= float(plat["x0"]) - 0.12 and x <= float(plat["x1"]) + 0.12 and prev_y >= py - 0.04 and y <= surf_y:
					y = surf_y
					hit_plat = String(plat.get("id", "platform"))
					break
		if hit_plat != "":
			pts.append(Vector2(x, y))
			break
		if y <= 0.14:
			y = 0.14
			pts.append(Vector2(x, y))
			break
		pts.append(Vector2(x, y))
	return {
		"points": pts,
		"land_x": x,
		"land_y": y,
		"hit_platform": hit_plat,
	}


func update_dynamic(dt: float, cam: Camera3D) -> void:
	_hud_time += dt
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _thought_timer > 0.0:
		_thought_timer -= dt
		_thought_label.visible = _thought_timer > 0.0 and not GameState.is_menu_paused() and not GameState.ended

	_damage_rect.color.a = clampf(GameState.hit_flash * 0.65, 0.0, 0.45)
	_frost_rect.color.a = clampf((64.0 - GameState.heat) / 140.0 + GameState.gust_intensity * 0.14, 0.0, 0.34)
	if _sanity_rect:
		if GameState.sanity < 45.0:
			var strain := clampf((45.0 - GameState.sanity) / 45.0, 0.0, 1.0)
			var pulse := 0.55 + 0.45 * sin(_hud_time * (2.4 + strain * 2.2))
			_sanity_rect.color.a = strain * 0.16 * pulse
		else:
			_sanity_rect.color.a = 0.0
	if _san_label:
		var slip := GameState.sanity < 35.0 and fmod(_hud_time, 6.4) > 6.18
		_san_label.text = ("CRACK" if GameState.sanity < 20.0 else "MIND") if slip else "SAN"
		_san_label.add_theme_color_override("font_color", COL_FLARE_HI if (slip or GameState.sanity < 25.0) else Color(0.84, 0.79, 0.68, 0.85))
	if _journal_btn:
		if GameState.sanity < 20.0:
			_journal_btn.text = GameState.key_text("[TAB] JOURNAL · IT KNOWS")
			_journal_btn.add_theme_color_override("font_color", Color(0.90, 0.52, 0.46, 0.82))
		else:
			_journal_btn.text = GameState.key_text("[TAB] JOURNAL & NOTES")
			_journal_btn.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.68))
	if _surveyor_strip:
		_surveyor_strip.pulse_time = _hud_time
		_surveyor_strip.queue_redraw()
	if _aim_overlay:
		_aim_overlay.cam = cam
		_aim_overlay.pulse_time = _hud_time
		_aim_overlay.queue_redraw()

	# Update floating 3D->2D world texts
	for i in range(_float_items.size() - 1, -1, -1):
		var it := _float_items[i]
		it["life"] = float(it["life"]) - dt
		it["wy"] = float(it["wy"]) + 0.55 * dt
		var lbl: Label = it["label"]
		if float(it["life"]) <= 0.0:
			lbl.queue_free()
			_float_items.remove_at(i)
		elif cam:
			var p2 := cam.unproject_position(Vector3(float(it["wx"]), float(it["wy"]), 0.2))
			lbl.position = p2 - lbl.size * 0.5
			lbl.modulate.a = clampf(float(it["life"]) * 1.4, 0.0, 1.0)

	_update_objective()
	_update_danger_tag(cam)

	# Diegetic interaction prompt projected over the nearest 3D object
	if not GameState.started or GameState.is_menu_paused() or GameState.ended or not cam or GameState.aim_active:
		_prompt_panel.visible = false
		return

	var p_text := ""
	var p_wx := GameState.player_x
	var p_wy := GameState.player_y + 2.35
	var h := GameState.get_nearest_hotspot(2.9)
	if not h.is_empty() and not (h["id"] == "gate" and GameState.escape_active):
		p_text = "[E] %s" % h["label"]
		p_wx = float(h["x"])
		p_wy = float(h.get("y", 0.0)) + 1.85
	else:
		var near_iw := false
		for iw in GameState.ice_walls:
			if absf(float(iw["x"]) - GameState.player_x) < 2.8 and GameState.player_y < 1.5:
				p_text = "[C] Blast Ice Wall · [X] Chip" if GameState.charges > 0 else "[X] Chip Ice Wall"
				p_wx = float(iw["x"])
				p_wy = 2.35
				near_iw = true
				break
		if not near_iw and GameState.player_y < 0.5 and not GameState.in_low_tunnel:
			for tun in GameState.low_tunnels:
				var tx0: float = float(tun["x0"])
				var tx1: float = float(tun["x1"])
				if absf(GameState.player_x - tx0) < 1.65 or absf(GameState.player_x - tx1) < 1.65:
					p_text = "[S / SHIFT] Crouch-Slide Under Arch"
					p_wx = (tx0 + tx1) * 0.5
					p_wy = 1.65
					near_iw = true
					break
		if not near_iw and GameState.has_pickaxe and GameState.player_grounded and GameState.player_y < 0.4:
			var mantle_hint_r := 1.65 if GameState.pick_tempered else 1.35
			for plat in GameState.platforms:
				var py: float = float(plat["y"])
				if py < 1.85:
					continue
				var lx0: float = float(plat["x0"])
				var lx1: float = float(plat["x1"])
				if absf(GameState.player_x - lx0) < mantle_hint_r:
					p_text = "[W] Jump + Ice-Pick Mantle"
					p_wx = lx0
					p_wy = py + 0.55
					near_iw = true
					break
				elif absf(GameState.player_x - lx1) < mantle_hint_r:
					p_text = "[W] Jump + Ice-Pick Mantle"
					p_wx = lx1
					p_wy = py + 0.55
					near_iw = true
					break
		if not near_iw and not GameState.hidden and not GameState.escape_active and GameState.player_y < 0.4:
			for a in GameState.alcoves:
				if absf(float(a["x"]) - GameState.player_x) < 1.65:
					p_text = "[S/SHIFT + L] Hide in Shadow"
					p_wx = float(a["x"])
					p_wy = 2.35
					break

	if p_text == "":
		_prompt_panel.visible = false
	else:
		_prompt_label.text = GameState.key_text(p_text)
		_prompt_panel.visible = true
		var screen_pos := cam.unproject_position(Vector3(p_wx, p_wy, 0.0))
		_prompt_panel.position = Vector2(
			clampf(screen_pos.x - _prompt_panel.size.x * 0.5, 16.0, get_viewport_rect().size.x - _prompt_panel.size.x - 16.0),
			clampf(screen_pos.y - 36.0, 124.0, get_viewport_rect().size.y - 100.0)
		)
	_keep_tags_apart()


## The goal line under the vitals: what to do, which way, and how far.
func _update_objective() -> void:
	var obj := GameState.current_objective()
	if obj.is_empty():
		_objective_label.text = ""
		return
	var text := "GOAL  ·  " + String(obj["text"])
	var ox := float(obj.get("x", -1.0))
	if ox >= 0.0:
		var gap := ox - GameState.player_x
		if absf(gap) < 2.5:
			text += "  ·  HERE"
		else:
			text += "  ·  %d M %s" % [roundi(absf(gap)), "▶" if gap > 0.0 else "◀"]
	_objective_label.text = text


## The nearest thing about to hurt the player: {"text", "x", "y"}, or empty.
func nearest_danger() -> Dictionary:
	var px := GameState.player_x
	var best := {}
	var best_d := INF
	if GameState.player_y < 0.8:
		for cr in GameState.crevasses:
			var d := absf(float(cr["x"]) - px)
			if d < 5.5 and d < best_d:
				best_d = d
				best = {"x": float(cr["x"]), "y": 1.7, "text": "! OPEN CREVASSE · JUMP [W]" if bool(cr["cracked"]) else "! THIN ICE · JUMP [W] OR CREEP [S/SHIFT]"}
	if GameState.player_y < 1.15:
		for sv in GameState.steam_vents:
			var d := absf(float(sv["x"]) - px)
			if d < 5.0 and d < best_d:
				best_d = d
				var vent_text := "STEAM VENT · QUIET, CROSS NOW"
				if bool(sv["erupting"]):
					vent_text = "! STEAM ERUPTING · WAIT"
				elif bool(sv["telegraph"]):
					vent_text = "! STEAM ABOUT TO BURST · KEEP BACK"
				best = {"x": float(sv["x"]), "y": 2.0, "text": vent_text, "calm": not vent_text.begins_with("!")}
	if GameState.player_y < 0.8:
		for fp in GameState.fungal_patches:
			if bool(fp.get("purged", false)):
				continue
			var d := absf(float(fp["x"]) - px)
			if d < 5.0 and d < best_d:
				best_d = d
				best = {"x": float(fp["x"]), "y": 1.65, "text": "! CELLAR MOLD · JUMP [W] OR FLARE [F]"}
	if GameState.haunter_manifest > 0.12:
		for tr in GameState.trapezohedrons:
			var d := absf(float(tr["x"]) - px)
			if d < 6.0 and d < best_d:
				best_d = d
				best = {"x": px, "y": GameState.player_y + 2.5, "text": "! DARKNESS STIRS · LAMP [L] OR FLASH [V]"}
	if actors:
		if GameState.player_y < 0.65:
			for t in actors.tendrils:
				var d := absf(float(t["x"]) - px)
				if d < 4.0 and d < best_d:
					best_d = d
					best = {"x": float(t["x"]), "y": 2.2, "text": "! TENDRIL · STEP AWAY"}
		for ic in actors.icicles:
			var d := absf(float(ic["x"]) - px)
			if d < 2.6 and d < best_d:
				best_d = d
				best = {"x": float(ic["x"]), "y": GameState.player_y + 2.6, "text": "! FALLING ICE · MOVE"}
	return best


func _update_danger_tag(cam: Camera3D) -> void:
	var danger := {}
	if GameState.started and not GameState.ended and not GameState.is_menu_paused() and cam:
		danger = nearest_danger()
	if danger.is_empty():
		_danger_panel.visible = false
		return
	_danger_label.text = GameState.key_text(String(danger["text"]))
	var calm := bool(danger.get("calm", false))
	_danger_panel.add_theme_stylebox_override("panel", _danger_style_calm if calm else _danger_style_hot)
	_danger_label.add_theme_color_override("font_color", COL_BRASS_HI if calm else Color(1.0, 0.86, 0.80))
	_danger_panel.visible = true
	var sp := cam.unproject_position(Vector3(float(danger["x"]), float(danger["y"]), 0.0))
	var view := get_viewport_rect().size
	_danger_panel.position = Vector2(
		clampf(sp.x - _danger_panel.size.x * 0.5, 16.0, view.x - _danger_panel.size.x - 16.0),
		clampf(sp.y - 30.0, 124.0, view.y - 130.0))


## Keeps the danger tag clear of the interaction prompt when both are showing.
func _keep_tags_apart() -> void:
	if not (_danger_panel.visible and _prompt_panel.visible):
		return
	var a := Rect2(_danger_panel.position, _danger_panel.size).grow(4.0)
	var b := Rect2(_prompt_panel.position, _prompt_panel.size)
	if a.intersects(b):
		_danger_panel.position.y = _prompt_panel.position.y - _danger_panel.size.y - 8.0


func _on_toast(msg: String, duration: float) -> void:
	_toast_label.text = GameState.key_text(msg)
	_toast_panel.visible = true
	_toast_timer = duration


func _on_field_thought(msg: String, duration: float) -> void:
	_thought_label.text = GameState.key_text("DYER: \"%s\"" % msg)
	_thought_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 0.92))
	_thought_label.visible = true
	_thought_timer = duration


func _on_float_text(wx: float, wy: float, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = GameState.key_text(txt)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	_float_root.add_child(lbl)
	_float_items.append({"label": lbl, "wx": wx, "wy": wy, "life": 1.1})


class _SurveyorStrip extends Control:
	var pulse_time: float = 0.0

	func _draw() -> void:
		if not GameState.started or GameState.world_len <= 1.0:
			return
		var w := size.x
		var cy := size.y * 0.56
		var inv := 1.0 / GameState.world_len

		# Subtle dark backdrop plate + thin antique brass hairline
		draw_rect(Rect2(0.0, cy - 6.5, w, 12.0), Color(0.05, 0.05, 0.05, 0.58), true)
		draw_line(Vector2(0.0, cy), Vector2(w, cy), Color(0.72, 0.58, 0.34, 0.52), 1.0)

		# Elevated catwalks, sky-bridges & glacial shelves (subtle upper spans above main line)
		for plat in GameState.platforms:
			if float(plat.get("y", 0.0)) >= 1.8:
				var px0 := float(plat["x0"]) * inv * w
				var px1 := float(plat["x1"]) * inv * w
				var pkind := String(plat.get("kind", ""))
				var pcol := Color(0.84, 0.70, 0.44, 0.55)
				if pkind == "ice_shelf":
					pcol = Color(0.61, 0.90, 0.93, 0.55)
				elif pkind == "rim_skybridge":
					pcol = Color(0.76, 0.48, 1.0, 0.68)
				draw_line(Vector2(px0, cy - 3.4), Vector2(px1, cy - 3.4), pcol, 1.4)

		# Zone dividers (brighter cyan-brass notch at Ruins entrance)
		for z in GameState.zones:
			var zx := float(z["x0"]) * inv * w
			var is_ruins_start := GameState.chapter == 1 and absf(float(z["x0"]) - GameState.ruins_start_x) < 0.5
			draw_line(Vector2(zx, cy - (5.0 if is_ruins_start else 3.0)), Vector2(zx, cy + (5.0 if is_ruins_start else 3.0)), Color(0.61, 0.90, 0.93, 0.72) if is_ruins_start else Color(0.72, 0.58, 0.34, 0.36), 1.0)

		# Hiding alcoves (tiny dark recessed brackets below line)
		for a in GameState.alcoves:
			var ax := float(a["x"]) * inv * w
			draw_line(Vector2(ax - 2.0, cy + 4.5), Vector2(ax + 2.0, cy + 4.5), Color(0.55, 0.72, 0.80, 0.55), 1.5)

		# Basalt Bulkheads (vertical brass gates)
		for bh in GameState.bulkheads:
			if not bool(bh["broken"]):
				var bx := float(bh["x"]) * inv * w
				var col := Color(0.95, 0.72, 0.36, 0.95) if bool(bh["closed"]) else Color(0.72, 0.58, 0.34, 0.65)
				draw_line(Vector2(bx, cy - 4.5), Vector2(bx, cy + 4.5), col, 2.0)

		# Sextant puzzle payoff or Insight >= 60 Sixth Sense: violet tick on each hidden cache not yet emptied
		if GameState.seams_revealed or GameState.has_insight_secret_sense():
			for sw in GameState.secret_walls:
				if not bool(sw.get("looted", false)):
					var sx := float(sw["x"]) * inv * w
					draw_line(Vector2(sx, cy - 6.0), Vector2(sx, cy + 6.0), Color(0.80, 0.58, 1.0, 0.95), 2.0)
					draw_circle(Vector2(sx, cy - 7.5), 2.0, Color(0.80, 0.58, 1.0, 0.95))

		# Murals (Chapter I), Elder Beacons (Chapter II), or Astral Survey Pylons (Chapter III)
		for h in GameState.hotspots:
			var k: String = h.get("kind", "")
			var hx := float(h["x"]) * inv * w
			# Brattleboro radio band payoff: amber dot above each unlooted upper-tier cache
			if GameState.upper_caches_marked and k in ["upper_flare", "upper_charge", "elder_tablet"] and not GameState.crates_looted.has(h["id"]):
				draw_circle(Vector2(hx, cy - 5.2), 2.2, Color(0.96, 0.78, 0.36, 0.92))
			if k == "mural":
				var done := GameState.murals_decoded.has(h["id"])
				var pts := PackedVector2Array([Vector2(hx, cy - 4.0), Vector2(hx + 3.5, cy), Vector2(hx, cy + 4.0), Vector2(hx - 3.5, cy)])
				draw_colored_polygon(pts, Color(0.61, 0.90, 0.93, 0.95) if done else Color(0.32, 0.58, 0.66, 0.55))
			elif k == "beacon":
				var b_idx: int = int(h.get("beacon_idx", -1))
				var lit := b_idx >= 0 and b_idx < GameState.beacons.size() and bool(GameState.beacons[b_idx]["lit"])
				var pts2 := PackedVector2Array([Vector2(hx, cy - 4.5), Vector2(hx + 4.0, cy), Vector2(hx, cy + 4.5), Vector2(hx - 4.0, cy)])
				draw_colored_polygon(pts2, Color(0.45, 0.96, 0.98, 1.0) if lit else Color(0.30, 0.55, 0.60, 0.55))
			elif k == "pylon":
				var p_idx: int = int(h.get("pylon_idx", -1))
				var att := p_idx >= 0 and p_idx < GameState.survey_pylons.size() and bool(GameState.survey_pylons[p_idx]["attuned"])
				var py_off := -3.2 if float(h.get("y", 0.0)) > 1.2 else 0.0
				var pts3 := PackedVector2Array([
					Vector2(hx, cy - 4.5 + py_off),
					Vector2(hx + 4.0, cy + py_off),
					Vector2(hx, cy + 4.5 + py_off),
					Vector2(hx - 4.0, cy + py_off),
				])
				draw_colored_polygon(pts3, Color(0.82, 0.56, 1.0, 1.0) if att else Color(0.46, 0.30, 0.68, 0.60))

		# Shoggoth sonar / shriek / windup / catwalk-lash blip (only when revealed!)
		if GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_flash > 0.1 or GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0 or GameState.escape_active:
			var sx := clampf(GameState.shoggoth_x * inv, 0.0, 1.0) * w
			var p := 0.55 + 0.45 * sin(pulse_time * 12.0)
			draw_circle(Vector2(sx, cy), 3.8 + p * 1.6, Color(0.95, 0.24, 0.18, 0.85))

		# Where the current goal is: a bright gold pointer above the line
		var goal_x := float(GameState.current_objective().get("x", -1.0))
		if goal_x >= 0.0:
			var gx := clampf(goal_x * inv, 0.0, 1.0) * w
			var bob := sin(pulse_time * 4.0) * 1.2
			var goal_tri := PackedVector2Array([Vector2(gx - 4.5, cy - 13.0 + bob), Vector2(gx + 4.5, cy - 13.0 + bob), Vector2(gx, cy - 6.0 + bob)])
			draw_colored_polygon(goal_tri, Color(1.0, 0.84, 0.36, 1.0))

		# Prof. Dyer crisp ivory surveyor triangle (shifts up when standing on elevated catwalk/shelf)
		var px := clampf(GameState.player_x * inv, 0.0, 1.0) * w
		var elev_off := -2.6 if GameState.player_y > 1.2 else 0.0
		var tri := PackedVector2Array([Vector2(px, cy - 6.5 + elev_off), Vector2(px + 4.2, cy + 1.5 + elev_off), Vector2(px - 4.2, cy + 1.5 + elev_off)])
		draw_colored_polygon(tri, Color(0.94, 0.92, 0.84, 1.0))


class _AimTrajectoryOverlay extends Control:
	var cam: Camera3D = null
	var pulse_time: float = 0.0

	func _draw() -> void:
		if not GameState.started or GameState.ended or GameState.is_menu_paused() or not GameState.aim_active or cam == null:
			return
		var arc := HudUI.simulate_ballistic_arc(GameState.aim_kind, GameState.aim_vx, GameState.aim_vy, 28, 0.048)
		var pts: PackedVector2Array = arc["points"]
		if pts.size() < 2:
			return
		var is_flare := GameState.aim_kind == "flare"
		var is_thermite := is_flare and GameState.thermite_flares > 0
		var chalk_col := Color(0.84, 0.97, 1.0, 0.90) if is_thermite else (Color(0.94, 0.84, 0.78, 0.86) if is_flare else Color(0.94, 0.88, 0.72, 0.86))
		var accent_col := Color(0.46, 0.94, 1.0, 0.96) if is_thermite else (Color(0.95, 0.41, 0.33, 0.92) if is_flare else Color(0.95, 0.68, 0.32, 0.92))
		var ink_col := Color(0.03, 0.03, 0.04, 0.78)

		var total := pts.size()
		for i in range(1, total):
			var wp := Vector3(pts[i].x, pts[i].y, 0.22)
			if cam.is_position_behind(wp):
				continue
			var sp := cam.unproject_position(wp)
			var t := float(i) / float(maxi(1, total - 1))
			var rad := lerpf(3.2, 1.85, t)
			var stipple := 0.78 + 0.22 * sin(pulse_time * 9.0 - float(i) * 0.75)
			draw_circle(sp, rad + 1.15, Color(ink_col.r, ink_col.g, ink_col.b, ink_col.a * (1.0 - t * 0.32)))
			var dot_c := chalk_col.lerp(accent_col, 0.32 + 0.35 * t)
			dot_c.a *= (1.0 - t * 0.25) * stipple
			draw_circle(sp, rad, dot_c)

		# Subtle chalk landing ring + cross tick at predicted impact point
		var land_w := Vector3(float(arc["land_x"]), float(arc["land_y"]), 0.22)
		if not cam.is_position_behind(land_w):
			var lp := cam.unproject_position(land_w)
			var pulse := 1.0 + 0.12 * sin(pulse_time * 8.0)
			var rx := 10.5 * pulse
			var ry := 4.4 * pulse
			var ring_pts := PackedVector2Array()
			for k in range(17):
				var ang := float(k) / 16.0 * TAU
				ring_pts.append(lp + Vector2(cos(ang) * rx, sin(ang) * ry))
			draw_polyline(ring_pts, ink_col, 2.8)
			draw_polyline(ring_pts, accent_col, 1.5)
			draw_circle(lp, 2.3, chalk_col)


