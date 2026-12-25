extends Control
class_name HudUI

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE := Color(0.79, 0.20, 0.15)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_OCHRE := Color(0.72, 0.52, 0.24)
const COL_CYAN := Color(0.61, 0.90, 0.93)

var _hud_root: Control
var _damage_rect: ColorRect
var _frost_rect: ColorRect
var _sanity_rect: ColorRect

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
var _danforth_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _float_root: Control

var _toast_timer: float = 0.0
var _danforth_timer: float = 0.0
var _hud_time: float = 0.0
var _float_items: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	set_gameplay_visible(false)

	GameState.toast_requested.connect(_on_toast)
	GameState.danforth_spoke.connect(_on_danforth)
	GameState.float_text_requested.connect(_on_float_text)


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

	# Top-left vitals
	var vitals := VBoxContainer.new()
	vitals.position = Vector2(22, 18)
	vitals.add_theme_constant_override("separation", 6)
	_hud_root.add_child(vitals)

	for spec in [["HEAT", COL_OCHRE], ["SAN", COL_SNOW], ["ECHO", COL_FLARE_HI]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.text = spec[0]
		lbl.custom_minimum_size = Vector2(44, 0)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", COL_FLARE_HI if spec[0] == "ECHO" else Color(0.84, 0.79, 0.68, 0.85))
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
	right_box.add_child(_zone_label)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	right_box.add_child(actions)

	_lamp_btn = Button.new()
	_lamp_btn.text = "LAMP [L]"
	_lamp_btn.flat = true
	_lamp_btn.add_theme_font_size_override("font_size", 11)
	_lamp_btn.pressed.connect(func():
		if GameState.is_menu_paused() or GameState.ended:
			return
		GameState.lamp_on = (not GameState.lamp_on) and GameState.battery > 0.0
		AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
		refresh()
	)
	actions.add_child(_lamp_btn)

	_radio_btn = Button.new()
	_radio_btn.text = "RADIO [R]"
	_radio_btn.flat = true
	_radio_btn.add_theme_font_size_override("font_size", 11)
	_radio_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.toggle_radio()
	)
	actions.add_child(_radio_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "AUDIO"
	_mute_btn.flat = true
	_mute_btn.add_theme_font_size_override("font_size", 11)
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
	_hud_root.add_child(_banner_label)

	# 1931 Brass Surveyor's Bearing Strip (diegetic expedition traverse & sonar strip)
	_surveyor_strip = _SurveyorStrip.new()
	_surveyor_strip.anchor_left = 0.28
	_surveyor_strip.anchor_right = 0.72
	_surveyor_strip.offset_top = 38
	_surveyor_strip.offset_bottom = 58
	_surveyor_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_surveyor_strip)

	# Toast notification (shifted neatly below the surveyor strip)
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.22
	_toast_panel.anchor_right = 0.78
	_toast_panel.offset_top = 64
	_toast_panel.offset_bottom = 96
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
	_pack_label.offset_right = 760
	_pack_label.offset_top = -36
	_pack_label.offset_bottom = -14
	_pack_label.add_theme_font_size_override("font_size", 12)
	_pack_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74, 0.9))
	_hud_root.add_child(_pack_label)

	# Bottom-right journal hint
	_journal_btn = Button.new()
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
	_journal_btn.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.68))
	_journal_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.toggle_journal()
	)
	_hud_root.add_child(_journal_btn)

	# Danforth cinema subtitle
	_danforth_label = Label.new()
	_danforth_label.anchor_left = 0.15
	_danforth_label.anchor_right = 0.85
	_danforth_label.anchor_top = 1.0
	_danforth_label.anchor_bottom = 1.0
	_danforth_label.offset_top = -66
	_danforth_label.offset_bottom = -42
	_danforth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_danforth_label.add_theme_font_size_override("font_size", 13)
	_danforth_label.add_theme_color_override("font_color", COL_SNOW)
	_danforth_label.visible = false
	_hud_root.add_child(_danforth_label)

	# World-projected interaction prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.86), Color(0.72, 0.58, 0.34, 0.72)))
	_prompt_panel.visible = false
	_hud_root.add_child(_prompt_panel)
	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", 12)
	_prompt_label.add_theme_color_override("font_color", COL_SNOW)
	_prompt_panel.add_child(_prompt_label)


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
	_heat_bar.value = GameState.heat
	_san_bar.value = GameState.sanity
	_echo_bar.value = GameState.echo
	_echo_row.visible = GameState.echo >= 5.0

	var z := GameState.get_current_zone()
	_zone_label.text = String(z.get("label", "LAKE'S CAMP"))
	_lamp_btn.text = "LAMP [L]" if (GameState.lamp_on and GameState.battery > 0.0) else "LAMP OFF [L]"
	_mute_btn.text = "MUTED" if GameState.muted else "AUDIO"

	var flare_dots := ""
	for i in range(5):
		flare_dots += "●" if i < GameState.flares else "○"
	var lit_b := 0
	for b in GameState.beacons:
		if b["lit"]:
			lit_b += 1
	var obj := ("BEACONS %d/3" % lit_b) if GameState.chapter == 2 else ("MURALS %d/3" % GameState.murals_decoded.size())
	var parts := ["FLARES %s" % flare_dots, "LAMP %d%%" % roundi(GameState.battery), obj]
	if GameState.has_pickaxe:
		parts.append("ICE PICK")
	if GameState.flasks > 0:
		parts.append("FLASK [Q] %d" % GameState.flasks)
	if GameState.charges > 0:
		parts.append("CHARGE [C] %d" % GameState.charges)
	_pack_label.text = "  ·  ".join(parts)

	if GameState.shoggoth_windup > 0.0:
		_banner_label.text = "SHOGGOTH COILING · DASH [SPACE] OR FLARE [F]!"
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
		_banner_label.text = "KATABATIC WHITEOUT · SHELTERED" if GameState.sheltered_wind else "KATABATIC WHITEOUT · CROUCH [SHIFT] OR SEEK CAIRN!"
		_banner_label.add_theme_color_override("font_color", COL_CYAN if GameState.sheltered_wind else COL_FLARE_HI)
	elif GameState.gust_state == "warn":
		_banner_label.text = "KATABATIC GALE RISING · TAKE COVER"
		_banner_label.add_theme_color_override("font_color", COL_OCHRE)
	elif GameState.hidden_full:
		_banner_label.text = "HIDDEN IN SHADOW"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	elif GameState.hidden:
		_banner_label.text = "KILL HEADLAMP [L] TO HIDE"
		_banner_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	elif GameState.chapter == 2 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER II · IGNITE ELDER BEACONS (%d / 3)" % lit_b
		_banner_label.add_theme_color_override("font_color", COL_CYAN)
	else:
		_banner_label.text = ""
	if _surveyor_strip:
		_surveyor_strip.queue_redraw()


func update_dynamic(dt: float, cam: Camera3D) -> void:
	_hud_time += dt
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _danforth_timer > 0.0:
		_danforth_timer -= dt
		_danforth_label.visible = _danforth_timer > 0.0 and not GameState.is_menu_paused() and not GameState.ended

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
			_journal_btn.text = "[TAB] JOURNAL · IT KNOWS"
			_journal_btn.add_theme_color_override("font_color", Color(0.90, 0.52, 0.46, 0.82))
		else:
			_journal_btn.text = "[TAB] JOURNAL & NOTES"
			_journal_btn.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.68))
	if _surveyor_strip:
		_surveyor_strip.pulse_time = _hud_time
		_surveyor_strip.queue_redraw()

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

	# Diegetic interaction prompt projected over the nearest 3D object
	if not GameState.started or GameState.is_menu_paused() or GameState.ended or not cam:
		_prompt_panel.visible = false
		return

	var p_text := ""
	var p_wx := GameState.player_x
	var p_wy := 2.4
	if GameState.danforth_panicked and absf(GameState.player_x - GameState.danforth_x) < 2.8:
		p_text = "[E] Steady Danforth"
		p_wx = GameState.danforth_x
	else:
		var h := GameState.get_nearest_hotspot(2.9)
		if not h.is_empty() and not (h["id"] == "gate" and GameState.escape_active):
			p_text = "[E] %s" % h["label"]
			p_wx = float(h["x"])
		else:
			var near_iw := false
			for iw in GameState.ice_walls:
				if absf(float(iw["x"]) - GameState.player_x) < 2.8:
					p_text = "[C] Blast Ice Wall · [X] Chip" if GameState.charges > 0 else "[X] Chip Ice Wall"
					p_wx = float(iw["x"])
					near_iw = true
					break
			if not near_iw:
				for cr in GameState.crevasses:
					if absf(float(cr["x"]) - GameState.player_x) < 2.5:
						p_text = "[SPACE] Leap Cracked Crevasse" if bool(cr["cracked"]) else "[SHIFT] Sneak or [SPACE] Leap Crevasse"
						p_wx = float(cr["x"])
						near_iw = true
						break
			if not near_iw and not GameState.hidden and not GameState.escape_active:
				for a in GameState.alcoves:
					if absf(float(a["x"]) - GameState.player_x) < 1.65:
						p_text = "[SHIFT + L] Hide in Shadow"
						p_wx = float(a["x"])
						break

	if p_text == "":
		_prompt_panel.visible = false
	else:
		_prompt_label.text = p_text
		_prompt_panel.visible = true
		var screen_pos := cam.unproject_position(Vector3(p_wx, p_wy, 0.0))
		_prompt_panel.position = Vector2(
			clampf(screen_pos.x - _prompt_panel.size.x * 0.5, 16.0, get_viewport_rect().size.x - _prompt_panel.size.x - 16.0),
			clampf(screen_pos.y - 36.0, 72.0, get_viewport_rect().size.y - 100.0)
		)


func _on_toast(msg: String, duration: float) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = duration


func _on_danforth(msg: String, duration: float) -> void:
	_danforth_label.text = "DANFORTH: \"%s\"" % msg
	_danforth_label.add_theme_color_override("font_color", COL_FLARE_HI if GameState.danforth_panicked else COL_SNOW)
	_danforth_label.visible = true
	_danforth_timer = duration


func _on_float_text(wx: float, wy: float, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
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
		var cy := size.y * 0.52
		var inv := 1.0 / GameState.world_len

		# Subtle dark backdrop plate + thin antique brass hairline
		draw_rect(Rect2(0.0, cy - 5.5, w, 11.0), Color(0.05, 0.05, 0.05, 0.58), true)
		draw_line(Vector2(0.0, cy), Vector2(w, cy), Color(0.72, 0.58, 0.34, 0.52), 1.0)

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

		# Murals (Chapter I) or Elder Beacons (Chapter II)
		for h in GameState.hotspots:
			var k: String = h.get("kind", "")
			var hx := float(h["x"]) * inv * w
			if k == "mural":
				var done := GameState.murals_decoded.has(h["id"])
				var pts := PackedVector2Array([Vector2(hx, cy - 4.0), Vector2(hx + 3.5, cy), Vector2(hx, cy + 4.0), Vector2(hx - 3.5, cy)])
				draw_colored_polygon(pts, Color(0.61, 0.90, 0.93, 0.95) if done else Color(0.32, 0.58, 0.66, 0.55))
			elif k == "beacon":
				var b_idx: int = int(h.get("beacon_idx", -1))
				var lit := b_idx >= 0 and b_idx < GameState.beacons.size() and bool(GameState.beacons[b_idx]["lit"])
				var pts2 := PackedVector2Array([Vector2(hx, cy - 4.5), Vector2(hx + 4.0, cy), Vector2(hx, cy + 4.5), Vector2(hx - 4.0, cy)])
				draw_colored_polygon(pts2, Color(0.45, 0.96, 0.98, 1.0) if lit else Color(0.30, 0.55, 0.60, 0.55))

		# Shoggoth sonar / shriek / windup blip (only when revealed!)
		if GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_flash > 0.1 or GameState.shoggoth_windup > 0.0 or GameState.escape_active:
			var sx := clampf(GameState.shoggoth_x * inv, 0.0, 1.0) * w
			var p := 0.55 + 0.45 * sin(pulse_time * 12.0)
			draw_circle(Vector2(sx, cy), 3.8 + p * 1.6, Color(0.95, 0.24, 0.18, 0.85))

		# Prof. Dyer crisp ivory surveyor triangle
		var px := clampf(GameState.player_x * inv, 0.0, 1.0) * w
		var tri := PackedVector2Array([Vector2(px, cy - 6.5), Vector2(px + 4.2, cy + 1.5), Vector2(px - 4.2, cy + 1.5)])
		draw_colored_polygon(tri, Color(0.94, 0.92, 0.84, 1.0))
