extends Control
class_name ModalsUI

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_CYAN := Color(0.61, 0.90, 0.93)
const COL_VIOLET := Color(0.80, 0.58, 1.0)
const COL_BLOOD_BRASS := Color(0.66, 0.22, 0.19)

const MARGINALIA_WHISPERS := [
	"— wait. did I write this page?",
	"— five-pointed. always five.",
	"— do not count the footprints behind you.",
	"— the ink is still wet.",
	"— tekeli-li... it mimics the ink too.",
	"— the mountain range beyond the range.",
]

const PHANTOM_NOTES := [
	"We never left the plane. Why are the stars beneath the ice?",
	"Five wings. Five notes. Do not turn off the lamp. Turn off the lamp.",
	"Something keeps matching my footsteps half a beat behind me. Do not check.",
	"I counted my own footprints coming back up the stair. There were three sets.",
]

const JOURNAL_SLIPS := ["FIELD CONFESSION", "DO NOT LOOK BACK", "THE WALLS ARE PIPING"]
const RADIO_SLIPS := ["IT IS LISTENING", "TEKELI-LI · CARRIER LOCK", "WHO IS SPEAKING"]
const LOG_HINT_SLIPS := ["It remembers your handwriting", "Press Esc to wake up", "Do not turn the page"]

var _title_overlay: ColorRect
var _seed_input: LineEdit
var _btn_daily: Button
var _btn_std: Button
var _btn_hard: Button
var _btn_resume: Button
var _mutator_btns: Dictionary = {}
var _mutator_hint_lbl: Label

var _chapter_card: ColorRect
var _chap_eyebrow: Label
var _chap_title: Label
var _chap_sub: Label
var _chap_triptych: _MignolaTriptychPanel

var _rub_overlay: ColorRect
var _rub_card: PanelContainer
var _rub_style: StyleBoxFlat
var _rub_head: Label
var _rub_clarity_bar: ProgressBar
var _rub_status_lbl: Label
var _rub_whisper: Label
var _rub_slate: _MuralRubbingSlate
var _rub_hotspot: Dictionary = {}
var _rub_on_decoded: Callable

var _star_overlay: ColorRect
var _star_card: PanelContainer
var _star_style: StyleBoxFlat
var _star_head: Label
var _star_clues_lbl: Label
var _star_status_lbl: Label
var _star_whisper: Label
var _star_ring_btn: Button
var _star_dial: _StarLockDial
var _star_on_unlocked: Callable
var _star_on_forced: Callable

var _journal_overlay: ColorRect
var _journal_card: PanelContainer
var _journal_style: StyleBoxFlat
var _journal_head: Label
var _journal_close_btn: Button
var _journal_whisper: Label
var _tab_container: TabContainer
var _status_label: Label
var _seals_label: Label
var _notes_vbox: VBoxContainer
var _plates_summary_lbl: Label
var _plates_vbox: VBoxContainer
var _vol_slider: HSlider
var _vol_label: Label
var _outline_slider: HSlider
var _outline_label: Label
var _rebind_btns: Dictionary = {}
var _rebind_status_lbl: Label
var _listening_action: String = ""
var _archive_label: Label
var _base_journal_head: String = "FIELD JOURNAL"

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

var _log_panel: PanelContainer
var _log_style: StyleBoxFlat
var _log_title: Label
var _log_tag: Label
var _log_body: Label
var _log_choices_box: HFlowContainer
var _log_hint: Label
var _log_whisper: Label
var _log_choices: Array = []
var _base_log_title: String = ""

var _ending_overlay: ColorRect
var _end_eyebrow: Label
var _end_stamp: Label
var _end_title: Label
var _end_triptych: _MignolaTriptychPanel
var _end_body: Label

# Psychosis animation state (always subtle & 100% usable)
var _psy_time: float = 0.0
var _slip_cd: float = 5.0
var _slip_active: float = 0.0
var _slip_variant: int = 0
var _phantom_note_present: bool = false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_title()
	_build_chapter_card()
	_build_mural_rubbing()
	_build_star_lock()
	_build_journal()
	_build_radio()
	_build_log_panel()
	_build_ending()

	GameState.ending_triggered.connect(_on_ending_triggered)
	sync_title_controls()


func _input(event: InputEvent) -> void:
	if _listening_action == "" or not GameState.journal_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if kc == KEY_ESCAPE:
			_listening_action = ""
			_refresh_rebind_buttons()
			get_viewport().set_input_as_handled()
			return
		if kc != KEY_NONE:
			var clash := GameState.find_key_conflict(_listening_action, kc)
			if clash != "":
				# Keep listening: one key cannot drive two actions.
				AudioEngine.play_sfx("lamp_off", -6.0)
				if _rebind_status_lbl:
					_rebind_status_lbl.text = "[%s] is already used by '%s' — press a different key ([ESC] cancels)..." % [OS.get_keycode_string(kc).to_upper(), clash.to_upper()]
				get_viewport().set_input_as_handled()
				return
			GameState.rebind_action_key(_listening_action, kc, true)
			AudioEngine.play_sfx("brass")
			_listening_action = ""
			_refresh_rebind_buttons()
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventJoypadButton and event.pressed:
		var jev := event as InputEventJoypadButton
		GameState.rebind_action_joy_button(_listening_action, jev.button_index, true)
		AudioEngine.play_sfx("brass")
		_listening_action = ""
		_refresh_rebind_buttons()
		get_viewport().set_input_as_handled()
		return


func get_psychosis_tier() -> int:
	if not GameState.started or GameState.ended:
		return 0
	var s := GameState.sanity
	if s < 20.0:
		return 3
	if s < 40.0:
		return 2
	if s < 65.0:
		return 1
	return 0


func get_psychosis_strain() -> float:
	if not GameState.started or GameState.ended:
		return 0.0
	return clampf((65.0 - GameState.sanity) / 65.0, 0.0, 1.0)


func has_phantom_journal_note() -> bool:
	return _phantom_note_present


func _process(delta: float) -> void:
	_psy_time += delta
	var tier := get_psychosis_tier()
	var strain := get_psychosis_strain()

	# Fleeting 0.22s header/hint slip-glitches at Tier 2–3 (never alters choices/glyphs/numbers)
	if tier >= 2 and (GameState.journal_open or GameState.radio_open or GameState.dialogue_open):
		if _slip_active > 0.0:
			_slip_active = maxf(0.0, _slip_active - delta)
		else:
			_slip_cd -= delta
			if _slip_cd <= 0.0:
				_slip_active = 0.22 if tier == 2 else 0.28
				_slip_cd = randf_range(4.8, 7.8) if tier == 2 else randf_range(3.2, 5.6)
				_slip_variant = randi()
	else:
		_slip_active = 0.0

	var pulse := 0.5 + 0.5 * sin(_psy_time * (2.2 + strain * 1.8))
	var border_col := COL_BRASS.lerp(COL_BLOOD_BRASS, strain * (0.55 + 0.35 * pulse))
	var tilt_deg := 0.0
	if tier == 2:
		tilt_deg = sin(_psy_time * 0.75) * 0.65
	elif tier == 3:
		tilt_deg = sin(_psy_time * 0.95) * 1.35 + sin(_psy_time * 3.1) * 0.18
	var tilt_rad := deg_to_rad(tilt_deg)

	# Journal psychosis styling
	if _journal_card and _journal_overlay.visible:
		_journal_card.pivot_offset = _journal_card.size * 0.5
		_journal_card.rotation = lerpf(_journal_card.rotation, tilt_rad, clampf(delta * 5.0, 0.0, 1.0))
		if _journal_style:
			_journal_style.border_color = border_col
			_journal_style.bg_color = Color(0.08, 0.075, 0.065, 0.97).lerp(Color(0.09, 0.055, 0.055, 0.98), strain * 0.65)
		_apply_header_echo(_journal_head, strain, tier)
		if _slip_active > 0.0:
			_journal_head.text = JOURNAL_SLIPS[_slip_variant % JOURNAL_SLIPS.size()]
			_journal_close_btn.text = "STAY HERE [TAB]" if tier == 3 else "CLOSE [TAB]"
		else:
			_journal_head.text = _base_journal_head
			_journal_close_btn.text = "CLOSE [TAB]"
		if _journal_whisper:
			_journal_whisper.visible = tier >= 1
			if tier >= 1:
				var idx := int(floor(_psy_time / 9.0)) % MARGINALIA_WHISPERS.size()
				_journal_whisper.text = MARGINALIA_WHISPERS[idx]
				_journal_whisper.modulate.a = 0.48 + 0.32 * strain
	elif _journal_card:
		_journal_card.rotation = 0.0

	# Radio psychosis styling
	if _radio_card and _radio_overlay.visible:
		_radio_card.pivot_offset = _radio_card.size * 0.5
		_radio_card.rotation = lerpf(_radio_card.rotation, -tilt_rad * 0.85, clampf(delta * 5.0, 0.0, 1.0))
		if _radio_style:
			_radio_style.border_color = border_col
			_radio_style.bg_color = Color(0.10, 0.09, 0.08, 0.98).lerp(Color(0.11, 0.06, 0.06, 0.98), strain * 0.6)
		_apply_header_echo(_radio_head, strain, tier)
		if _slip_active > 0.0:
			_radio_head.text = RADIO_SLIPS[_slip_variant % RADIO_SLIPS.size()]
		else:
			_radio_head.text = "REC-4 · SHORTWAVE TRANSCEIVER"
		# Phantom carrier twitch on the signal meter at low sanity
		if tier >= 1 and _radio_meter:
			var jitter := sin(_psy_time * 13.0) * sin(_psy_time * 5.7) * (3.5 * strain)
			_radio_meter.value = clampf(_radio_base_strength + jitter, 4.0, 100.0)
	elif _radio_card:
		_radio_card.rotation = 0.0

	# Field Log / Star Lock psychosis styling (keeps choices & glyphs rock-solid)
	if _log_panel and _log_panel.visible:
		_log_panel.pivot_offset = _log_panel.size * 0.5
		_log_panel.rotation = lerpf(_log_panel.rotation, tilt_rad * 0.65, clampf(delta * 5.0, 0.0, 1.0))
		if _log_style:
			_log_style.border_color = border_col
			_log_style.bg_color = Color(0.11, 0.095, 0.075, 0.97).lerp(Color(0.11, 0.065, 0.06, 0.98), strain * 0.6)
		_apply_header_echo(_log_title, strain, tier)
		if _slip_active > 0.0 and _log_choices.is_empty():
			_log_hint.text = LOG_HINT_SLIPS[_slip_variant % LOG_HINT_SLIPS.size()]
		else:
			_log_hint.text = "Press E / Enter / Esc to close"
		if _log_whisper:
			_log_whisper.visible = tier >= 1 and _log_choices.is_empty()
			if _log_whisper.visible:
				var widx := (int(floor(_psy_time / 10.0)) + 2) % MARGINALIA_WHISPERS.size()
				_log_whisper.text = MARGINALIA_WHISPERS[widx]
				_log_whisper.modulate.a = 0.45 + 0.35 * strain
	elif _log_panel:
		_log_panel.rotation = 0.0

	# Mural Rubbing Slate subtle psychosis styling (glyph buttons stay rock-solid)
	if _rub_card and _rub_overlay.visible:
		_rub_card.pivot_offset = _rub_card.size * 0.5
		_rub_card.rotation = lerpf(_rub_card.rotation, tilt_rad * 0.55, clampf(delta * 5.0, 0.0, 1.0))
		if _rub_style:
			_rub_style.border_color = border_col
			_rub_style.bg_color = Color(0.08, 0.075, 0.068, 0.98).lerp(Color(0.095, 0.055, 0.055, 0.98), strain * 0.6)
		_apply_header_echo(_rub_head, strain, tier)
		if _rub_whisper:
			_rub_whisper.visible = tier >= 1
			if tier >= 1:
				var rwidx := (int(floor(_psy_time / 8.0)) + 1) % MARGINALIA_WHISPERS.size()
				_rub_whisper.text = MARGINALIA_WHISPERS[rwidx]
				_rub_whisper.modulate.a = 0.50 + 0.35 * strain
	elif _rub_card:
		_rub_card.rotation = 0.0

	# Tactile 3-Ring Star-Lock Dial subtle psychosis styling (keeps all rings & glyphs 100% readable)
	if _star_card and _star_overlay.visible:
		_star_card.pivot_offset = _star_card.size * 0.5
		_star_card.rotation = lerpf(_star_card.rotation, -tilt_rad * 0.50, clampf(delta * 5.0, 0.0, 1.0))
		if _star_style:
			_star_style.border_color = border_col
			_star_style.bg_color = Color(0.08, 0.076, 0.068, 0.98).lerp(Color(0.095, 0.055, 0.055, 0.98), strain * 0.58)
		_apply_header_echo(_star_head, strain, tier)
		if _star_dial:
			_star_dial.tick_anim(delta, strain)
		if _star_whisper:
			_star_whisper.visible = tier >= 1
			if tier >= 1:
				var swidx := (int(floor(_psy_time / 8.5)) + 3) % MARGINALIA_WHISPERS.size()
				_star_whisper.text = MARGINALIA_WHISPERS[swidx]
				_star_whisper.modulate.a = 0.50 + 0.35 * strain
	elif _star_card:
		_star_card.rotation = 0.0


func _apply_header_echo(lbl: Label, strain: float, tier: int) -> void:
	if not lbl:
		return
	if tier >= 2:
		var ox := roundi(sin(_psy_time * 2.4) * (1.5 + strain * 1.5))
		var oy := roundi(cos(_psy_time * 1.9) * (1.0 + strain))
		lbl.add_theme_color_override("font_shadow_color", Color(0.85, 0.16, 0.14, 0.32 + 0.25 * strain))
		lbl.add_theme_constant_override("shadow_offset_x", ox if ox != 0 else 1)
		lbl.add_theme_constant_override("shadow_offset_y", oy)
	else:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 0)


func _card_style(border_col: Color = COL_BRASS, bg_col: Color = Color(0.08, 0.075, 0.065, 0.97)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb


func _btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _style_button(btn: Button, danger: bool = false, accent_cyan: bool = false) -> void:
	var bc := COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_BRASS)
	var bg := Color(0.08, 0.14, 0.16, 0.96) if accent_cyan else Color(0.14, 0.12, 0.09, 0.95)
	btn.add_theme_stylebox_override("normal", _btn_style(bg, bc))
	btn.add_theme_stylebox_override("hover", _btn_style(bc, COL_BRASS_HI))
	btn.add_theme_stylebox_override("pressed", _btn_style(bc.darkened(0.2), COL_BRASS_HI))
	btn.add_theme_color_override("font_color", COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_SNOW))
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04))


func _main_game() -> MainGame:
	return get_tree().current_scene as MainGame


func _build_title() -> void:
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_title_overlay.color = Color(0.02, 0.025, 0.03, 0.64)
	add_child(_title_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_title_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(588, 0)
	vbox.add_theme_constant_override("separation", 10)
	center.add_child(vbox)

	var eye := Label.new()
	eye.text = "MISKATONIC UNIVERSITY · DEPT. OF GEOLOGY · 1931 · NATIVE v%s" % GameState.VERSION
	eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eye.add_theme_font_size_override("font_size", 11)
	eye.add_theme_color_override("font_color", COL_BRASS_HI)
	vbox.add_child(eye)

	var title := Label.new()
	title.text = "AT THE MOUNTAINS\nOF MADNESS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", COL_SNOW)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Descend alone past Lake's Camp into cyclopean basalt halls, sunless subterranean seas, and the shattered Violet Rim. Fire your 1931 flash camera, mantle ledges with your ice pick, and survive what stirs in the dark."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78, 0.92))
	vbox.add_child(sub)

	var seed_row := HBoxContainer.new()
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seed_row.add_theme_constant_override("separation", 8)
	vbox.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "EXPEDITION LOG:"
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.custom_minimum_size = Vector2(118, 30)
	_seed_input.max_length = 12
	_seed_input.text_submitted.connect(func(txt: String):
		GameState.is_daily_dispatch = false
		GameState.build_expedition(txt, GameState.difficulty)
		if _main_game():
			_main_game().rebuild_all()
			_main_game().start_expedition()
	)
	seed_row.add_child(_seed_input)

	var reroll := Button.new()
	reroll.text = "ROLL SEED"
	_style_button(reroll)
	reroll.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.is_daily_dispatch = false
		GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
		if _main_game():
			_main_game().rebuild_all()
	)
	seed_row.add_child(reroll)

	_btn_daily = Button.new()
	_btn_daily.text = "DAILY DISPATCH (%s)" % GameState.daily_seed_code()
	_style_button(_btn_daily, false, true)
	_btn_daily.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if _main_game():
			_main_game().start_daily_dispatch()
	)
	seed_row.add_child(_btn_daily)

	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 10)
	vbox.add_child(diff_row)

	_btn_std = Button.new()
	_btn_std.text = "EXPEDITION"
	_style_button(_btn_std)
	_btn_std.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.build_expedition(_seed_input.text, "standard")
		if _main_game():
			_main_game().rebuild_all()
	)
	diff_row.add_child(_btn_std)

	_btn_hard = Button.new()
	_btn_hard.text = "POLAR GALE (HARD)"
	_style_button(_btn_hard, true)
	_btn_hard.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.build_expedition(_seed_input.text, "hard")
		if _main_game():
			_main_game().rebuild_all()
	)
	diff_row.add_child(_btn_hard)

	var mut_row := HBoxContainer.new()
	mut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mut_row.add_theme_constant_override("separation", 8)
	vbox.add_child(mut_row)

	var mut_lbl := Label.new()
	mut_lbl.text = "MUTATORS:"
	mut_lbl.add_theme_font_size_override("font_size", 11)
	mut_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	mut_row.add_child(mut_lbl)

	_mutator_btns.clear()
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		var mb := Button.new()
		mb.text = String(m_def["short"])
		mb.tooltip_text = String(m_def["desc"])
		mb.add_theme_font_size_override("font_size", 11)
		_style_button(mb)
		var captured_key: String = m_key
		mb.pressed.connect(func():
			AudioEngine.play_sfx("brass")
			GameState.toggle_mutator(captured_key)
			GameState.build_expedition(_seed_input.text, GameState.difficulty)
			if _main_game():
				_main_game().rebuild_all()
		)
		mut_row.add_child(mb)
		_mutator_btns[m_key] = mb

	_mutator_hint_lbl = Label.new()
	_mutator_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mutator_hint_lbl.add_theme_font_size_override("font_size", 11)
	_mutator_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.80))
	vbox.add_child(_mutator_hint_lbl)

	var start_wrap := HBoxContainer.new()
	start_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	start_wrap.add_theme_constant_override("separation", 12)
	vbox.add_child(start_wrap)

	_btn_resume = Button.new()
	_btn_resume.text = "  RESUME EXPEDITION  "
	_btn_resume.add_theme_font_size_override("font_size", 15)
	_btn_resume.add_theme_stylebox_override("normal", _btn_style(Color(0.08, 0.14, 0.16, 0.96), COL_CYAN))
	_btn_resume.add_theme_stylebox_override("hover", _btn_style(COL_CYAN, COL_SNOW))
	_btn_resume.add_theme_stylebox_override("pressed", _btn_style(COL_CYAN.darkened(0.25), COL_SNOW))
	_btn_resume.add_theme_color_override("font_color", COL_CYAN)
	_btn_resume.add_theme_color_override("font_hover_color", Color(0.05, 0.06, 0.07))
	_btn_resume.visible = false
	_btn_resume.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if _main_game():
			_main_game().resume_saved_expedition()
	)
	start_wrap.add_child(_btn_resume)

	var start_btn := Button.new()
	start_btn.text = "  BEGIN DESCENT  "
	start_btn.add_theme_font_size_override("font_size", 16)
	_style_button(start_btn)
	start_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.is_daily_dispatch = false
		var typed := GameState.normalize_seed(_seed_input.text)
		if typed != GameState.seed_code:
			GameState.build_expedition(typed, GameState.difficulty)
			if _main_game():
				_main_game().rebuild_all()
		if _main_game():
			_main_game().start_expedition()
	)
	start_wrap.add_child(start_btn)

	var legend := Label.new()
	legend.text = "A/D: Run · W/Up: Jump & Mantle · S/SHIFT: Crouch & Slide · SPACE: Dash · X: Pick · V: 1931 Flash Camera\nE: Interact & Workbench · Hold F/C: Aim Flare/Charge · Q: Flask · L: Lamp · R: Radio · TAB: Journal"
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 11)
	legend.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72, 0.78))
	vbox.add_child(legend)


func sync_title_controls() -> void:
	if _seed_input:
		_seed_input.text = GameState.seed_code
	if _btn_daily:
		_btn_daily.text = "DAILY DISPATCH (%s)" % GameState.daily_seed_code()
	if _btn_std and _btn_hard:
		_btn_std.modulate = Color.WHITE if GameState.difficulty == "standard" else Color(0.65, 0.65, 0.65)
		_btn_hard.modulate = Color.WHITE if GameState.difficulty == "hard" else Color(0.65, 0.65, 0.65)
	var active_descs: Array[String] = []
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var active := GameState.is_mutator_active(m_key)
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		if _mutator_btns.has(m_key):
			var mb: Button = _mutator_btns[m_key]
			mb.text = ("✓ " if active else "") + String(m_def["short"])
			_style_button(mb, active)
			mb.modulate = Color.WHITE if active else Color(0.74, 0.72, 0.68)
		if active:
			active_descs.append(String(m_def["desc"]))
	if _mutator_hint_lbl:
		if active_descs.is_empty():
			_mutator_hint_lbl.text = "Optional Mutators: Polar Night (0% daylight) · Shattered Mind (35% San) · Resonant Halls (+45% Echo)"
			_mutator_hint_lbl.add_theme_color_override("font_color", Color(0.80, 0.76, 0.68, 0.72))
		else:
			_mutator_hint_lbl.text = "ACTIVE: " + "   |   ".join(active_descs)
			_mutator_hint_lbl.add_theme_color_override("font_color", COL_FLARE_HI)
	if _btn_resume:
		var sum := GameState.get_saved_run_summary()
		if not sum.is_empty():
			var ch := int(sum["chapter"])
			var ch_rom := "III" if ch == 3 else ("II" if ch == 2 else "I")
			var prog := "MURALS %d/3" % int(sum["murals"])
			if ch == 3:
				prog = "PYLONS %d/3" % int(sum.get("pylons", 0))
			elif ch == 2:
				prog = "BEACONS %d/3" % int(sum["beacons"])
			_btn_resume.text = "  RESUME %s · CH %s (%s)  " % [String(sum["seed_code"]), ch_rom, prog]
			_btn_resume.visible = true
		else:
			_btn_resume.visible = false


func show_title() -> void:
	if _title_overlay:
		sync_title_controls()
		_title_overlay.visible = true


func hide_title() -> void:
	if _title_overlay:
		_title_overlay.visible = false


func _build_chapter_card() -> void:
	_chapter_card = ColorRect.new()
	_chapter_card.set_anchors_preset(PRESET_FULL_RECT)
	_chapter_card.color = Color(0.02, 0.06, 0.08, 0.94)
	_chapter_card.visible = false
	add_child(_chapter_card)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_chapter_card.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	_chap_eyebrow = Label.new()
	_chap_eyebrow.text = "CHAPTER II"
	_chap_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_eyebrow.add_theme_font_size_override("font_size", 13)
	_chap_eyebrow.add_theme_color_override("font_color", COL_CYAN)
	vb.add_child(_chap_eyebrow)

	_chap_title = Label.new()
	_chap_title.text = "THE SUBTERRANEAN SEA"
	_chap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_title.add_theme_font_size_override("font_size", 36)
	_chap_title.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
	vb.add_child(_chap_title)

	_chap_triptych = _MignolaTriptychPanel.new()
	_chap_triptych.custom_minimum_size = Vector2(576, 152)
	_chap_triptych.set_story("chapter_2")
	vb.add_child(_chap_triptych)

	_chap_sub = Label.new()
	_chap_sub.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
	_chap_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_sub.add_theme_font_size_override("font_size", 14)
	_chap_sub.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 0.88))
	vb.add_child(_chap_sub)


func show_chapter_card() -> void:
	if not _chapter_card:
		return
	if GameState.chapter == 3:
		_chapter_card.color = Color(0.03, 0.02, 0.06, 0.95)
		_chap_eyebrow.text = "CHAPTER III · BEYOND THE WESTERN MIRAGE"
		_chap_eyebrow.add_theme_color_override("font_color", COL_VIOLET)
		_chap_title.text = "THE VIOLET RIM"
		_chap_title.add_theme_color_override("font_color", Color(0.95, 0.92, 0.99))
		_chap_sub.text = "Shattered cyclopean sky-bridges facing a colossal black mountain range veiled in violet lightning."
		_chap_sub.add_theme_color_override("font_color", Color(0.86, 0.80, 0.94, 0.90))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_3")
	elif GameState.chapter == 2:
		_chapter_card.color = Color(0.02, 0.06, 0.08, 0.94)
		_chap_eyebrow.text = "CHAPTER II · BENEATH THE FIVE-POINTED VALVE"
		_chap_eyebrow.add_theme_color_override("font_color", COL_CYAN)
		_chap_title.text = "THE SUBTERRANEAN SEA"
		_chap_title.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
		_chap_sub.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
		_chap_sub.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 0.88))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_2")
	else:
		_chapter_card.color = Color(0.02, 0.03, 0.04, 0.94)
		_chap_eyebrow.text = "CHAPTER I · MISKATONIC EXPEDITION"
		_chap_eyebrow.add_theme_color_override("font_color", COL_BRASS_HI)
		_chap_title.text = "THE NAMELESS CITADEL"
		_chap_title.add_theme_color_override("font_color", COL_SNOW)
		_chap_sub.text = "Fifty million years of frozen five-pointed masonry above Lake's silenced camp."
		_chap_sub.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76, 0.88))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_1")
	_chapter_card.visible = true


func hide_chapter_card() -> void:
	if _chapter_card:
		_chapter_card.visible = false


func get_chapter_triptych_story() -> String:
	return _chap_triptych.story_key if _chap_triptych else ""


func get_ending_triptych_story() -> String:
	return _end_triptych.story_key if _end_triptych else ""


func select_journal_tab(tab_idx: int) -> void:
	if _tab_container:
		_tab_container.current_tab = clampi(tab_idx, 0, _tab_container.get_tab_count() - 1)


func get_displayed_plate_count() -> int:
	if not _plates_vbox:
		return 0
	var cnt := 0
	for c in _plates_vbox.get_children():
		if c is PanelContainer:
			cnt += 1
	return cnt


func begin_rebind_action(action: String) -> void:
	_listening_action = action
	AudioEngine.play_sfx("brass", -6.0)
	_refresh_rebind_buttons()


func _refresh_rebind_buttons() -> void:
	for item in GameState.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		if _rebind_btns.has(act):
			var btn: Button = _rebind_btns[act]
			var listening := (_listening_action == act)
			btn.text = "PRESS KEY / PAD..." if listening else GameState.get_action_binding_label(act)
			_style_button(btn, listening, not listening and (GameState.custom_keybinds.has(act) or GameState.custom_joybinds.has(act)))
	if _rebind_status_lbl:
		if _listening_action != "":
			_rebind_status_lbl.text = "LISTENING FOR '%s' — Press any Key or Gamepad Button ([ESC] cancels)..." % _listening_action.to_upper()
			_rebind_status_lbl.add_theme_color_override("font_color", COL_FLARE_HI)
		else:
			_rebind_status_lbl.text = "REBINDABLE CONTROLS — Click any binding to remap Keyboard or Gamepad:"
			_rebind_status_lbl.add_theme_color_override("font_color", COL_BRASS_HI)


func _build_journal() -> void:
	_journal_overlay = ColorRect.new()
	_journal_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_journal_overlay.color = Color(0.02, 0.025, 0.03, 0.82)
	_journal_overlay.visible = false
	add_child(_journal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_journal_overlay.add_child(center)

	_journal_card = PanelContainer.new()
	_journal_card.custom_minimum_size = Vector2(692, 504)
	_journal_style = _card_style()
	_journal_card.add_theme_stylebox_override("panel", _journal_style)
	center.add_child(_journal_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_journal_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_journal_head = Label.new()
	_journal_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_head.add_theme_font_size_override("font_size", 15)
	_journal_head.add_theme_color_override("font_color", COL_BRASS_HI)
	top.add_child(_journal_head)

	_journal_close_btn = Button.new()
	_journal_close_btn.text = "CLOSE [TAB]"
	_style_button(_journal_close_btn)
	_journal_close_btn.pressed.connect(func(): toggle_journal(false))
	top.add_child(_journal_close_btn)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tab_container)

	# Tab 1: Status & Seals
	var status_tab := VBoxContainer.new()
	status_tab.name = "Status & Seals"
	status_tab.add_theme_constant_override("separation", 12)
	_tab_container.add_child(status_tab)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", COL_SNOW)
	status_tab.add_child(_status_label)

	_seals_label = Label.new()
	_seals_label.add_theme_font_size_override("font_size", 14)
	_seals_label.add_theme_color_override("font_color", COL_CYAN)
	status_tab.add_child(_seals_label)

	# Tab 2: Field Notes
	var notes_scroll := ScrollContainer.new()
	notes_scroll.name = "Field Notes"
	_tab_container.add_child(notes_scroll)
	_notes_vbox = VBoxContainer.new()
	_notes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_vbox.add_theme_constant_override("separation", 8)
	notes_scroll.add_child(_notes_vbox)

	# Tab 3: Photographic Plates (1931 Folding Bellows Flash Archive)
	var plates_tab := VBoxContainer.new()
	plates_tab.name = "Photographic Plates"
	plates_tab.add_theme_constant_override("separation", 8)
	_tab_container.add_child(plates_tab)

	_plates_summary_lbl = Label.new()
	_plates_summary_lbl.add_theme_font_size_override("font_size", 12)
	_plates_summary_lbl.add_theme_color_override("font_color", COL_CYAN)
	plates_tab.add_child(_plates_summary_lbl)

	var plates_scroll := ScrollContainer.new()
	plates_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plates_tab.add_child(plates_scroll)
	_plates_vbox = VBoxContainer.new()
	_plates_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plates_vbox.add_theme_constant_override("separation", 8)
	plates_scroll.add_child(_plates_vbox)

	# Tab 4: Controls & Settings (Volume, Ink Outline Weight Slider & Rebindable Controls)
	var ctrl_scroll := ScrollContainer.new()
	ctrl_scroll.name = "Controls & Settings"
	_tab_container.add_child(ctrl_scroll)

	var ctrl_tab := VBoxContainer.new()
	ctrl_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_theme_constant_override("separation", 10)
	ctrl_scroll.add_child(ctrl_tab)

	var sliders_row := HBoxContainer.new()
	sliders_row.add_theme_constant_override("separation", 18)
	ctrl_tab.add_child(sliders_row)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	sliders_row.add_child(vol_row)
	var vl := Label.new()
	vl.text = "VOLUME:"
	vl.add_theme_font_size_override("font_size", 12)
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.value = GameState.volume * 100.0
	_vol_slider.custom_minimum_size = Vector2(130, 20)
	_vol_slider.value_changed.connect(func(v: float):
		GameState.volume = clampf(v / 100.0, 0.0, 1.0)
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		_vol_label.text = "%d%%" % roundi(v)
	)
	vol_row.add_child(_vol_slider)
	_vol_label = Label.new()
	_vol_label.custom_minimum_size = Vector2(38, 0)
	_vol_label.add_theme_font_size_override("font_size", 12)
	_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)
	vol_row.add_child(_vol_label)

	var out_row := HBoxContainer.new()
	out_row.add_theme_constant_override("separation", 8)
	sliders_row.add_child(out_row)
	var ol := Label.new()
	ol.text = "INK OUTLINE WEIGHT:"
	ol.add_theme_font_size_override("font_size", 12)
	out_row.add_child(ol)
	_outline_slider = HSlider.new()
	_outline_slider.min_value = 0.0
	_outline_slider.max_value = 150.0
	_outline_slider.step = 5.0
	_outline_slider.value = GameState.outline_scale * 100.0
	_outline_slider.custom_minimum_size = Vector2(136, 20)
	_outline_slider.value_changed.connect(func(v: float):
		GameState.set_outline_scale(v / 100.0)
		_outline_label.text = "%d%%" % roundi(v)
	)
	out_row.add_child(_outline_slider)
	_outline_label = Label.new()
	_outline_label.custom_minimum_size = Vector2(42, 0)
	_outline_label.add_theme_font_size_override("font_size", 12)
	_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	out_row.add_child(_outline_label)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", 8)
	ctrl_tab.add_child(btn_bar)

	var fs_btn := Button.new()
	fs_btn.text = "FULLSCREEN"
	fs_btn.add_theme_font_size_override("font_size", 11)
	_style_button(fs_btn)
	fs_btn.pressed.connect(func():
		var mode := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	btn_bar.add_child(fs_btn)

	var reset_binds_btn := Button.new()
	reset_binds_btn.text = "RESET DEFAULT BINDS"
	reset_binds_btn.add_theme_font_size_override("font_size", 11)
	_style_button(reset_binds_btn)
	reset_binds_btn.pressed.connect(func():
		_listening_action = ""
		AudioEngine.play_sfx("brass")
		GameState.reset_default_keybinds()
		_refresh_rebind_buttons()
	)
	btn_bar.add_child(reset_binds_btn)

	var save_btn := Button.new()
	save_btn.text = "SAVE EXPEDITION & TITLE"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.add_theme_font_size_override("font_size", 11)
	_style_button(save_btn, false, true)
	save_btn.pressed.connect(func():
		if _main_game():
			_main_game().save_and_return_to_title()
	)
	btn_bar.add_child(save_btn)

	_rebind_status_lbl = Label.new()
	_rebind_status_lbl.text = "REBINDABLE CONTROLS — Click any binding to remap Keyboard or Gamepad:"
	_rebind_status_lbl.add_theme_font_size_override("font_size", 11)
	_rebind_status_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	ctrl_tab.add_child(_rebind_status_lbl)

	var bind_grid := GridContainer.new()
	bind_grid.columns = 2
	bind_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_grid.add_theme_constant_override("h_separation", 18)
	bind_grid.add_theme_constant_override("v_separation", 5)
	ctrl_tab.add_child(bind_grid)

	_rebind_btns.clear()
	for item in GameState.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 6)

		var al := Label.new()
		al.text = String(item["label"])
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		al.add_theme_color_override("font_color", COL_SNOW)
		cell.add_child(al)

		var rb := Button.new()
		rb.custom_minimum_size = Vector2(138, 26)
		rb.add_theme_font_size_override("font_size", 11)
		rb.text = GameState.get_action_binding_label(act)
		_style_button(rb)
		var captured_act: String = act
		rb.pressed.connect(func(): begin_rebind_action(captured_act))
		cell.add_child(rb)
		_rebind_btns[act] = rb
		bind_grid.add_child(cell)

	var stick_note := Label.new()
	stick_note.text = "Twin-Stick Aiming: Hold [F / RB] Flare or [C / RT] Charge and steer trajectory with Mouse, W/A/S/D, or Gamepad Right Stick."
	stick_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stick_note.add_theme_font_size_override("font_size", 11)
	stick_note.add_theme_color_override("font_color", Color(0.80, 0.77, 0.70, 0.80))
	ctrl_tab.add_child(stick_note)

	_journal_whisper = Label.new()
	_journal_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_journal_whisper.add_theme_font_size_override("font_size", 11)
	_journal_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_journal_whisper.visible = false
	vb.add_child(_journal_whisper)

	_archive_label = Label.new()
	_archive_label.add_theme_font_size_override("font_size", 12)
	_archive_label.add_theme_color_override("font_color", COL_BRASS_HI)
	vb.add_child(_archive_label)


func toggle_journal(force = null) -> void:
	if not GameState.started or GameState.ended:
		return
	var next: bool = (not GameState.journal_open) if force == null else bool(force)
	if next != GameState.journal_open:
		AudioEngine.play_sfx("paper")
		if next and get_psychosis_tier() >= 2:
			AudioEngine.play_sfx("pipe_beckon", -22.0, 0.94)
	if not next:
		_listening_action = ""
	GameState.journal_open = next
	_journal_overlay.visible = next
	if next:
		toggle_radio(false)
		close_mural_rubbing()
		close_star_lock()
		close_log()
		_refresh_journal_content()


func _refresh_journal_content() -> void:
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_tag := (" · " + " + ".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	_base_journal_head = "FIELD JOURNAL · SEED %s · %s%s" % [GameState.seed_code, d_lbl, mut_tag]
	_journal_head.text = _base_journal_head
	var stealth_txt := "LOW ARCH" if GameState.in_low_tunnel else ("CONCEALED" if GameState.hidden_full else ("ALCOVE" if GameState.hidden else "EXPOSED"))
	var lit_b := 0
	for b in GameState.beacons:
		if b["lit"]:
			lit_b += 1
	var att_p := 0
	for p in GameState.survey_pylons:
		if bool(p["attuned"]):
			att_p += 1
	var obj := "Murals: %d / 3" % GameState.murals_decoded.size()
	if GameState.chapter == 3:
		obj = "Astral Pylons: %d / 3" % att_p
	elif GameState.chapter == 2:
		obj = "Beacons: %d / 3" % lit_b
	var pick_lbl := "Tempered Ice Pick" if (GameState.has_pickaxe and GameState.pick_tempered) else ("Ice Pick" if GameState.has_pickaxe else "Fists")
	_status_label.text = "Heat: %d%%    |    Sanity: %d%%    |    Stealth: %s    |    Surface: %s\nInsight: %d%%    |    Echo: %d%%    |    Battery: %d%%    |    Flashbulbs [V]: %d\nFlares: %d / 5    |    Thermite: %d    |    Flasks: %d    |    Charges: %d\nTool: %s    |    %s    |    Severed: %d    |    Clashes: %d" % [
		roundi(GameState.heat), roundi(GameState.sanity), stealth_txt, GameState.current_surface.to_upper(),
		roundi(GameState.insight), roundi(GameState.echo), roundi(GameState.battery), GameState.flashbulbs,
		GameState.flares, GameState.thermite_flares, GameState.flasks, GameState.charges,
		pick_lbl, obj, GameState.kills, GameState.creature_clashes,
	]
	var rom := ["I", "II", "III"]
	var s_parts: Array[String] = []
	for i in range(3):
		var g: String = GameState.known_glyphs[i]
		s_parts.append("%s: %s" % [rom[i], g if g != "" else "???"])
	_seals_label.text = "STAR LOCK SEALS:   " + "   ·   ".join(s_parts)

	if _outline_slider and _outline_label:
		_outline_slider.set_value_no_signal(GameState.outline_scale * 100.0)
		_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	_refresh_rebind_buttons()

	for c in _notes_vbox.get_children():
		c.queue_free()

	# At Tier 2–3 Sanity, inject a subtle phantom entry written "in your own handwriting"
	var tier := get_psychosis_tier()
	_phantom_note_present = tier >= 2
	if _phantom_note_present:
		var pp := PanelContainer.new()
		pp.add_theme_stylebox_override("panel", _card_style(COL_BLOOD_BRASS, Color(0.10, 0.04, 0.04, 0.92)))
		var pvb := VBoxContainer.new()
		pp.add_child(pvb)
		var ph := Label.new()
		ph.text = "UNCATALOGED ENTRY  [HANDWRITING MATCHES YOUR OWN]"
		ph.add_theme_color_override("font_color", COL_FLARE_HI)
		ph.add_theme_font_size_override("font_size", 11)
		pvb.add_child(ph)
		var pb := Label.new()
		var p_idx := GameState.hash_seed(GameState.seed_code) % PHANTOM_NOTES.size()
		pb.text = PHANTOM_NOTES[p_idx]
		pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pb.add_theme_font_size_override("font_size", 12)
		pb.add_theme_color_override("font_color", Color(0.92, 0.78, 0.74, 0.92))
		pvb.add_child(pb)
		_notes_vbox.add_child(pp)

	if GameState.journal_notes.is_empty() and not _phantom_note_present:
		var empty := Label.new()
		empty.text = "No expedition notes or mural transcriptions recorded yet."
		empty.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66, 0.65))
		_notes_vbox.add_child(empty)
	else:
		for n in GameState.journal_notes:
			var p := PanelContainer.new()
			var nkind := String(n["kind"])
			var bcol := COL_CYAN if nkind == "mural" else (Color(0.84, 0.88, 0.95) if nkind == "photo" else COL_BRASS)
			p.add_theme_stylebox_override("panel", _card_style(bcol, Color(0.06, 0.055, 0.05, 0.9)))
			var nv := VBoxContainer.new()
			p.add_child(nv)
			var nh := Label.new()
			nh.text = "%s  [%s]" % [n["title"], n["tag"]] if String(n["tag"]) != "" else String(n["title"])
			nh.add_theme_color_override("font_color", bcol)
			nh.add_theme_font_size_override("font_size", 12)
			nv.add_child(nh)
			var nb := Label.new()
			nb.text = String(n["text"])
			nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nb.add_theme_font_size_override("font_size", 12)
			nb.add_theme_color_override("font_color", COL_SNOW)
			nv.add_child(nb)
			_notes_vbox.add_child(p)

	var arch := GameState.load_archive()
	var plates: Array = arch.get("plates", [])
	if _plates_summary_lbl:
		_plates_summary_lbl.text = "1931 SILVER-GELATIN ARCHIVE · %d / %d PLATES EXPOSED — Press [V] to fire magnesium flash & stun predators." % [plates.size(), GameState.PLATES_TOTAL]
	if _plates_vbox:
		for c in _plates_vbox.get_children():
			c.queue_free()
		if plates.is_empty():
			var p_empty := Label.new()
			p_empty.text = "No photographic plates exposed yet.\n\nPress [V] with your 1931 Folding Bellows Camera near the Ski-Plane Wreck, Thawed Specimen, Basalt Reliefs, Five-Pointed Gate, Awakened Elder Thing, Shoggoth, Predator Clash, Sea Beacons, or Violet Rim Pylons."
			p_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			p_empty.add_theme_font_size_override("font_size", 12)
			p_empty.add_theme_color_override("font_color", Color(0.78, 0.76, 0.70, 0.75))
			_plates_vbox.add_child(p_empty)
		else:
			for i in range(plates.size() - 1, -1, -1):
				var pd: Dictionary = plates[i]
				var pcard := PanelContainer.new()
				pcard.add_theme_stylebox_override("panel", _card_style(Color(0.74, 0.78, 0.84, 0.88), Color(0.055, 0.058, 0.066, 0.96)))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 14)
				pcard.add_child(row)

				var art := _PhotoPlateArt.new()
				art.custom_minimum_size = Vector2(132, 82)
				art.motif = String(pd.get("motif", "mural"))
				art.plate_id = String(pd.get("id", ""))
				row.add_child(art)

				var meta_vb := VBoxContainer.new()
				meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				meta_vb.add_theme_constant_override("separation", 4)
				row.add_child(meta_vb)

				var pt := Label.new()
				pt.text = "%s   [LOG %s · 1931 GELATIN PLATE]" % [String(pd.get("title", "EXPOSED PLATE")), String(pd.get("seed", GameState.seed_code))]
				pt.add_theme_font_size_override("font_size", 12)
				pt.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99))
				meta_vb.add_child(pt)

				var pc := Label.new()
				pc.text = String(pd.get("caption", ""))
				pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				pc.add_theme_font_size_override("font_size", 12)
				pc.add_theme_color_override("font_color", Color(0.84, 0.85, 0.82))
				meta_vb.add_child(pc)

				_plates_vbox.add_child(pcard)

	var best_txt := "%ds" % int(arch["best_sec"]) if int(arch["best_sec"]) > 0 else "—"
	_archive_label.text = "ARCHIVE · ENDINGS: %d / %d   ·   PLATES: %d / %d   ·   CLEARED: %d   ·   SEVERED: %d   ·   BEST: %s" % [
		(arch["endings"] as Array).size(), GameState.ENDINGS_TOTAL, plates.size(), GameState.PLATES_TOTAL, int(arch["cleared"]), int(arch["kills"]), best_txt
	]


func _build_radio() -> void:
	_radio_overlay = ColorRect.new()
	_radio_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_radio_overlay.color = Color(0.02, 0.025, 0.03, 0.84)
	_radio_overlay.visible = false
	add_child(_radio_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_radio_overlay.add_child(center)

	_radio_card = PanelContainer.new()
	_radio_card.custom_minimum_size = Vector2(490, 320)
	_radio_style = _card_style(COL_BRASS, Color(0.10, 0.09, 0.08, 0.98))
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
	_radio_head.add_theme_color_override("font_color", COL_BRASS_HI)
	top.add_child(_radio_head)
	_radio_close_btn = Button.new()
	_radio_close_btn.text = "CLOSE [ESC]"
	_style_button(_radio_close_btn)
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
	_radio_bands_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	vb.add_child(_radio_bands_lbl)


func toggle_radio(force = null) -> void:
	if not GameState.started or GameState.ended:
		return
	var next: bool = (not GameState.radio_open) if force == null else bool(force)
	if next != GameState.radio_open:
		AudioEngine.play_sfx("brass")
		if next and get_psychosis_tier() >= 2:
			AudioEngine.play_sfx("pipe_beckon", -22.0, 0.90)
	GameState.radio_open = next
	_radio_overlay.visible = next
	if next:
		toggle_journal(false)
		close_mural_rubbing()
		close_star_lock()
		close_log()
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
		_radio_readout.add_theme_color_override("font_color", COL_SNOW)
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
		_radio_readout.add_theme_color_override("font_color", COL_FLARE_HI)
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
		if get_psychosis_tier() >= 2:
			static_msg = "[STATIC] ...faint five-note breathing between the bands... Sweep the dial to lock a frequency."
		_radio_readout.text = static_msg
		_radio_readout.add_theme_color_override("font_color", Color(0.55, 0.46, 0.48) if get_psychosis_tier() >= 2 else Color(0.45, 0.52, 0.56))
		AudioEngine.set_radio_static(0.045)

	var s_txt := ("ARKHAM: %.1f" % float(GameState.radio_freqs["ship"])) if bool(GameState.radio_used["ship"]) else "ARKHAM: SCAN"
	var l_txt := ("LAKE: %.1f" % float(GameState.radio_freqs["lake"])) if bool(GameState.radio_used["lake"]) else "LAKE: SCAN"
	var a_txt := ("ABYSS: %.1f" % float(GameState.radio_freqs["abyss"])) if bool(GameState.radio_used["abyss"]) else "ABYSS: SCAN"
	_radio_bands_lbl.text = "%s    ·    %s    ·    %s" % [s_txt, l_txt, a_txt]


func _build_log_panel() -> void:
	_log_panel = PanelContainer.new()
	_log_panel.anchor_left = 0.16
	_log_panel.anchor_right = 0.84
	_log_panel.anchor_top = 1.0
	_log_panel.anchor_bottom = 1.0
	_log_panel.offset_top = -260
	_log_panel.offset_bottom = -22
	_log_style = _card_style(COL_BRASS, Color(0.11, 0.095, 0.075, 0.97))
	_log_panel.add_theme_stylebox_override("panel", _log_style)
	_log_panel.visible = false
	add_child(_log_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_log_panel.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	_log_title = Label.new()
	_log_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_title.add_theme_font_size_override("font_size", 15)
	_log_title.add_theme_color_override("font_color", COL_SNOW)
	head.add_child(_log_title)

	_log_tag = Label.new()
	_log_tag.add_theme_font_size_override("font_size", 11)
	_log_tag.add_theme_color_override("font_color", COL_FLARE_HI)
	head.add_child(_log_tag)

	_log_body = Label.new()
	_log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_body.add_theme_font_size_override("font_size", 13)
	_log_body.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_log_body)

	_log_choices_box = HFlowContainer.new()
	_log_choices_box.add_theme_constant_override("h_separation", 8)
	_log_choices_box.add_theme_constant_override("v_separation", 8)
	vb.add_child(_log_choices_box)

	var foot := HBoxContainer.new()
	vb.add_child(foot)
	_log_whisper = Label.new()
	_log_whisper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_whisper.add_theme_font_size_override("font_size", 11)
	_log_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_log_whisper.visible = false
	foot.add_child(_log_whisper)

	_log_hint = Label.new()
	_log_hint.text = "Press E / Enter / Esc to close"
	_log_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_log_hint.add_theme_font_size_override("font_size", 11)
	_log_hint.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66, 0.75))
	foot.add_child(_log_hint)


func open_log(title: String, body: String, tag: String, choices: Array) -> void:
	if not GameState.dialogue_open:
		AudioEngine.play_sfx("paper")
	GameState.dialogue_open = true
	_base_log_title = title
	_log_title.text = title
	_log_tag.text = tag
	_log_body.text = body
	_log_choices = choices

	for c in _log_choices_box.get_children():
		c.queue_free()

	if choices.size() > 0:
		_log_hint.visible = false
		var tier := get_psychosis_tier()
		for idx in range(choices.size()):
			var ch: Dictionary = choices[idx]
			var lbl_txt := String(ch["label"])
			if tier >= 3 and lbl_txt == "Step Back":
				lbl_txt = "Step Back (don't look)"
			var b := Button.new()
			b.text = "[%d] %s" % [idx + 1, lbl_txt]
			_style_button(b, bool(ch.get("danger", false)))
			var captured_idx := idx
			b.pressed.connect(func(): select_log_choice(captured_idx))
			_log_choices_box.add_child(b)
	else:
		_log_hint.visible = true

	_log_panel.visible = true


func close_log() -> void:
	if not GameState.dialogue_open:
		return
	GameState.dialogue_open = false
	AudioEngine.play_sfx("paper")
	_log_panel.visible = false


func has_choices() -> bool:
	return _log_choices.size() > 0


func select_log_choice(idx: int) -> bool:
	if not GameState.dialogue_open or idx < 0 or idx >= _log_choices.size():
		return false
	var ch: Dictionary = _log_choices[idx]
	AudioEngine.play_sfx("brass")
	if ch.has("action") and ch["action"] is Callable:
		(ch["action"] as Callable).call()
	else:
		close_log()
	return true


func _build_ending() -> void:
	_ending_overlay = ColorRect.new()
	_ending_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_ending_overlay.color = Color(0.02, 0.025, 0.03, 0.90)
	_ending_overlay.visible = false
	add_child(_ending_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_ending_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 440)
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_end_eyebrow = Label.new()
	_end_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_eyebrow.add_theme_font_size_override("font_size", 11)
	_end_eyebrow.add_theme_color_override("font_color", COL_BRASS_HI)
	vb.add_child(_end_eyebrow)

	_end_stamp = Label.new()
	_end_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stamp.add_theme_font_size_override("font_size", 12)
	vb.add_child(_end_stamp)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 30)
	_end_title.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_end_title)

	_end_triptych = _MignolaTriptychPanel.new()
	_end_triptych.custom_minimum_size = Vector2(572, 140)
	_end_triptych.set_story("escape")
	vb.add_child(_end_triptych)

	_end_body = Label.new()
	_end_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.add_theme_font_size_override("font_size", 13)
	_end_body.add_theme_color_override("font_color", Color(0.90, 0.87, 0.80))
	vb.add_child(_end_body)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	var replay_btn := Button.new()
	replay_btn.text = "REPLAY SAME SEED"
	_style_button(replay_btn)
	replay_btn.pressed.connect(func():
		if _main_game():
			_main_game().restart_expedition(false)
	)
	btns.add_child(replay_btn)

	var new_btn := Button.new()
	new_btn.text = "NEW RANDOM SEED"
	_style_button(new_btn)
	new_btn.pressed.connect(func():
		if _main_game():
			_main_game().restart_expedition(true)
	)
	btns.add_child(new_btn)


func _on_ending_triggered(kind: String, title: String, body: String) -> void:
	toggle_journal(false)
	toggle_radio(false)
	close_mural_rubbing()
	close_star_lock()
	close_log()
	hide_chapter_card()
	var stamps := {
		"escape": ["SURVIVED", COL_CYAN],
		"sea_true": ["WORLD UNSEALED", COL_CYAN],
		"insight": ["BEYOND THE MIRAGE", COL_VIOLET],
		"cold": ["LOST · EXPOSURE", COL_FLARE_HI],
		"madness": ["LOST · PSYCHOSIS", COL_FLARE_HI],
	}
	var st: Array = stamps.get(kind, ["FILED", COL_BRASS_HI])
	_end_stamp.text = "[ %s ]" % st[0]
	_end_stamp.add_theme_color_override("font_color", st[1])
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_txt := (" · " + "+".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	_end_eyebrow.text = "DISPATCH · LOG %s · %s%s · SEVERED %d · PLATES %d · INSIGHT %d%%" % [
		GameState.seed_code, d_lbl, mut_txt, GameState.kills, GameState.photos_taken.size(), roundi(GameState.insight)
	]
	_end_title.text = title
	_end_body.text = body
	if _end_triptych:
		_end_triptych.set_story(kind)
	_ending_overlay.visible = true


func hide_ending() -> void:
	if _ending_overlay:
		_ending_overlay.visible = false


# ── INTERACTIVE 1931 CHARCOAL MURAL RUBBING & GLYPH DECRYPTION ────────────────
func _build_mural_rubbing() -> void:
	_rub_overlay = ColorRect.new()
	_rub_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_rub_overlay.color = Color(0.02, 0.024, 0.032, 0.84)
	_rub_overlay.visible = false
	add_child(_rub_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_rub_overlay.add_child(center)

	_rub_card = PanelContainer.new()
	_rub_card.custom_minimum_size = Vector2(640, 468)
	_rub_style = _card_style(COL_BRASS, Color(0.09, 0.082, 0.070, 0.98))
	_rub_card.add_theme_stylebox_override("panel", _rub_style)
	center.add_child(_rub_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_rub_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_rub_head = Label.new()
	_rub_head.text = "BASALT RELIEF RUBBING · SEAL I"
	_rub_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rub_head.add_theme_font_size_override("font_size", 15)
	_rub_head.add_theme_color_override("font_color", COL_BRASS_HI)
	top.add_child(_rub_head)

	var back_btn := Button.new()
	back_btn.text = "STEP BACK [ESC]"
	_style_button(back_btn)
	back_btn.pressed.connect(close_mural_rubbing)
	top.add_child(back_btn)

	var instr := Label.new()
	instr.text = "Drag charcoal across the frosted relief (or press [SPACE] to sweep), then identify the carved Elder Seal."
	instr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instr.add_theme_font_size_override("font_size", 12)
	instr.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76, 0.90))
	vb.add_child(instr)

	var slate_frame := PanelContainer.new()
	var sf_style := StyleBoxFlat.new()
	sf_style.bg_color = Color(0.05, 0.055, 0.062, 1.0)
	sf_style.border_color = Color(0.55, 0.45, 0.28, 0.90)
	sf_style.set_border_width_all(2)
	sf_style.set_content_margin_all(4)
	slate_frame.add_theme_stylebox_override("panel", sf_style)
	vb.add_child(slate_frame)

	_rub_slate = _MuralRubbingSlate.new()
	_rub_slate.custom_minimum_size = Vector2(592, 224)
	_rub_slate.clarity_changed.connect(_on_rub_clarity_changed)
	slate_frame.add_child(_rub_slate)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	vb.add_child(prog_row)

	var c_lbl := Label.new()
	c_lbl.text = "CHARCOAL CLARITY"
	c_lbl.add_theme_font_size_override("font_size", 11)
	c_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	prog_row.add_child(c_lbl)

	_rub_clarity_bar = ProgressBar.new()
	_rub_clarity_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rub_clarity_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rub_clarity_bar.max_value = 100.0
	_rub_clarity_bar.show_percentage = false
	_rub_clarity_bar.custom_minimum_size = Vector2(0, 10)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.055, 0.06, 0.95)
	bar_bg.border_color = Color(0.35, 0.29, 0.19, 0.8)
	bar_bg.set_border_width_all(1)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COL_CYAN
	_rub_clarity_bar.add_theme_stylebox_override("background", bar_bg)
	_rub_clarity_bar.add_theme_stylebox_override("fill", bar_fill)
	prog_row.add_child(_rub_clarity_bar)

	var sweep_btn := Button.new()
	sweep_btn.text = "SWEEP CHARCOAL [SPACE]"
	_style_button(sweep_btn, false, true)
	sweep_btn.pressed.connect(sweep_mural_charcoal)
	prog_row.add_child(sweep_btn)

	_rub_status_lbl = Label.new()
	_rub_status_lbl.text = "Rub frost off the stone relief to reveal the incised Elder glyph."
	_rub_status_lbl.add_theme_font_size_override("font_size", 12)
	_rub_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_rub_status_lbl)

	var g_row := HBoxContainer.new()
	g_row.alignment = BoxContainer.ALIGNMENT_CENTER
	g_row.add_theme_constant_override("separation", 8)
	vb.add_child(g_row)
	for i in range(GameState.SEAL_GLYPHS.size()):
		var g_name: String = String(GameState.SEAL_GLYPHS[i])
		var gb := Button.new()
		gb.text = "[%d] %s" % [i + 1, g_name]
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(gb)
		gb.pressed.connect(guess_mural_glyph.bind(g_name))
		g_row.add_child(gb)

	_rub_whisper = Label.new()
	_rub_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rub_whisper.add_theme_font_size_override("font_size", 11)
	_rub_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_rub_whisper.visible = false
	vb.add_child(_rub_whisper)


func open_mural_rubbing(h: Dictionary, on_decoded: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	toggle_journal(false)
	toggle_radio(false)
	close_star_lock()
	close_log()
	_rub_hotspot = h
	_rub_on_decoded = on_decoded
	var m_idx: int = int(h.get("mural_idx", 0))
	var romans := ["I", "II", "III"]
	var rom: String = romans[m_idx] if m_idx < 3 else "I"
	_rub_head.text = "%s · CHARCOAL RUBBING (SEAL %s)" % [String(h.get("label", "ELDER MURAL")).to_upper(), rom]
	_rub_slate.setup(String(h.get("glyph", "STAR")), GameState.hash_seed(GameState.seed_code + String(h.get("id", ""))))
	_rub_clarity_bar.value = 0.0
	_rub_status_lbl.text = "Drag mouse across the frosted basalt (or press [SPACE] to sweep), then pick [1–5]."
	_rub_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	GameState.mural_rubbing_open = true
	_rub_overlay.visible = true
	AudioEngine.play_sfx("paper")


func close_mural_rubbing() -> void:
	if not GameState.mural_rubbing_open:
		return
	GameState.mural_rubbing_open = false
	if _rub_overlay:
		_rub_overlay.visible = false
	_rub_hotspot = {}


func sweep_mural_charcoal() -> void:
	if not GameState.mural_rubbing_open or not _rub_slate:
		return
	_rub_slate.sweep_stroke()
	AudioEngine.play_sfx("paper", -6.0)


func get_mural_clarity() -> float:
	return _rub_slate.get_clarity() if _rub_slate else 0.0


func _on_rub_clarity_changed(clarity: float) -> void:
	if _rub_clarity_bar:
		_rub_clarity_bar.value = clampf(clarity * 100.0, 0.0, 100.0)
	if clarity >= 0.55 and _rub_status_lbl:
		_rub_status_lbl.text = "Carved relief emerging clearly (%d%%) — select the matching Seal glyph [1–5]." % roundi(clarity * 100.0)
		_rub_status_lbl.add_theme_color_override("font_color", COL_CYAN)


func guess_mural_glyph(glyph: String) -> bool:
	if not GameState.mural_rubbing_open or _rub_hotspot.is_empty():
		return false
	var target_glyph: String = String(_rub_hotspot.get("glyph", ""))
	if glyph == target_glyph:
		var cb := _rub_on_decoded
		close_mural_rubbing()
		AudioEngine.play_sfx("beacon")
		if cb.is_valid():
			cb.call()
		return true
	# Wrong identification scrapes stone and emits Echo without closing the slate
	AudioEngine.play_sfx("damage")
	GameState.emit_echo(float(_rub_hotspot.get("x", GameState.player_x)), 10.0, 6.0)
	_rub_status_lbl.text = "MISMATCH: '%s' does not fit the grooves — your pick rings against basalt (+10 Echo)." % glyph
	_rub_status_lbl.add_theme_color_override("font_color", COL_FLARE_HI)
	return false


class _MuralRubbingSlate extends Control:
	signal clarity_changed(clarity: float)

	const COLS := 16
	const ROWS := 8

	var _glyph: String = "STAR"
	var _cells: PackedFloat32Array = PackedFloat32Array()
	var _dragging: bool = false
	var _sweep_idx: int = 0
	var _seed_hash: int = 0
	var _last_sfx_ms: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		_cells.resize(COLS * ROWS)
		_cells.fill(0.0)

	func setup(glyph: String, seed_hash: int) -> void:
		_glyph = glyph
		_seed_hash = seed_hash
		_sweep_idx = 0
		_dragging = false
		_cells.resize(COLS * ROWS)
		_cells.fill(0.0)
		queue_redraw()

	func get_clarity() -> float:
		if _cells.is_empty():
			return 0.0
		var sum := 0.0
		for v in _cells:
			sum += v
		return clampf(sum / float(_cells.size()), 0.0, 1.0)

	func sweep_stroke() -> void:
		# Deterministic tactile diagonal-horizontal charcoal pass for keyboard/gamepad & click button
		var pass_idx := _sweep_idx % 4
		_sweep_idx += 1
		var target_row := 1.5 + float(pass_idx) * 1.75
		for c in range(COLS):
			var wave_r := target_row + sin(float(c) * 0.45 + float(pass_idx) * 1.3) * 0.9
			_rub_grid_point(float(c) + 0.5, wave_r, 1.75, 0.72)
		# Also lightly brush center glyph zone so 2–3 sweeps give sharp recognition
		_rub_grid_point(float(COLS) * 0.5 + float(pass_idx - 1) * 1.6, float(ROWS) * 0.5, 2.3, 0.55)
		clarity_changed.emit(get_clarity())
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_rub_at_pos(event.position)
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			_rub_at_pos(event.position)
			accept_event()

	func _rub_at_pos(pos: Vector2) -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		var gx := clampf(pos.x / size.x, 0.0, 1.0) * float(COLS)
		var gy := clampf(pos.y / size.y, 0.0, 1.0) * float(ROWS)
		_rub_grid_point(gx, gy, 1.85, 0.46)
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_sfx_ms > 160:
			_last_sfx_ms = now_ms
			AudioEngine.play_sfx("paper", -12.0)
		clarity_changed.emit(get_clarity())
		queue_redraw()

	func _rub_grid_point(gx: float, gy: float, radius: float, strength: float) -> void:
		for r in range(ROWS):
			for c in range(COLS):
				var dx := (float(c) + 0.5) - gx
				var dy := (float(r) + 0.5) - gy
				var d := sqrt(dx * dx + dy * dy)
				if d <= radius:
					var falloff := 1.0 - (d / radius) * 0.65
					var idx := r * COLS + c
					_cells[idx] = clampf(_cells[idx] + strength * falloff, 0.0, 1.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return

		# 1. Dark basalt slate backing + subtle carved 5-sided architectural border lines
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.065, 0.075, 1.0), true)
		var margin := 14.0
		var frame_pts := PackedVector2Array([
			Vector2(margin + 18.0, margin),
			Vector2(w - margin - 18.0, margin),
			Vector2(w - margin, margin + 22.0),
			Vector2(w - margin, h - margin),
			Vector2(margin, h - margin),
			Vector2(margin, margin + 22.0),
			Vector2(margin + 18.0, margin),
		])
		draw_polyline(frame_pts, Color(0.32, 0.28, 0.21, 0.55), 1.5, true)

		# 2. Procedural 1931 engraved basalt chisel marks & Elder relief glyph in the center
		var cx := w * 0.5
		var cy := h * 0.52
		var rad := minf(w * 0.22, h * 0.36)
		_draw_carved_glyph(Vector2(cx, cy), rad)

		# Subtle flanking Elder dot-work & surveyor scale ticks
		for s in [-1.0, 1.0]:
			var sx: float = cx + float(s) * (rad + 76.0)
			draw_line(Vector2(sx, margin + 24.0), Vector2(sx, h - margin - 24.0), Color(0.28, 0.36, 0.40, 0.35), 1.0)
			for k in range(5):
				var ty := lerpf(margin + 36.0, h - margin - 36.0, float(k) / 4.0)
				draw_line(Vector2(sx - 8.0, ty), Vector2(sx + 8.0, ty), Color(0.45, 0.62, 0.66, 0.45), 1.5)

		# 3. Frost & unrubbed vellum overlay grid — rubbing scrapes away rime and deposits dark charcoal
		var cw := w / float(COLS)
		var ch := h / float(ROWS)
		for r in range(ROWS):
			for c in range(COLS):
				var rub := _cells[r * COLS + c]
				var cell_rect := Rect2(Vector2(float(c) * cw, float(r) * ch), Vector2(cw + 0.8, ch + 0.8))
				var n := float(((c * 73 + r * 137 + _seed_hash) & 31)) / 31.0
				if rub < 0.96:
					var frost_alpha := clampf((1.0 - rub) * (0.90 + 0.08 * n), 0.0, 0.98)
					var frost_col := Color(0.76 - 0.10 * n, 0.81 - 0.08 * n, 0.83 - 0.06 * n, frost_alpha)
					draw_rect(cell_rect, frost_col, true)
					# Hand-hatched rime / parchment grain lines
					if frost_alpha > 0.25:
						var p0 := cell_rect.position + Vector2(3.0, ch * (0.25 + 0.5 * n))
						var p1 := cell_rect.position + Vector2(cw - 3.0, ch * (0.75 - 0.4 * n))
						draw_line(p0, p1, Color(0.92, 0.95, 0.96, frost_alpha * 0.35), 1.0)
				if rub > 0.12:
					# Charcoal graphite dust along rubbed ridges
					var grain_a := minf(rub, 1.0) * (0.14 + 0.10 * n)
					var g0 := cell_rect.position + Vector2(2.0, 2.0 + n * (ch - 4.0))
					var g1 := cell_rect.position + Vector2(cw - 2.0, ch - 2.0 - n * (ch - 4.0))
					draw_line(g0, g1, Color(0.05, 0.05, 0.06, grain_a), 1.5)

		# 4. Crisp vellum corner brackets
		var corner_col := Color(0.72, 0.58, 0.34, 0.85)
		draw_line(Vector2(6, 6), Vector2(22, 6), corner_col, 2.0)
		draw_line(Vector2(6, 6), Vector2(6, 22), corner_col, 2.0)
		draw_line(Vector2(w - 6, 6), Vector2(w - 22, 6), corner_col, 2.0)
		draw_line(Vector2(w - 6, 6), Vector2(w - 6, 22), corner_col, 2.0)
		draw_line(Vector2(6, h - 6), Vector2(22, h - 6), corner_col, 2.0)
		draw_line(Vector2(6, h - 6), Vector2(6, h - 22), corner_col, 2.0)
		draw_line(Vector2(w - 6, h - 6), Vector2(w - 22, h - 6), corner_col, 2.0)
		draw_line(Vector2(w - 6, h - 6), Vector2(w - 6, h - 22), corner_col, 2.0)

	func _draw_carved_glyph(center: Vector2, r: float) -> void:
		var glow := Color(0.61, 0.90, 0.93, 0.42)
		var ink := Color(0.93, 0.92, 0.86, 0.96)
		var shadow := Color(0.02, 0.02, 0.03, 0.85)

		match _glyph:
			"STAR":
				# Five-pointed Elder Star with inner pentagon & five-fold center dot
				var outer := PackedVector2Array()
				var star_pts := PackedVector2Array()
				for i in range(5):
					var ang := -PI * 0.5 + float(i) * TAU / 5.0
					outer.append(center + Vector2(cos(ang), sin(ang)) * r)
				for i in range(6):
					var idx := (i * 2) % 5
					star_pts.append(outer[idx])
				draw_polyline(star_pts, glow, 7.0, true)
				draw_polyline(star_pts, ink, 3.2, true)
				var pent := PackedVector2Array()
				for i in range(6):
					var ang := -PI * 0.5 + float(i % 5) * TAU / 5.0 + PI / 5.0
					pent.append(center + Vector2(cos(ang), sin(ang)) * (r * 0.42))
				draw_polyline(pent, Color(0.72, 0.58, 0.34, 0.85), 2.0, true)
				draw_circle(center, 5.0, ink)
			"EYE":
				# Almond Elder Eye with concentric iris, vertical slit pupil, and five radial lashes
				var top_arc := PackedVector2Array()
				var bot_arc := PackedVector2Array()
				for i in range(17):
					var t := lerpf(-1.0, 1.0, float(i) / 16.0)
					var x := center.x + t * r * 1.18
					var bend := (1.0 - t * t) * r * 0.62
					top_arc.append(Vector2(x, center.y - bend))
					bot_arc.append(Vector2(x, center.y + bend))
				draw_polyline(top_arc, glow, 7.0, true)
				draw_polyline(bot_arc, glow, 7.0, true)
				draw_polyline(top_arc, ink, 3.2, true)
				draw_polyline(bot_arc, ink, 3.2, true)
				draw_arc(center, r * 0.36, 0.0, TAU, 28, ink, 2.8, true)
				draw_line(center + Vector2(0, -r * 0.28), center + Vector2(0, r * 0.28), glow, 6.0, true)
				draw_line(center + Vector2(0, -r * 0.28), center + Vector2(0, r * 0.28), ink, 2.6, true)
				for i in range(-2, 3):
					var a := -PI * 0.5 + float(i) * 0.34
					draw_line(center + Vector2(cos(a), sin(a)) * (r * 0.72), center + Vector2(cos(a), sin(a)) * (r * 0.98), ink, 2.2, true)
			"WAVE":
				# Three stacked cyclopean subterranean sea waves with crested curls
				for row in range(-1, 2):
					var pts := PackedVector2Array()
					var y0 := center.y + float(row) * (r * 0.44)
					for i in range(25):
						var t := float(i) / 24.0
						var x := center.x + lerpf(-r * 1.15, r * 1.15, t)
						var y := y0 - sin(t * TAU * 2.0 + float(row) * 0.6) * (r * 0.16)
						pts.append(Vector2(x, y))
					draw_polyline(pts, glow, 6.5, true)
					draw_polyline(pts, ink, 3.0, true)
			"WING":
				# Five-ribbed Elder Thing fan-wing with scalloped membrane arch
				var base := center + Vector2(0, r * 0.72)
				var tips := PackedVector2Array()
				for i in range(5):
					var ang := lerpf(-PI * 0.86, -PI * 0.14, float(i) / 4.0)
					var tip := base + Vector2(cos(ang), sin(ang)) * (r * 1.38)
					tips.append(tip)
					draw_line(base, tip, glow, 6.0, true)
					draw_line(base, tip, ink, 2.8, true)
				draw_polyline(tips, glow, 6.5, true)
				draw_polyline(tips, ink, 3.0, true)
				var mid := PackedVector2Array()
				for t_pt in tips:
					mid.append(base.lerp(t_pt, 0.58))
				draw_polyline(mid, Color(0.72, 0.58, 0.34, 0.9), 2.0, true)
				draw_circle(base, 5.5, ink)
			"SPIRE":
				# Stepped cyclopean five-sided basalt ziggurat & sharp obelisk crown
				var spire := PackedVector2Array([
					center + Vector2(-r * 0.85, r * 0.76),
					center + Vector2(-r * 0.58, r * 0.20),
					center + Vector2(-r * 0.36, r * 0.20),
					center + Vector2(-r * 0.22, -r * 0.36),
					center + Vector2(0.0, -r * 0.96),
					center + Vector2(r * 0.22, -r * 0.36),
					center + Vector2(r * 0.36, r * 0.20),
					center + Vector2(r * 0.58, r * 0.20),
					center + Vector2(r * 0.85, r * 0.76),
					center + Vector2(-r * 0.85, r * 0.76),
				])
				draw_polyline(spire, glow, 7.0, true)
				draw_polyline(spire, ink, 3.2, true)
				draw_line(center + Vector2(0.0, -r * 0.92), center + Vector2(0.0, r * 0.72), Color(0.72, 0.58, 0.34, 0.85), 2.0, true)
				draw_line(center + Vector2(-r * 0.56, r * 0.46), center + Vector2(r * 0.56, r * 0.46), ink, 2.2, true)
				draw_rect(Rect2(center + Vector2(-r * 0.12, r * 0.36), Vector2(r * 0.24, r * 0.40)), shadow, true)
			_:
				draw_circle(center, r * 0.5, ink)


# ── TACTILE 3-RING CONCENTRIC BASALT-AND-BRASS FIVE-POINTED STAR LOCK ─────────
func _build_star_lock() -> void:
	_star_overlay = ColorRect.new()
	_star_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_star_overlay.color = Color(0.02, 0.024, 0.032, 0.86)
	_star_overlay.visible = false
	add_child(_star_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_star_overlay.add_child(center)

	_star_card = PanelContainer.new()
	_star_card.custom_minimum_size = Vector2(656, 496)
	_star_style = _card_style(COL_BRASS, Color(0.085, 0.078, 0.068, 0.98))
	_star_card.add_theme_stylebox_override("panel", _star_style)
	center.add_child(_star_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_star_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_star_head = Label.new()
	_star_head.text = "FIVE-POINTED GATE · CONCENTRIC STAR-LOCK"
	_star_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_star_head.add_theme_font_size_override("font_size", 15)
	_star_head.add_theme_color_override("font_color", COL_BRASS_HI)
	top.add_child(_star_head)

	var back_btn := Button.new()
	back_btn.text = "STEP BACK [ESC]"
	_style_button(back_btn)
	back_btn.pressed.connect(close_star_lock)
	top.add_child(back_btn)

	_star_clues_lbl = Label.new()
	_star_clues_lbl.text = "DECODED SEALS —  OUTER (I): ???   ·   MIDDLE (II): ???   ·   INNER (III): ???"
	_star_clues_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_clues_lbl.add_theme_font_size_override("font_size", 12)
	_star_clues_lbl.add_theme_color_override("font_color", COL_CYAN)
	vb.add_child(_star_clues_lbl)

	var dial_frame := PanelContainer.new()
	var df_style := StyleBoxFlat.new()
	df_style.bg_color = Color(0.045, 0.05, 0.058, 1.0)
	df_style.border_color = Color(0.56, 0.46, 0.28, 0.92)
	df_style.set_border_width_all(2)
	df_style.set_content_margin_all(4)
	dial_frame.add_theme_stylebox_override("panel", df_style)
	vb.add_child(dial_frame)

	_star_dial = _StarLockDial.new()
	_star_dial.custom_minimum_size = Vector2(604, 286)
	_star_dial.dial_changed.connect(_on_star_dial_changed)
	dial_frame.add_child(_star_dial)

	_star_status_lbl = Label.new()
	_star_status_lbl.text = "Rotate Outer, Middle, and Inner rings to align Seals I · II · III under the top brass keystone."
	_star_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_status_lbl.add_theme_font_size_override("font_size", 12)
	_star_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_star_status_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("separation", 8)
	vb.add_child(ctrl_row)

	var ccw_btn := Button.new()
	ccw_btn.text = "◀ SPIN [A]"
	_style_button(ccw_btn)
	ccw_btn.pressed.connect(func(): rotate_star_lock_ring(-1))
	ctrl_row.add_child(ccw_btn)

	_star_ring_btn = Button.new()
	_star_ring_btn.text = "RING I: OUTER [W/S · 1-3]"
	_style_button(_star_ring_btn, false, true)
	_star_ring_btn.pressed.connect(func(): cycle_star_lock_ring(1))
	ctrl_row.add_child(_star_ring_btn)

	var cw_btn := Button.new()
	cw_btn.text = "SPIN [D] ▶"
	_style_button(cw_btn)
	cw_btn.pressed.connect(func(): rotate_star_lock_ring(1))
	ctrl_row.add_child(cw_btn)

	var lock_btn := Button.new()
	lock_btn.text = "ENGAGE SEAL [E / ENTER]"
	_style_button(lock_btn, false, true)
	lock_btn.pressed.connect(func(): engage_star_lock())
	ctrl_row.add_child(lock_btn)

	var force_btn := Button.new()
	force_btn.text = "FORCE (+25 ECHO)"
	_style_button(force_btn, true)
	force_btn.pressed.connect(force_star_lock)
	ctrl_row.add_child(force_btn)

	_star_whisper = Label.new()
	_star_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_whisper.add_theme_font_size_override("font_size", 11)
	_star_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_star_whisper.visible = false
	vb.add_child(_star_whisper)


func open_star_lock(on_unlocked: Callable, on_forced: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	toggle_journal(false)
	toggle_radio(false)
	close_mural_rubbing()
	close_log()
	_star_on_unlocked = on_unlocked
	_star_on_forced = on_forced
	_star_dial.setup_from_gate()
	_refresh_star_lock_labels()
	_star_status_lbl.text = "Spin ring [A/D or Left/Right · Click/Drag], switch ring [W/S or 1–3], press [E/Enter] to lock."
	_star_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	GameState.star_lock_open = true
	_star_overlay.visible = true
	AudioEngine.play_sfx("stone")


func close_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	GameState.star_lock_open = false
	if _star_overlay:
		_star_overlay.visible = false


func _refresh_star_lock_labels() -> void:
	if not _star_clues_lbl or not _star_dial:
		return
	var rom := ["OUTER (I)", "MIDDLE (II)", "INNER (III)"]
	var parts := []
	for i in range(3):
		var g: String = String(GameState.known_glyphs[i]) if i < GameState.known_glyphs.size() else ""
		parts.append("%s: %s" % [rom[i], g if g != "" else "???"])
	_star_clues_lbl.text = "DECODED SEALS  —   " + "   ·   ".join(parts)
	if _star_ring_btn:
		var rnames := ["RING I: OUTER [W/S · 1-3]", "RING II: MIDDLE [W/S · 1-3]", "RING III: INNER [W/S · 1-3]"]
		_star_ring_btn.text = rnames[clampi(_star_dial.selected_ring, 0, 2)]


func _on_star_dial_changed() -> void:
	_refresh_star_lock_labels()


func select_star_lock_ring(ring_idx: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	_star_dial.select_ring(ring_idx)
	AudioEngine.play_sfx("brass", -6.0)
	_refresh_star_lock_labels()


func cycle_star_lock_ring(delta_ring: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	var next_r := posmod(_star_dial.selected_ring + delta_ring, 3)
	select_star_lock_ring(next_r)


func rotate_star_lock_ring(delta_step: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	_star_dial.spin_selected(delta_step)
	AudioEngine.play_sfx("dial_turn")
	_refresh_star_lock_labels()


func set_star_lock_ring_glyph(ring_idx: int, glyph: String) -> void:
	if not _star_dial:
		return
	_star_dial.set_ring_glyph(ring_idx, glyph)
	_refresh_star_lock_labels()


func get_star_lock_glyphs() -> Array:
	return _star_dial.get_aligned_glyphs() if _star_dial else []


func engage_star_lock() -> bool:
	if not GameState.star_lock_open or not _star_dial:
		return false
	var aligned := _star_dial.get_aligned_glyphs()
	GameState.gate_input = aligned.duplicate()
	var ok := aligned.size() == 3
	if ok:
		for i in range(3):
			if String(aligned[i]) != String(GameState.gate_code[i]):
				ok = false
				break
	if ok:
		GameState.gate_unlocked = true
		var cb := _star_on_unlocked
		close_star_lock()
		AudioEngine.play_sfx("dial_lock")
		AudioEngine.play_sfx("beacon")
		if cb.is_valid():
			cb.call()
		return true

	# Wrong alignment grinds basalt wheels and emits +16 Echo into the hall without closing the dial
	_star_dial.trigger_mismatch_shock()
	AudioEngine.play_sfx("damage")
	AudioEngine.play_sfx("stone")
	GameState.emit_echo(GameState.gate_x, 16.0, 9.0)
	_star_status_lbl.text = "MISALIGNED [%s · %s · %s] — basalt star-wheels grind into the dark (+16 Echo)!" % [aligned[0], aligned[1], aligned[2]]
	_star_status_lbl.add_theme_color_override("font_color", COL_FLARE_HI)
	return false


func force_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	var cb := _star_on_forced
	close_star_lock()
	AudioEngine.play_sfx("stone")
	if cb.is_valid():
		cb.call()


class _StarLockDial extends Control:
	signal dial_changed

	const GLYPHS := ["STAR", "EYE", "WAVE", "WING", "SPIRE"]
	const RING_RADII := [
		[124.0, 91.0],
		[88.0, 57.0],
		[54.0, 24.0],
	]

	var selected_ring: int = 0
	var ring_indices: Array[int] = [0, 1, 2]
	var _vis_angles: Array[float] = [0.0, 0.0, 0.0]
	var _shock_timer: float = 0.0
	var _psy_strain: float = 0.0
	var _dragging: bool = false
	var _drag_prev_ang: float = 0.0
	var _drag_accum: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func setup_from_gate() -> void:
		selected_ring = 0
		_shock_timer = 0.0
		_dragging = false
		var offsets := [2, 3, 1]
		for r in range(3):
			var target_g := String(GameState.gate_code[r]) if r < GameState.gate_code.size() else "STAR"
			var base_idx := maxi(0, GLYPHS.find(target_g))
			ring_indices[r] = (base_idx + offsets[r]) % GLYPHS.size()
			_vis_angles[r] = _target_angle_for(ring_indices[r])
		queue_redraw()

	func _target_angle_for(glyph_idx: int) -> float:
		return -float(glyph_idx) * (TAU / float(GLYPHS.size()))

	func select_ring(r: int) -> void:
		selected_ring = clampi(r, 0, 2)
		dial_changed.emit()
		queue_redraw()

	func spin_selected(delta_step: int) -> void:
		ring_indices[selected_ring] = posmod(ring_indices[selected_ring] + delta_step, GLYPHS.size())
		dial_changed.emit()
		queue_redraw()

	func set_ring_glyph(r: int, glyph: String) -> void:
		var idx := GLYPHS.find(glyph)
		if r >= 0 and r < 3 and idx >= 0:
			ring_indices[r] = idx
			_vis_angles[r] = _target_angle_for(idx)
			dial_changed.emit()
			queue_redraw()

	func get_aligned_glyphs() -> Array:
		return [
			GLYPHS[ring_indices[0]],
			GLYPHS[ring_indices[1]],
			GLYPHS[ring_indices[2]],
		]

	func trigger_mismatch_shock() -> void:
		_shock_timer = 0.45
		queue_redraw()

	func tick_anim(delta: float, strain: float) -> void:
		var dirty := absf(_psy_strain - strain) > 0.01
		_psy_strain = strain
		if _shock_timer > 0.0:
			_shock_timer = maxf(0.0, _shock_timer - delta)
			dirty = true
		for r in range(3):
			var tgt := _target_angle_for(ring_indices[r])
			var diff := wrapf(tgt - _vis_angles[r], -PI, PI)
			if absf(diff) > 0.002:
				_vis_angles[r] = lerp_angle(_vis_angles[r], tgt, clampf(delta * 16.0, 0.0, 1.0))
				dirty = true
			else:
				_vis_angles[r] = tgt
		if dirty:
			queue_redraw()

	func _dial_center() -> Vector2:
		return Vector2(size.x * 0.50, size.y * 0.53)

	func _gui_input(event: InputEvent) -> void:
		var center := _dial_center()
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			var rel := mb.position - center
			var dist := rel.length()
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				spin_selected(-1)
				AudioEngine.play_sfx("dial_turn")
				accept_event()
				return
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				spin_selected(1)
				AudioEngine.play_sfx("dial_turn")
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					for r in range(3):
						var ro: float = RING_RADII[r][0]
						var ri: float = RING_RADII[r][1]
						if dist <= ro + 4.0 and dist >= ri - 3.0:
							selected_ring = r
							break
					_dragging = true
					_drag_prev_ang = atan2(rel.y, rel.x)
					_drag_accum = 0.0
					# Clicking a side of a ring also gives immediate single-step tactile rotation
					if dist >= 22.0 and dist <= 132.0 and absf(rel.x) > 16.0:
						spin_selected(1 if rel.x > 0.0 else -1)
						AudioEngine.play_sfx("dial_turn")
					else:
						dial_changed.emit()
						queue_redraw()
					accept_event()
				else:
					_dragging = false
		elif event is InputEventMouseMotion and _dragging:
			var rel_m := (event as InputEventMouseMotion).position - center
			if rel_m.length() > 16.0:
				var ang := atan2(rel_m.y, rel_m.x)
				var d_ang := wrapf(ang - _drag_prev_ang, -PI, PI)
				_drag_prev_ang = ang
				_drag_accum += d_ang
				var step_rad := TAU / float(GLYPHS.size())
				if absf(_drag_accum) >= step_rad * 0.72:
					var dir_step := -1 if _drag_accum > 0.0 else 1
					_drag_accum = 0.0
					spin_selected(dir_step)
					AudioEngine.play_sfx("dial_turn")
					accept_event()

	func _draw_annulus(center: Vector2, r_in: float, r_out: float, col: Color, segs: int = 40) -> void:
		for i in range(segs):
			var a0 := float(i) * TAU / float(segs)
			var a1 := float(i + 1) * TAU / float(segs)
			var quad := PackedVector2Array([
				center + Vector2(cos(a0), sin(a0)) * r_in,
				center + Vector2(cos(a0), sin(a0)) * r_out,
				center + Vector2(cos(a1), sin(a1)) * r_out,
				center + Vector2(cos(a1), sin(a1)) * r_in,
			])
			draw_colored_polygon(quad, col)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 4.0 or h <= 4.0:
			return
		var center := _dial_center()
		var font := ThemeDB.fallback_font

		# 1. Dark chiseled basalt slate backing + 1931 vellum corner brackets
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.052, 0.058, 0.068, 1.0), true)
		var margin := 10.0
		var frame_col := Color(0.36, 0.30, 0.21, 0.55).lerp(Color(0.62, 0.22, 0.19, 0.65), _psy_strain * 0.5)
		draw_rect(Rect2(Vector2(margin, margin), size - Vector2(margin * 2.0, margin * 2.0)), frame_col, false, 1.2)

		var corner_col := Color(0.76, 0.62, 0.36, 0.88)
		for cx_s in [0.0, 1.0]:
			for cy_s in [0.0, 1.0]:
				var px := 6.0 if cx_s < 0.5 else w - 6.0
				var py := 6.0 if cy_s < 0.5 else h - 6.0
				var dx := 16.0 if cx_s < 0.5 else -16.0
				var dy := 16.0 if cy_s < 0.5 else -16.0
				draw_line(Vector2(px, py), Vector2(px + dx, py), corner_col, 2.0)
				draw_line(Vector2(px, py), Vector2(px, py + dy), corner_col, 2.0)

		# Subtle five-pointed architectural background mandala behind the concentric stone wheels
		var bg_pent := PackedVector2Array()
		for i in range(6):
			var a := -PI * 0.5 + float(i % 5) * TAU / 5.0
			bg_pent.append(center + Vector2(cos(a), sin(a)) * 134.0)
		draw_polyline(bg_pent, Color(0.34, 0.44, 0.48, 0.28), 1.4, true)
		for k in range(25):
			var ta := float(k) * TAU / 25.0
			var major := (k % 5) == 0
			var r0 := 126.0
			var r1 := 134.0 if major else 130.0
			draw_line(center + Vector2(cos(ta), sin(ta)) * r0, center + Vector2(cos(ta), sin(ta)) * r1, Color(0.72, 0.58, 0.34, 0.75 if major else 0.34), 1.8 if major else 1.0)

		# 2. Three Concentric Rotating Basalt-and-Brass Rings
		var ring_fills: Array[Color] = [
			Color(0.095, 0.108, 0.126, 1.0),
			Color(0.078, 0.090, 0.106, 1.0),
			Color(0.064, 0.075, 0.090, 1.0),
		]
		for r in range(3):
			var ro: float = RING_RADII[r][0]
			var ri: float = RING_RADII[r][1]
			var rmid := (ro + ri) * 0.5
			var is_sel := (r == selected_ring)
			var fill_col: Color = ring_fills[r].lightened(0.05 if is_sel else 0.0)
			if _shock_timer > 0.0:
				fill_col = fill_col.lerp(Color(0.36, 0.08, 0.07, 1.0), _shock_timer / 0.45)
			_draw_annulus(center, ri, ro, fill_col, 45)

			var rim_col := Color(0.61, 0.90, 0.93, 0.95) if is_sel else Color(0.72, 0.58, 0.34, 0.72)
			var rim_w := 2.4 if is_sel else 1.4
			draw_arc(center, ro, 0.0, TAU, 48, rim_col, rim_w, true)
			draw_arc(center, ri, 0.0, TAU, 48, rim_col.darkened(0.15), 1.3, true)

			var base_rot := _vis_angles[r]
			for g_i in range(GLYPHS.size()):
				# Divider spoke halfway between slots
				var div_a := -PI * 0.5 + base_rot + (float(g_i) + 0.5) * (TAU / 5.0)
				draw_line(
					center + Vector2(cos(div_a), sin(div_a)) * (ri + 2.0),
					center + Vector2(cos(div_a), sin(div_a)) * (ro - 2.0),
					Color(0.62, 0.50, 0.30, 0.42),
					1.1
				)
				# Carved Elder Glyph slot
				var slot_a := -PI * 0.5 + base_rot + float(g_i) * (TAU / 5.0)
				var g_pos := center + Vector2(cos(slot_a), sin(slot_a)) * rmid
				var at_top: bool = (g_i == ring_indices[r])
				var known_g: String = String(GameState.known_glyphs[r]) if r < GameState.known_glyphs.size() else ""
				var matches_clue: bool = at_top and known_g != "" and GLYPHS[g_i] == known_g
				var glyph_rad := (ro - ri) * 0.32
				_draw_mini_glyph(g_pos, glyph_rad, GLYPHS[g_i], at_top, is_sel, matches_clue)

		# 3. 12-O'Clock Antique Brass Keystone Alignment Window & Pointer
		var kw := 24.0
		var ky_top := center.y - 129.0
		var ky_bot := center.y - 21.0
		draw_rect(Rect2(Vector2(center.x - kw * 0.5, ky_top), Vector2(kw, ky_bot - ky_top)), Color(0.61, 0.90, 0.93, 0.08), true)
		draw_rect(Rect2(Vector2(center.x - kw * 0.5, ky_top), Vector2(kw, ky_bot - ky_top)), Color(0.86, 0.75, 0.54, 0.88), false, 1.8)
		var ptr := PackedVector2Array([
			Vector2(center.x, ky_top + 2.0),
			Vector2(center.x - 9.0, ky_top - 10.0),
			Vector2(center.x + 9.0, ky_top - 10.0),
		])
		draw_colored_polygon(ptr, Color(0.88, 0.76, 0.52, 1.0))

		# 4. Center Five-Pointed Obsidian & Brass Hub
		draw_circle(center, 22.0, Color(0.04, 0.045, 0.055, 1.0))
		draw_arc(center, 22.0, 0.0, TAU, 32, Color(0.76, 0.62, 0.36, 0.90), 1.8, true)
		var hub_col := Color(0.95, 0.36, 0.28, 0.95) if _shock_timer > 0.0 else Color(0.61, 0.90, 0.93, 0.88)
		_draw_mini_glyph(center, 11.5, "STAR", true, true, _shock_timer <= 0.0, hub_col)

		# 5. Left & Right Graphic-Novel Surveyor Margin Legends (always 100% readable!)
		if font:
			var ring_titles: Array[String] = ["[1] OUTER · SEAL I", "[2] MIDDLE · SEAL II", "[3] INNER · SEAL III"]
			var romans: Array[String] = ["I", "II", "III"]
			draw_string(font, Vector2(18.0, 34.0), "SELECT RING", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.75, 0.54, 0.88))
			draw_string(font, Vector2(w - 156.0, 34.0), "12-O'CLOCK LOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.75, 0.54, 0.88))
			for r in range(3):
				var ry := 74.0 + float(r) * 66.0
				var is_sel_r := (r == selected_ring)
				var box_r := Rect2(Vector2(16.0, ry - 18.0), Vector2(142.0, 46.0))
				draw_rect(box_r, Color(0.08, 0.13, 0.15, 0.85) if is_sel_r else Color(0.07, 0.07, 0.08, 0.65), true)
				draw_rect(box_r, Color(0.61, 0.90, 0.93, 0.92) if is_sel_r else Color(0.45, 0.38, 0.25, 0.55), false, 1.4 if is_sel_r else 1.0)
				draw_string(font, Vector2(24.0, ry - 1.0), ring_titles[r], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.61, 0.90, 0.93) if is_sel_r else Color(0.88, 0.85, 0.78))
				var clue := String(GameState.known_glyphs[r]) if r < GameState.known_glyphs.size() else ""
				var clue_txt := "Clue: %s" % (clue if clue != "" else "???")
				draw_string(font, Vector2(24.0, ry + 18.0), clue_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.68, 0.50, 0.90))

				# Right-hand live keystone alignment readout
				var cur_g: String = GLYPHS[ring_indices[r]]
				var matched := clue != "" and cur_g == clue
				var rbox := Rect2(Vector2(w - 158.0, ry - 18.0), Vector2(142.0, 46.0))
				draw_rect(rbox, Color(0.07, 0.14, 0.16, 0.88) if matched else Color(0.07, 0.07, 0.08, 0.70), true)
				draw_rect(rbox, Color(0.61, 0.90, 0.93, 0.95) if matched else (Color(0.86, 0.75, 0.54, 0.85) if is_sel_r else Color(0.45, 0.38, 0.25, 0.55)), false, 1.4)
				var rom: String = romans[r]
				draw_string(font, Vector2(w - 148.0, ry - 1.0), "SEAL %s  %s" % [rom, "✓" if matched else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.61, 0.90, 0.93) if matched else Color(0.78, 0.72, 0.60))
				draw_string(font, Vector2(w - 148.0, ry + 19.0), cur_g, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.94, 0.88))

	func _draw_mini_glyph(c: Vector2, r: float, glyph: String, at_top: bool, ring_sel: bool, matched: bool, override_col = null) -> void:
		var ink: Color
		if override_col is Color:
			ink = override_col
		elif matched:
			ink = Color(0.61, 0.95, 0.98, 1.0)
		elif at_top:
			ink = Color(0.97, 0.94, 0.84, 1.0)
		elif ring_sel:
			ink = Color(0.86, 0.78, 0.62, 0.88)
		else:
			ink = Color(0.64, 0.60, 0.52, 0.72)
		var w := 2.1 if at_top else 1.5

		match glyph:
			"STAR":
				var outer := PackedVector2Array()
				var pts := PackedVector2Array()
				for i in range(5):
					var a := -PI * 0.5 + float(i) * TAU / 5.0
					outer.append(c + Vector2(cos(a), sin(a)) * r)
				for i in range(6):
					pts.append(outer[(i * 2) % 5])
				draw_polyline(pts, ink, w, true)
			"EYE":
				var top_a := PackedVector2Array()
				var bot_a := PackedVector2Array()
				for i in range(9):
					var t := lerpf(-1.0, 1.0, float(i) / 8.0)
					var x := c.x + t * r * 1.12
					var b := (1.0 - t * t) * r * 0.58
					top_a.append(Vector2(x, c.y - b))
					bot_a.append(Vector2(x, c.y + b))
				draw_polyline(top_a, ink, w, true)
				draw_polyline(bot_a, ink, w, true)
				draw_circle(c, r * 0.24, ink)
			"WAVE":
				for row in [-1, 1]:
					var wpts := PackedVector2Array()
					var y0 := c.y + float(row) * r * 0.34
					for i in range(11):
						var t := float(i) / 10.0
						wpts.append(Vector2(c.x + lerpf(-r, r, t), y0 - sin(t * TAU * 1.5) * r * 0.22))
					draw_polyline(wpts, ink, w, true)
			"WING":
				var base := c + Vector2(0.0, r * 0.65)
				var tips := PackedVector2Array()
				for i in range(5):
					var a := lerpf(-PI * 0.85, -PI * 0.15, float(i) / 4.0)
					var tip := base + Vector2(cos(a), sin(a)) * (r * 1.32)
					tips.append(tip)
					draw_line(base, tip, ink, w * 0.85, true)
				draw_polyline(tips, ink, w, true)
			"SPIRE":
				var sp := PackedVector2Array([
					c + Vector2(-r * 0.78, r * 0.75),
					c + Vector2(-r * 0.48, r * 0.18),
					c + Vector2(-r * 0.24, -r * 0.32),
					c + Vector2(0.0, -r * 0.92),
					c + Vector2(r * 0.24, -r * 0.32),
					c + Vector2(r * 0.48, r * 0.18),
					c + Vector2(r * 0.78, r * 0.75),
					c + Vector2(-r * 0.78, r * 0.75),
				])
				draw_polyline(sp, ink, w, true)
			_:
				draw_circle(c, r * 0.5, ink)


# ── MIGNOLA WOODCUT / INK-PANEL TRIPTYCH STORY CARDS (CHAPTERS & ENDINGS) ─────
class _MignolaTriptychPanel extends Control:
	var story_key: String = "chapter_2"

	func set_story(key: String) -> void:
		story_key = key
		queue_redraw()

	func _spot_color() -> Color:
		match story_key:
			"chapter_3", "insight":
				return Color(0.78, 0.50, 1.0, 0.96)
			"chapter_2", "sea_true":
				return Color(0.45, 0.94, 0.97, 0.96)
			"escape":
				return Color(0.95, 0.41, 0.33, 0.96)
			"madness":
				return Color(0.88, 0.22, 0.20, 0.96)
			"cold":
				return Color(0.68, 0.84, 0.94, 0.92)
			_:
				return Color(0.86, 0.75, 0.54, 0.94)

	func _sky_color() -> Color:
		match story_key:
			"chapter_3", "insight":
				return Color(0.11, 0.06, 0.18, 1.0)
			"chapter_2", "sea_true":
				return Color(0.05, 0.12, 0.15, 1.0)
			"escape", "madness":
				return Color(0.14, 0.06, 0.06, 1.0)
			"cold":
				return Color(0.10, 0.14, 0.18, 1.0)
			_:
				return Color(0.09, 0.10, 0.13, 1.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 16.0 or h <= 16.0:
			return
		var gutter := 10.0
		var pw := (w - gutter * 2.0) / 3.0
		var spot := _spot_color()
		var sky := _sky_color()
		var ink := Color(0.03, 0.03, 0.04, 1.0)
		var vellum := Color(0.91, 0.88, 0.80, 0.92)
		var brass := Color(0.76, 0.62, 0.36, 0.90)
		var font := ThemeDB.fallback_font
		var romans: Array[String] = ["I", "II", "III"]

		for i in range(3):
			var px := float(i) * (pw + gutter)
			var prect := Rect2(Vector2(px, 0.0), Vector2(pw, h))
			# Heavy woodcut ink backing & sky wash
			draw_rect(prect, ink, true)
			var inner := Rect2(Vector2(px + 3.0, 3.0), Vector2(pw - 6.0, h - 6.0))
			draw_rect(inner, sky, true)

			# Upper chiaroscuro raking woodcut hatch lines
			for k in range(8):
				var hy := 8.0 + float(k) * 7.5
				var alpha := 0.24 - float(k) * 0.022
				draw_line(Vector2(inner.position.x + 4.0, hy), Vector2(inner.end.x - 4.0, hy + 4.0), Color(spot.r, spot.g, spot.b, maxf(0.04, alpha)), 1.1)

			_draw_panel_art(i, inner, spot, ink, vellum)

			# Heavy graphic-novel double panel border & Roman numeral corner plaque
			draw_rect(prect, brass, false, 2.0)
			draw_rect(inner, Color(0.02, 0.02, 0.03, 0.95), false, 1.4)
			var plaque := Rect2(Vector2(px + 6.0, 6.0), Vector2(20.0, 16.0))
			draw_rect(plaque, ink, true)
			draw_rect(plaque, brass, false, 1.0)
			if font:
				draw_string(font, Vector2(px + 10.0, 18.0), romans[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, vellum)

	func _draw_panel_art(panel_idx: int, r: Rect2, spot: Color, ink: Color, vellum: Color) -> void:
		var x0 := r.position.x
		var y0 := r.position.y
		var pw := r.size.x
		var ph := r.size.y
		var cx := x0 + pw * 0.5
		var by := y0 + ph

		if panel_idx == 0:
			# Panel I: Architectural / Polar Threshold Silhouette
			if story_key in ["chapter_3", "insight"]:
				# Ascending broken cyclopean sky-stair & violet moon/star disc
				draw_circle(Vector2(x0 + pw * 0.72, y0 + ph * 0.30), 14.0, Color(spot.r, spot.g, spot.b, 0.30))
				draw_arc(Vector2(x0 + pw * 0.72, y0 + ph * 0.30), 14.0, 0.0, TAU, 24, spot, 1.8)
				for s in range(5):
					var sx := x0 + 10.0 + float(s) * (pw * 0.16)
					var sh := 22.0 + float(s) * 16.0
					draw_rect(Rect2(Vector2(sx, by - sh), Vector2(pw * 0.18, sh)), ink, true)
					draw_line(Vector2(sx, by - sh), Vector2(sx + pw * 0.18, by - sh), spot, 1.5)
				# Lone Dyer silhouette climbing top step
				var dx := x0 + pw * 0.64
				var dy := by - 76.0
				draw_rect(Rect2(Vector2(dx - 4.0, dy - 16.0), Vector2(8.0, 16.0)), ink, true)
				draw_circle(Vector2(dx, dy - 20.0), 4.2, ink)
				draw_circle(Vector2(dx + 4.0, dy - 19.0), 2.2, vellum)
			elif story_key in ["chapter_2", "sea_true"]:
				# Five-Pointed Basalt Valve unsealing with cyan light spilling through
				draw_circle(Vector2(cx, y0 + ph * 0.54), 34.0, Color(spot.r, spot.g, spot.b, 0.22))
				draw_arc(Vector2(cx, y0 + ph * 0.54), 32.0, 0.0, TAU, 32, spot, 2.4)
				draw_arc(Vector2(cx, y0 + ph * 0.54), 21.0, 0.0, TAU, 28, vellum, 1.5)
				var star_pts := PackedVector2Array()
				var outer := PackedVector2Array()
				for i in range(5):
					var a := -PI * 0.5 + float(i) * TAU / 5.0
					outer.append(Vector2(cx, y0 + ph * 0.54) + Vector2(cos(a), sin(a)) * 26.0)
				for i in range(6):
					star_pts.append(outer[(i * 2) % 5])
				draw_polyline(star_pts, spot, 2.0, true)
				draw_rect(Rect2(Vector2(x0, by - 18.0), Vector2(pw, 18.0)), ink, true)
			else:
				# Jagged Antarctic peaks & wrecked 1931 ski-plane tail fin in snowdrift
				var mtn := PackedVector2Array([
					Vector2(x0, by - 30.0),
					Vector2(x0 + pw * 0.26, y0 + 26.0),
					Vector2(x0 + pw * 0.52, by - 46.0),
					Vector2(x0 + pw * 0.80, y0 + 18.0),
					Vector2(x0 + pw, by - 34.0),
					Vector2(x0 + pw, by),
					Vector2(x0, by),
				])
				draw_colored_polygon(mtn, ink)
				# Wrecked ski-plane angled fuselage & crimson wing stripe
				draw_line(Vector2(x0 + 18.0, by - 18.0), Vector2(x0 + pw * 0.62, by - 36.0), vellum, 5.0)
				draw_line(Vector2(x0 + 24.0, by - 20.0), Vector2(x0 + pw * 0.46, by - 29.0), spot, 2.4)
				draw_line(Vector2(x0 + 20.0, by - 18.0), Vector2(x0 + 14.0, by - 34.0), vellum, 3.5)

		elif panel_idx == 1:
			# Panel II: Central Confrontation / Discovery Focal Point
			if story_key in ["chapter_3", "insight"]:
				# Bipyramidal Astral Survey Pylon struck by forked violet lightning
				var bolt := PackedVector2Array([
					Vector2(cx + 12.0, y0 + 4.0),
					Vector2(cx - 6.0, y0 + 34.0),
					Vector2(cx + 8.0, y0 + 48.0),
					Vector2(cx, y0 + 78.0),
				])
				draw_polyline(bolt, Color(spot.r, spot.g, spot.b, 0.45), 6.0, true)
				draw_polyline(bolt, vellum, 2.2, true)
				var pylon := PackedVector2Array([
					Vector2(cx - 16.0, by),
					Vector2(cx - 8.0, by - 54.0),
					Vector2(cx, by - 72.0),
					Vector2(cx + 8.0, by - 54.0),
					Vector2(cx + 16.0, by),
				])
				draw_colored_polygon(pylon, ink)
				draw_circle(Vector2(cx, by - 58.0), 8.5, spot)
				draw_circle(Vector2(cx, by - 58.0), 4.0, vellum)
			elif story_key in ["chapter_2", "sea_true"]:
				# Blazing Cyan Elder Beacon reflected on the subterranean sea
				draw_rect(Rect2(Vector2(x0, by - 26.0), Vector2(pw, 26.0)), ink, true)
				for w_i in range(4):
					var wy := by - 20.0 + float(w_i) * 5.0
					draw_line(Vector2(cx - 26.0 + float(w_i) * 4.0, wy), Vector2(cx + 26.0 - float(w_i) * 4.0, wy), spot, 1.4)
				var obelisk := PackedVector2Array([
					Vector2(cx - 14.0, by - 24.0),
					Vector2(cx - 6.0, y0 + 34.0),
					Vector2(cx, y0 + 20.0),
					Vector2(cx + 6.0, y0 + 34.0),
					Vector2(cx + 14.0, by - 24.0),
				])
				draw_colored_polygon(obelisk, ink)
				draw_circle(Vector2(cx, y0 + 34.0), 16.0, Color(spot.r, spot.g, spot.b, 0.28))
				draw_circle(Vector2(cx, y0 + 34.0), 6.5, vellum)
			elif story_key == "madness":
				# Hypnotic five-pointed crimson eye mandala
				draw_circle(Vector2(cx, y0 + ph * 0.50), 34.0, ink)
				draw_arc(Vector2(cx, y0 + ph * 0.50), 34.0, 0.0, TAU, 32, spot, 2.5)
				draw_arc(Vector2(cx, y0 + ph * 0.50), 20.0, 0.0, TAU, 24, vellum, 1.6)
				draw_circle(Vector2(cx, y0 + ph * 0.50), 8.0, spot)
				draw_line(Vector2(cx, y0 + ph * 0.50 - 15.0), Vector2(cx, y0 + ph * 0.50 + 15.0), ink, 3.2)
			elif story_key == "cold":
				# Half-buried storm lantern flickering out in driving katabatic snow
				draw_rect(Rect2(Vector2(x0, by - 28.0), Vector2(pw, 28.0)), ink, true)
				draw_rect(Rect2(Vector2(cx - 9.0, by - 46.0), Vector2(18.0, 22.0)), ink, true)
				draw_rect(Rect2(Vector2(cx - 9.0, by - 46.0), Vector2(18.0, 22.0)), spot, false, 1.6)
				draw_circle(Vector2(cx, by - 35.0), 4.0, vellum)
				for g in range(7):
					var gy := y0 + 18.0 + float(g) * 14.0
					draw_line(Vector2(x0 + 8.0, gy), Vector2(x0 + pw - 8.0, gy + 10.0), Color(0.86, 0.93, 0.98, 0.42), 1.4)
			else:
				# Solo Prof. Dyer silhouette holding blazing flare & raking headlamp cone
				draw_rect(Rect2(Vector2(x0, by - 18.0), Vector2(pw, 18.0)), ink, true)
				var beam := PackedVector2Array([
					Vector2(cx - 8.0, by - 54.0),
					Vector2(x0 + pw - 4.0, y0 + 24.0),
					Vector2(x0 + pw - 4.0, by - 20.0),
				])
				draw_colored_polygon(beam, Color(0.95, 0.90, 0.74, 0.22))
				draw_rect(Rect2(Vector2(cx - 14.0, by - 50.0), Vector2(14.0, 32.0)), ink, true)
				draw_circle(Vector2(cx - 7.0, by - 56.0), 6.5, ink)
				# Raised flare hand
				draw_line(Vector2(cx - 2.0, by - 44.0), Vector2(cx + 14.0, by - 62.0), ink, 4.0)
				draw_circle(Vector2(cx + 16.0, by - 64.0), 11.0, Color(spot.r, spot.g, spot.b, 0.36))
				draw_circle(Vector2(cx + 16.0, by - 64.0), 4.2, vellum)

		else:
			# Panel III: Cosmic Scale / Monster Reveal
			if story_key in ["chapter_3", "insight"]:
				# Colossal Black Range Beyond the Mountains & Five-Pointed Astral Mirage Sigil
				var sc := Vector2(cx, y0 + 23.0)
				var outer2 := PackedVector2Array()
				var spts := PackedVector2Array()
				for i in range(5):
					var a := -PI * 0.5 + float(i) * TAU / 5.0
					outer2.append(sc + Vector2(cos(a), sin(a)) * 14.5)
				for i in range(6):
					spts.append(outer2[(i * 2) % 5])
				draw_polyline(spts, spot, 2.0, true)
				var spires := PackedVector2Array([
					Vector2(x0, by),
					Vector2(x0, by - 40.0),
					Vector2(x0 + pw * 0.22, y0 + 38.0),
					Vector2(x0 + pw * 0.40, by - 44.0),
					Vector2(cx, y0 + 42.0),
					Vector2(x0 + pw * 0.66, by - 42.0),
					Vector2(x0 + pw * 0.84, y0 + 34.0),
					Vector2(x0 + pw, by - 36.0),
					Vector2(x0 + pw, by),
				])
				draw_colored_polygon(spires, ink)
			elif story_key == "sea_true":
				# Winged Elder Thing soaring above five-sided basalt towers
				draw_rect(Rect2(Vector2(x0 + 12.0, by - 58.0), Vector2(22.0, 58.0)), ink, true)
				draw_rect(Rect2(Vector2(x0 + pw - 36.0, by - 72.0), Vector2(24.0, 72.0)), ink, true)
				var ec := Vector2(cx, y0 + 48.0)
				draw_line(ec, ec + Vector2(-34.0, -16.0), ink, 5.0)
				draw_line(ec, ec + Vector2(34.0, -16.0), ink, 5.0)
				draw_line(ec, ec + Vector2(-28.0, 6.0), spot, 1.8)
				draw_line(ec, ec + Vector2(28.0, 6.0), spot, 1.8)
				draw_circle(ec, 8.0, ink)
				draw_circle(ec + Vector2(0.0, -10.0), 4.5, spot)
			elif story_key in ["chapter_1", "cold"]:
				# Colossal dead five-sided Elder City monoliths silhouetted against polar night
				var widths: Array[float] = [20.0, 26.0, 22.0, 28.0]
				var heights: Array[float] = [58.0, 92.0, 72.0, 84.0]
				for t_i in range(4):
					var tx := x0 + 10.0 + float(t_i) * (pw * 0.23)
					var tw: float = widths[t_i]
					var th: float = heights[t_i]
					draw_rect(Rect2(Vector2(tx, by - th), Vector2(tw, th)), ink, true)
					draw_line(Vector2(tx, by - th), Vector2(tx + tw, by - th), spot, 1.4)
			else:
				# Towering black Shoggoth protoplasm wall studded with glowing crimson eyes
				draw_circle(Vector2(cx + 8.0, by - 40.0), 44.0, ink)
				draw_circle(Vector2(cx - 18.0, by - 26.0), 32.0, ink)
				draw_circle(Vector2(cx + 26.0, by - 24.0), 30.0, ink)
				var eyes: Array[Vector2] = [
					Vector2(cx - 12.0, by - 36.0),
					Vector2(cx + 4.0, by - 54.0),
					Vector2(cx + 20.0, by - 42.0),
					Vector2(cx - 2.0, by - 28.0),
					Vector2(cx + 16.0, by - 22.0),
					Vector2(cx - 22.0, by - 18.0),
				]
				for ep in eyes:
					draw_circle(ep, 4.4, Color(0.95, 0.22, 0.16, 0.95))
					draw_circle(ep, 1.8, vellum)


# ── 1931 SILVER-GELATIN PHOTOGRAPHIC PLATE RENDERER (JOURNAL GALLERY) ─────────
class _PhotoPlateArt extends Control:
	var motif: String = "mural"
	var plate_id: String = ""

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 8.0 or h <= 8.0:
			return
		var ink := Color(0.04, 0.045, 0.055, 1.0)
		var silver_hi := Color(0.93, 0.95, 0.98, 0.96)
		var silver_mid := Color(0.56, 0.61, 0.68, 0.85)
		var cx := w * 0.5
		var cy := h * 0.52

		# Dark gelatin plate base + magnesium flash radial falloff
		draw_rect(Rect2(Vector2.ZERO, size), ink, true)
		draw_circle(Vector2(cx, cy), minf(w, h) * 0.46, Color(0.24, 0.27, 0.32, 0.45))
		draw_circle(Vector2(cx, cy), minf(w, h) * 0.30, Color(0.42, 0.46, 0.52, 0.32))

		match motif:
			"shoggoth":
				draw_circle(Vector2(cx, cy + 8.0), 25.0, ink)
				draw_circle(Vector2(cx - 16.0, cy + 14.0), 17.0, ink)
				draw_circle(Vector2(cx + 18.0, cy + 12.0), 18.0, ink)
				for ep in [Vector2(cx - 9, cy + 2), Vector2(cx + 5, cy - 6), Vector2(cx + 14, cy + 6), Vector2(cx - 2, cy + 12), Vector2(cx - 18, cy + 11)]:
					draw_circle(ep, 3.2, Color(0.96, 0.34, 0.28, 0.95))
					draw_circle(ep, 1.4, silver_hi)
			"elder":
				draw_line(Vector2(cx, cy + 2.0), Vector2(cx - 32.0, cy - 14.0), silver_hi, 2.6)
				draw_line(Vector2(cx, cy + 2.0), Vector2(cx + 32.0, cy - 14.0), silver_hi, 2.6)
				draw_line(Vector2(cx, cy + 4.0), Vector2(cx - 26.0, cy + 4.0), silver_mid, 1.8)
				draw_line(Vector2(cx, cy + 4.0), Vector2(cx + 26.0, cy + 4.0), silver_mid, 1.8)
				draw_rect(Rect2(Vector2(cx - 6.0, cy - 8.0), Vector2(12.0, 26.0)), ink, true)
				draw_rect(Rect2(Vector2(cx - 6.0, cy - 8.0), Vector2(12.0, 26.0)), silver_hi, false, 1.4)
				draw_circle(Vector2(cx, cy - 13.0), 4.5, Color(0.65, 0.94, 0.98, 0.95))
			"clash":
				draw_circle(Vector2(cx + 18.0, cy + 10.0), 19.0, ink)
				draw_circle(Vector2(cx + 14.0, cy + 4.0), 2.8, Color(0.96, 0.34, 0.28, 0.95))
				draw_circle(Vector2(cx + 23.0, cy + 10.0), 2.6, Color(0.96, 0.34, 0.28, 0.95))
				draw_line(Vector2(cx - 16.0, cy - 2.0), Vector2(cx - 38.0, cy - 16.0), silver_hi, 2.5)
				draw_line(Vector2(cx - 16.0, cy - 2.0), Vector2(cx + 4.0, cy - 14.0), silver_hi, 2.5)
				draw_circle(Vector2(cx - 16.0, cy - 2.0), 6.5, silver_mid)
				draw_line(Vector2(cx - 6.0, cy + 2.0), Vector2(cx + 8.0, cy + 6.0), silver_hi, 2.2)
			"rim":
				var peaks := PackedVector2Array([
					Vector2(6.0, h - 6.0),
					Vector2(26.0, 24.0),
					Vector2(48.0, h - 22.0),
					Vector2(cx + 4.0, 14.0),
					Vector2(w - 28.0, h - 24.0),
					Vector2(w - 14.0, 22.0),
					Vector2(w - 6.0, h - 6.0),
				])
				draw_polyline(peaks, silver_hi, 2.0, true)
				draw_line(Vector2(cx + 16.0, 8.0), Vector2(cx + 4.0, 32.0), Color(0.84, 0.62, 1.0, 0.96), 2.2)
				draw_circle(Vector2(cx - 18.0, h - 22.0), 5.0, Color(0.84, 0.62, 1.0, 0.95))
			"plane":
				draw_line(Vector2(18.0, h - 18.0), Vector2(w - 22.0, 28.0), silver_hi, 4.2)
				draw_line(Vector2(34.0, 30.0), Vector2(w - 30.0, h - 24.0), silver_mid, 2.6)
				draw_line(Vector2(18.0, h - 18.0), Vector2(14.0, h - 34.0), silver_hi, 3.0)
			"gate":
				draw_arc(Vector2(cx, cy), 24.0, 0.0, TAU, 28, silver_hi, 2.2)
				draw_arc(Vector2(cx, cy), 15.0, 0.0, TAU, 24, silver_mid, 1.5)
				var g_out := PackedVector2Array()
				var g_pts := PackedVector2Array()
				for i in range(5):
					var a := -PI * 0.5 + float(i) * TAU / 5.0
					g_out.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 14.0)
				for i in range(6):
					g_pts.append(g_out[(i * 2) % 5])
				draw_polyline(g_pts, silver_hi, 1.6, true)
			"beacon":
				var ob := PackedVector2Array([
					Vector2(cx - 10.0, h - 10.0),
					Vector2(cx - 4.0, 20.0),
					Vector2(cx, 12.0),
					Vector2(cx + 4.0, 20.0),
					Vector2(cx + 10.0, h - 10.0),
				])
				draw_polyline(ob, silver_hi, 2.0, true)
				draw_circle(Vector2(cx, 22.0), 7.5, Color(0.62, 0.96, 0.99, 0.85))
				draw_circle(Vector2(cx, 22.0), 3.2, silver_hi)
			"specimen":
				draw_rect(Rect2(Vector2(24.0, cy + 4.0), Vector2(w - 48.0, 14.0)), silver_mid, true)
				draw_circle(Vector2(34.0, cy + 2.0), 7.0, silver_hi)
				for r_i in range(5):
					var rx := 46.0 + float(r_i) * 11.0
					draw_line(Vector2(rx, cy - 8.0), Vector2(rx + 4.0, cy + 6.0), silver_hi, 1.8)
			_:
				var m_out := PackedVector2Array()
				var m_pts := PackedVector2Array()
				for i in range(5):
					var a := -PI * 0.5 + float(i) * TAU / 5.0
					m_out.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 20.0)
				for i in range(6):
					m_pts.append(m_out[(i * 2) % 5])
				draw_polyline(m_pts, silver_hi, 2.0, true)
				draw_circle(Vector2(cx, cy), 3.5, silver_mid)

		# Archival 1931 silver-gelatin plate emulsion border & corner notches
		for scan_y in range(8, int(h) - 6, 9):
			draw_line(Vector2(4.0, float(scan_y)), Vector2(w - 4.0, float(scan_y)), Color(0.95, 0.97, 1.0, 0.05), 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), silver_mid, false, 1.6)
		draw_rect(Rect2(Vector2(3.0, 3.0), size - Vector2(6.0, 6.0)), Color(0.12, 0.14, 0.16, 0.9), false, 1.0)



