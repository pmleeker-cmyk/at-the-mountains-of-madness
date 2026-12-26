class_name MythosPuzzleScreen
extends RefCounted
## Five small apparatus puzzles found in the ruins and the sunless sea:
## Zann's reed pipe, Gilman's sextant, the Yithian scroll-case, the U-29
## hydrophone and the mineral assay. Each starts scrambled from the run's seed,
## costs a little Echo for a wrong attempt, and can be solved once per run.
## What solving one gives is decided by Interactions.

var ui: ModalsUI

var active_kind: String = "" # "zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay"
var active_id: String = ""
var _on_solved: Callable

# Puzzle states (all deterministic from seed + hotspot id)
var zann_selected: int = 0
var zann_reeds: Array[int] = [0, 2, 1, 3, 2]
var zann_target: Array[int] = [2, 4, 1, 3, 0]

var sextant_mirror: int = -2 # -4..4
var sextant_prism: int = 2   # -4..4
var sextant_target_m: int = 2
var sextant_target_p: int = -1

var yith_selected: int = 0
var yith_offsets: Array[int] = [1, 3, 2]
var yith_target: Array[int] = [3, 0, 4]

var hydro_bearing: int = 2   # 0..11 (30 deg steps)
var hydro_target: int = 7
var hydro_pinged: bool = false

var assay_selected: int = 0  # 0..2
var assay_target: int = 1    # 0=Abyssal Gold, 1=Yuggoth Tok'l, 2=Elder Soapstone
var assay_reagent_tested: bool = false

var _anim_t: float = 0.0
var _shock_t: float = 0.0

var _overlay: ColorRect
var _card: PanelContainer
var _card_sb: StyleBoxFlat
var _head_lbl: Label
var _sub_lbl: Label
var _canvas: MythosPuzzleCanvas
var _status_lbl: Label
var _ctrl_box: HBoxContainer
var _whisper_lbl: Label
var _back_btn: Button


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_puzzle() -> void:
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.02, 0.024, 0.032, 0.86)
	_overlay.visible = false
	ui.add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(664, 488)
	_card_sb = MenuStyle.card_style()
	_card.add_theme_stylebox_override("panel", _card_sb)
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_head_lbl = Label.new()
	_head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head_lbl.add_theme_font_size_override("font_size", 15)
	_head_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	top.add_child(_head_lbl)

	_back_btn = Button.new()
	_back_btn.focus_mode = Control.FOCUS_NONE
	MenuStyle.style_button(_back_btn)
	_back_btn.pressed.connect(close_puzzle)
	top.add_child(_back_btn)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.custom_minimum_size = Vector2(0, 36)
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76, 0.92))
	vb.add_child(_sub_lbl)

	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.045, 0.05, 0.058, 1.0)
	fsb.border_color = Color(0.56, 0.46, 0.28, 0.92)
	fsb.set_border_width_all(2)
	fsb.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", fsb)
	vb.add_child(frame)

	_canvas = MythosPuzzleCanvas.new()
	_canvas.screen = self
	_canvas.custom_minimum_size = Vector2(612, 262)
	frame.add_child(_canvas)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vb.add_child(_status_lbl)

	_ctrl_box = HBoxContainer.new()
	_ctrl_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_ctrl_box.add_theme_constant_override("separation", 8)
	vb.add_child(_ctrl_box)

	_whisper_lbl = Label.new()
	_whisper_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_whisper_lbl.add_theme_font_size_override("font_size", 11)
	_whisper_lbl.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_whisper_lbl.visible = false
	vb.add_child(_whisper_lbl)
	refresh_hints()


func is_open() -> bool:
	return GameState.mythos_puzzle_open


func focus_root() -> Control:
	return _overlay


func refresh_hints() -> void:
	if _back_btn:
		_back_btn.text = ui.focus.hint("STEP BACK [ESC]", "STEP BACK [B]")
	if GameState.mythos_puzzle_open:
		_sub_lbl.text = _instructions(active_kind)
		_rebuild_controls()
		_canvas.queue_redraw()


## Runs every frame: animation, the red flash after a wrong attempt, and the
## low-Sanity tilt and whispers the other menus share.
func update(delta: float, strain: float, tier: int, tilt_rad: float, whisper: String) -> void:
	_anim_t += delta
	if _shock_t > 0.0:
		_shock_t = maxf(0.0, _shock_t - delta)
	if not _overlay or not _overlay.visible:
		if _card:
			_card.rotation = 0.0
		return
	_card.pivot_offset = _card.size * 0.5
	_card.rotation = lerpf(_card.rotation, tilt_rad * 0.48, clampf(delta * 5.0, 0.0, 1.0))
	_card_sb.border_color = MenuStyle.COL_BRASS.lerp(MenuStyle.COL_BLOOD_BRASS, strain * 0.65)
	_whisper_lbl.visible = tier >= 1
	if tier >= 1:
		_whisper_lbl.text = whisper
		_whisper_lbl.modulate.a = 0.48 + 0.35 * strain
	_canvas.queue_redraw()


## The how-to line under the title, worded for the device in use.
func _instructions(kind: String) -> String:
	match kind:
		"zann_pipe":
			return ui.focus.hint("Select reed [1–5 or A/D], tune pitch [W/S or Click], and sound the counter-chord [E / Enter / Space] to flatten the void dissonance.", "Select reed [Left/Right], tune pitch [Up/Down], and sound the counter-chord [A] to flatten the void dissonance.")
		"gilman_sextant":
			return ui.focus.hint("Adjust Horizon Mirror [A/D] and Elder Prism Curvature [W/S] until the sighted star-triangle angles sum to 225° (5 × 45°), then lock [E].", "Adjust Horizon Mirror [Left/Right] and Elder Prism Curvature [Up/Down] until the sighted star-triangle angles sum to 225° (5 × 45°), then lock [A].")
		"yith_scroll":
			return ui.focus.hint("Select metal strip [1–3 or W/S] and shift wave-script [A/D or Click] until all 3 curvilinear crests align at the center hairline, then decode [E].", "Select metal strip [Up/Down] and shift wave-script [Left/Right] until all 3 curvilinear crests align at the center hairline, then decode [A].")
		"u29_hydrophone":
			return ui.focus.hint("Rotate hydrophone bearing [A/D or Click] until Left/Right ear-tube needles peak, tap Morse Ping [Space / W], and lock [E].", "Rotate hydrophone bearing [Left/Right] until Left/Right ear-tube needles peak, tap Morse Ping [X], and lock [A].")
		"geology_assay":
			return ui.focus.hint("Drop acid reagent [Space / W] to observe Specific Gravity & Streak reaction, then classify specimen [1–3 or A/D] and confirm [E].", "Drop acid reagent [X] to observe Specific Gravity & Streak reaction, then classify specimen [Left/Right] and confirm [A].")
	return ""


func _rebuild_controls() -> void:
	for c in _ctrl_box.get_children():
		c.queue_free()
	var specs: Array = [
		[ui.focus.hint("◀ [A]", "◀ [LEFT]"), func(): adjust_x(-1), false],
		[ui.focus.hint("▲ [W]", "▲ [UP]"), func(): adjust_y(1), false],
		[ui.focus.hint("▼ [S]", "▼ [DOWN]"), func(): adjust_y(-1), false],
		[ui.focus.hint("[D] ▶", "[RIGHT] ▶"), func(): adjust_x(1), false],
	]
	if active_kind == "u29_hydrophone":
		specs.append([ui.focus.hint("MORSE PING [SPACE]", "MORSE PING [X]"), trigger_aux_action, true])
	elif active_kind == "geology_assay":
		specs.append([ui.focus.hint("ACID DROP [SPACE]", "ACID DROP [X]"), trigger_aux_action, true])
	specs.append([ui.focus.hint("ENGAGE / CONFIRM [E]", "ENGAGE / CONFIRM [A]"), func(): submit_attempt(), true])
	for spec in specs:
		var b := Button.new()
		b.text = String(spec[0])
		b.focus_mode = Control.FOCUS_NONE
		MenuStyle.style_button(b, false, bool(spec[2]))
		b.pressed.connect(spec[1])
		_ctrl_box.add_child(b)


func open_puzzle(kind: String, pid: String, on_solved: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	ui.journal.toggle_journal(false)
	ui.radio.toggle_radio(false)
	ui.rubbing.close_mural_rubbing()
	ui.star_lock.close_star_lock()
	ui.dialog.close_log()
	active_kind = kind
	active_id = pid
	_on_solved = on_solved
	_shock_t = 0.0

	var rng := GameState.make_rng(GameState.seed_code + "-PUZ-" + pid)
	match kind:
		"zann_pipe":
			_head_lbl.text = "FIVE-REED HARMONIC PITCH-PIPE · COUNTER-PIPING"
			zann_selected = 0
			zann_target = [
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
			]
			zann_reeds = [
				(zann_target[0] + 2) % 5,
				(zann_target[1] + 3) % 5,
				(zann_target[2] + 1) % 5,
				zann_target[3],
				(zann_target[4] + 4) % 5,
			]
			_status_lbl.text = "Align all 5 brass reed collars to the cyan harmonic notches, then sound the chord."
		"gilman_sextant":
			_head_lbl.text = "GILMAN'S NON-EUCLIDEAN BRASS SEXTANT · 4D FOLD"
			sextant_target_m = rng.randi_range(-3, 3)
			if sextant_target_m == 0:
				sextant_target_m = 2
			sextant_target_p = rng.randi_range(-3, 3)
			if sextant_target_p == 0:
				sextant_target_p = -2
			sextant_mirror = clampi(-sextant_target_m, -4, 4)
			sextant_prism = 0
			_status_lbl.text = "Warp both vernier axes until the hyperbolic angle sum locks onto 225°."
		"yith_scroll":
			_head_lbl.text = "YITHIAN RUSTLESS SCROLL-CASE · TEMPORAL INDEX"
			yith_selected = 0
			yith_target = [rng.randi_range(0, 4), rng.randi_range(0, 4), rng.randi_range(0, 4)]
			yith_offsets = [(yith_target[0] + 2) % 5, (yith_target[1] + 4) % 5, (yith_target[2] + 1) % 5]
			_status_lbl.text = "Phase-lock the three pre-Cambrian wave strips to expose the bottom cursive plate."
		"u29_hydrophone":
			_head_lbl.text = "KAISERLICHE MARINE U-29 · BRASS HYDROPHONE & MORSE KEY"
			hydro_target = rng.randi_range(0, 11)
			hydro_bearing = (hydro_target + 5) % 12
			hydro_pinged = false
			_status_lbl.text = "Sweep 360° bearings to locate the resonant submarine carrier reflection."
		"geology_assay":
			_head_lbl.text = "MISKATONIC DEPT. OF GEOLOGY · 1931 MINERALOGY ASSAY"
			assay_target = rng.randi_range(0, 2)
			assay_selected = (assay_target + 1) % 3
			assay_reagent_tested = false
			_status_lbl.text = "Run the reagent drop test %s or inspect the specific-gravity balance to identify the non-terrestrial alloy." % ui.focus.hint("[Space]", "[X]")

	if GameState.has_insight_puzzle_clarity():
		match kind:
			"zann_pipe":
				_status_lbl.text += " · [INSIGHT 85+] Reed 1 resonates at notch %d." % (int(zann_target[0]) + 1)
			"gilman_sextant":
				_status_lbl.text += " · [INSIGHT 85+] Mirror vernier locks at %+d." % sextant_target_m
			"yith_scroll":
				_status_lbl.text += " · [INSIGHT 85+] Strip 1 phase-locks at %d." % (int(yith_target[0]) + 1)
			"u29_hydrophone":
				_status_lbl.text += " · [INSIGHT 85+] Carrier echoes near %03d°." % (hydro_target * 30)
			"geology_assay":
				_status_lbl.text += " · [INSIGHT 85+] Sample #%d shows non-terrestrial density." % (assay_target + 1)

	_sub_lbl.text = _instructions(kind)
	_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	_rebuild_controls()
	GameState.mythos_puzzle_open = true
	_overlay.visible = true
	AudioEngine.play_sfx("brass")
	_canvas.queue_redraw()


func close_puzzle() -> void:
	if not GameState.mythos_puzzle_open:
		return
	GameState.mythos_puzzle_open = false
	active_kind = ""
	if _overlay:
		_overlay.visible = false


func select_slot(idx: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_selected = clampi(idx, 0, 4)
		"yith_scroll":
			yith_selected = clampi(idx, 0, 2)
		"geology_assay":
			assay_selected = clampi(idx, 0, 2)
	AudioEngine.play_sfx("brass", -6.0)
	_canvas.queue_redraw()


func adjust_x(step: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_selected = posmod(zann_selected + step, 5)
			AudioEngine.play_sfx("brass", -6.0)
		"gilman_sextant":
			sextant_mirror = clampi(sextant_mirror + step, -4, 4)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"yith_scroll":
			yith_offsets[yith_selected] = posmod(yith_offsets[yith_selected] + step, 5)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"u29_hydrophone":
			hydro_bearing = posmod(hydro_bearing + step, 12)
			AudioEngine.play_sfx("dial_turn", -5.0)
		"geology_assay":
			assay_selected = posmod(assay_selected + step, 3)
			AudioEngine.play_sfx("brass", -5.0)
	_canvas.queue_redraw()


func adjust_y(step: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_reeds[zann_selected] = clampi(zann_reeds[zann_selected] + step, 0, 4)
			AudioEngine.play_zann_chord([zann_reeds[zann_selected]], zann_reeds[zann_selected] == zann_target[zann_selected])
		"gilman_sextant":
			sextant_prism = clampi(sextant_prism + step, -4, 4)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"yith_scroll":
			yith_selected = posmod(yith_selected - step, 3)
			AudioEngine.play_sfx("brass", -6.0)
		"u29_hydrophone", "geology_assay":
			trigger_aux_action()
	_canvas.queue_redraw()


func trigger_aux_action() -> void:
	if not GameState.mythos_puzzle_open:
		return
	if active_kind == "u29_hydrophone":
		hydro_pinged = true
		AudioEngine.play_sfx("morse_ping")
		_status_lbl.text = "MORSE PING TRANSMITTED (%d°) — Lock bearing %s when dual phase needles peak!" % [hydro_bearing * 30, ui.focus.hint("[E]", "[A]")]
		_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	elif active_kind == "geology_assay":
		assay_reagent_tested = true
		AudioEngine.play_sfx("ammonia_hiss", -6.0)
		var hints := [
			"REAGENT BUBBLES GREEN-GOLD (SG 21.4) — Matches Deep One Abyssal Gold [1]!",
			"REAGENT SPARKS VIOLET-BLACK (SG 14.8) — Matches Yuggoth Tok'l Alloy [2]!",
			"REAGENT INERT · FIVE-FOLD CLEAVAGE (SG 4.9) — Matches Elder Star-Soapstone [3]!",
		]
		_status_lbl.text = hints[assay_target]
		_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	elif active_kind == "zann_pipe":
		submit_attempt()
	_canvas.queue_redraw()


func align_to_solution_for_assist() -> void:
	# Deterministic programmatic solver hook for accessibility & automated verification
	match active_kind:
		"zann_pipe":
			for i in range(5):
				zann_reeds[i] = zann_target[i]
		"gilman_sextant":
			sextant_mirror = sextant_target_m
			sextant_prism = sextant_target_p
		"yith_scroll":
			for i in range(3):
				yith_offsets[i] = yith_target[i]
		"u29_hydrophone":
			hydro_bearing = hydro_target
			hydro_pinged = true
		"geology_assay":
			assay_reagent_tested = true
			assay_selected = assay_target
	_canvas.queue_redraw()


func get_sextant_angle_sum() -> int:
	var dm := absi(sextant_mirror - sextant_target_m)
	var dp := absi(sextant_prism - sextant_target_p)
	return 225 - (dm * 9 + dp * 6)


func submit_attempt() -> bool:
	if not GameState.mythos_puzzle_open:
		return false

	var ok := false
	var echo_cost := 12.0
	var fail_msg := "MISALIGNED — resonant vibration echoes into the dark!"

	match active_kind:
		"zann_pipe":
			ok = true
			for i in range(5):
				if zann_reeds[i] != zann_target[i]:
					ok = false
					break
			AudioEngine.play_zann_chord(zann_reeds, ok)
			echo_cost = 14.0
			fail_msg = "DISSONANT CHORD — screeching overtones ring down the gallery (+14 Echo)!"
		"gilman_sextant":
			ok = (sextant_mirror == sextant_target_m and sextant_prism == sextant_target_p)
			echo_cost = 12.0
			fail_msg = "ANGLE SUM %d° (NEEDS 225°) — prism slips against stone (+12 Echo)!" % get_sextant_angle_sum()
		"yith_scroll":
			ok = (yith_offsets[0] == yith_target[0] and yith_offsets[1] == yith_target[1] and yith_offsets[2] == yith_target[2])
			echo_cost = 10.0
			fail_msg = "WAVE-SCRIPT OUT OF PHASE — metal cylinders clatter (+10 Echo)!"
		"u29_hydrophone":
			ok = (hydro_bearing == hydro_target)
			echo_cost = 12.0
			fail_msg = "BEARING %d° OFF-CARRIER — hydrophone feedback echoes (+12 Echo)!" % (hydro_bearing * 30)
		"geology_assay":
			ok = (assay_selected == assay_target)
			echo_cost = 8.0
			fail_msg = "ASSAY MISMATCH — wrong reagent classification (+8 Echo)! Test with %s first." % ui.focus.hint("[Space]", "[X]")

	if not ok:
		_shock_t = 0.45
		AudioEngine.play_sfx("damage")
		GameState.emit_echo(GameState.player_x, echo_cost, 7.5)
		_status_lbl.text = fail_msg
		_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		_canvas.queue_redraw()
		return false

	var solved_id := active_id
	var cb := _on_solved
	GameState.puzzle_locks[solved_id] = true
	close_puzzle()
	AudioEngine.play_sfx("dial_lock")
	AudioEngine.play_sfx("beacon")
	if cb.is_valid():
		cb.call()
	return true
