extends Control
class_name ModalsUI

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_CYAN := Color(0.61, 0.90, 0.93)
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
	"Danforth keeps looking past my shoulder. There is nothing behind me. Do not check.",
	"I counted my own footprints coming back up the stair. There were three sets.",
]

const JOURNAL_SLIPS := ["FIELD CONFESSION", "DO NOT LOOK BACK", "THE WALLS ARE PIPING"]
const RADIO_SLIPS := ["IT IS LISTENING", "TEKELI-LI · CARRIER LOCK", "WHO IS SPEAKING"]
const LOG_HINT_SLIPS := ["It remembers your handwriting", "Press Esc to wake up", "Do not turn the page"]

var _title_overlay: ColorRect
var _seed_input: LineEdit
var _btn_std: Button
var _btn_hard: Button

var _chapter_card: ColorRect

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
var _vol_slider: HSlider
var _vol_label: Label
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
	_build_journal()
	_build_radio()
	_build_log_panel()
	_build_ending()

	GameState.ending_triggered.connect(_on_ending_triggered)
	sync_title_controls()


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


func _style_button(btn: Button, danger: bool = false) -> void:
	var bc := COL_FLARE_HI if danger else COL_BRASS
	btn.add_theme_stylebox_override("normal", _btn_style(Color(0.14, 0.12, 0.09, 0.95), bc))
	btn.add_theme_stylebox_override("hover", _btn_style(bc, COL_BRASS_HI))
	btn.add_theme_stylebox_override("pressed", _btn_style(bc.darkened(0.2), COL_BRASS_HI))
	btn.add_theme_color_override("font_color", COL_FLARE_HI if danger else COL_SNOW)
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04))


func _main_game() -> MainGame:
	return get_tree().current_scene as MainGame


func _build_title() -> void:
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_title_overlay.color = Color(0.02, 0.025, 0.03, 0.62)
	add_child(_title_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_title_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(560, 0)
	vbox.add_theme_constant_override("separation", 14)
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
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", COL_SNOW)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Descend past Lake's Camp into cyclopean basalt halls. Hide in shadowed alcoves with your lamp killed, steady Danforth when the piping rises, blast through glacial walls, and survive what waits beyond the Five-Pointed Gate."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78, 0.92))
	vbox.add_child(sub)

	var seed_row := HBoxContainer.new()
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seed_row.add_theme_constant_override("separation", 10)
	vbox.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "EXPEDITION LOG:"
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.custom_minimum_size = Vector2(126, 32)
	_seed_input.max_length = 12
	_seed_input.text_submitted.connect(func(txt: String):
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
		GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
		if _main_game():
			_main_game().rebuild_all()
	)
	seed_row.add_child(reroll)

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

	var start_wrap := HBoxContainer.new()
	start_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(start_wrap)

	var start_btn := Button.new()
	start_btn.text = "  BEGIN DESCENT  "
	start_btn.add_theme_font_size_override("font_size", 16)
	_style_button(start_btn)
	start_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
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
	legend.text = "A/D: Walk · SPACE: Dash · X: Pick · F: Flare · Q: Flask · C: Charge · SHIFT+L: Hide\nE: Interact / Steady Danforth · R: Radio · TAB: Journal · Full Gamepad Supported"
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 11)
	legend.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72, 0.78))
	vbox.add_child(legend)


func sync_title_controls() -> void:
	if _seed_input:
		_seed_input.text = GameState.seed_code
	if _btn_std and _btn_hard:
		_btn_std.modulate = Color.WHITE if GameState.difficulty == "standard" else Color(0.65, 0.65, 0.65)
		_btn_hard.modulate = Color.WHITE if GameState.difficulty == "hard" else Color(0.65, 0.65, 0.65)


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
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	var ey := Label.new()
	ey.text = "CHAPTER II"
	ey.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ey.add_theme_font_size_override("font_size", 13)
	ey.add_theme_color_override("font_color", COL_CYAN)
	vb.add_child(ey)

	var tt := Label.new()
	tt.text = "THE SUBTERRANEAN SEA"
	tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.add_theme_font_size_override("font_size", 38)
	tt.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
	vb.add_child(tt)

	var sb := Label.new()
	sb.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
	sb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sb.add_theme_font_size_override("font_size", 14)
	sb.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 0.88))
	vb.add_child(sb)


func show_chapter_card() -> void:
	if _chapter_card:
		_chapter_card.visible = true


func hide_chapter_card() -> void:
	if _chapter_card:
		_chapter_card.visible = false


func _build_journal() -> void:
	_journal_overlay = ColorRect.new()
	_journal_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_journal_overlay.color = Color(0.02, 0.025, 0.03, 0.80)
	_journal_overlay.visible = false
	add_child(_journal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_journal_overlay.add_child(center)

	_journal_card = PanelContainer.new()
	_journal_card.custom_minimum_size = Vector2(600, 456)
	_journal_style = _card_style()
	_journal_card.add_theme_stylebox_override("panel", _journal_style)
	center.add_child(_journal_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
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

	# Tab 3: Controls & Settings
	var ctrl_tab := VBoxContainer.new()
	ctrl_tab.name = "Controls & Settings"
	ctrl_tab.add_theme_constant_override("separation", 12)
	_tab_container.add_child(ctrl_tab)

	var keys_lbl := Label.new()
	keys_lbl.text = "A / D / Left Stick: Walk    |    SPACE / B: Dash\nX / Gamepad X: Ice Pick    |    F / RB: Crimson Flare\nQ / LT: Kerosene Flask     |    C / RT: Blasting Charge\nSHIFT + L / LB + Y: Hide in Shadow Alcove\nE / A: Interact & Steady Danforth    |    1-5: Select Choice\nR / Start: Shortwave Radio    |    TAB / Back: Field Journal"
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", COL_SNOW)
	ctrl_tab.add_child(keys_lbl)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 12)
	ctrl_tab.add_child(vol_row)
	var vl := Label.new()
	vl.text = "MASTER VOLUME:"
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.value = GameState.volume * 100.0
	_vol_slider.custom_minimum_size = Vector2(200, 20)
	_vol_slider.value_changed.connect(func(v: float):
		GameState.volume = clampf(v / 100.0, 0.0, 1.0)
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		_vol_label.text = "%d%%" % roundi(v)
	)
	vol_row.add_child(_vol_slider)
	_vol_label = Label.new()
	_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)
	vol_row.add_child(_vol_label)

	var fs_btn := Button.new()
	fs_btn.text = "TOGGLE FULLSCREEN"
	_style_button(fs_btn)
	fs_btn.pressed.connect(func():
		var mode := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	ctrl_tab.add_child(fs_btn)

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
	GameState.journal_open = next
	_journal_overlay.visible = next
	if next:
		toggle_radio(false)
		close_log()
		_refresh_journal_content()


func _refresh_journal_content() -> void:
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	_base_journal_head = "FIELD JOURNAL · SEED %s · %s" % [GameState.seed_code, d_lbl]
	_journal_head.text = _base_journal_head
	var morale_txt := "PANICKED" if GameState.danforth_panicked else ("SHAKEN" if GameState.danforth_morale < 60.0 else "STEADY")
	var lit_b := 0
	for b in GameState.beacons:
		if b["lit"]:
			lit_b += 1
	var obj := ("Beacons: %d / 3" % lit_b) if GameState.chapter == 2 else ("Murals: %d / 3" % GameState.murals_decoded.size())
	_status_label.text = "Heat: %d%%    |    Sanity: %d%%    |    Danforth: %s\nInsight: %d%%    |    Echo: %d%%    |    Battery: %d%%\nFlares: %d / 5    |    Flasks: %d    |    Charges: %d\nTool: %s    |    %s    |    Severed: %d" % [
		roundi(GameState.heat), roundi(GameState.sanity), morale_txt,
		roundi(GameState.insight), roundi(GameState.echo), roundi(GameState.battery),
		GameState.flares, GameState.flasks, GameState.charges,
		"Ice Pick" if GameState.has_pickaxe else "Fists", obj, GameState.kills,
	]
	var rom := ["I", "II", "III"]
	var s_parts := []
	for i in range(3):
		var g: String = GameState.known_glyphs[i]
		s_parts.append("%s: %s" % [rom[i], g if g != "" else "???"])
	_seals_label.text = "STAR LOCK SEALS:   " + "   ·   ".join(s_parts)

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
			var bcol := COL_CYAN if String(n["kind"]) == "mural" else COL_BRASS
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
	var best_txt := "%ds" % int(arch["best_sec"]) if int(arch["best_sec"]) > 0 else "—"
	_archive_label.text = "ARCHIVE · ENDINGS: %d / %d   ·   CLEARED: %d   ·   SEVERED: %d   ·   BEST TIME: %s" % [
		(arch["endings"] as Array).size(), GameState.ENDINGS_TOTAL, int(arch["cleared"]), int(arch["kills"]), best_txt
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
			GameState.danforth_panicked = false
			GameState.danforth_morale = minf(100.0, GameState.danforth_morale + 28.0)
			GameState.sanity = minf(100.0, GameState.sanity + 8.0)
			AudioEngine.play_sfx("flask")
			extra = "\n\n[MORALE BOOST: Danforth steadied · +8 Sanity]"
			GameState.add_journal_note("radio_ship", "note", "ARKHAM SHIP (%.1f kHz)" % float(GameState.radio_freqs["ship"]), "Radio Lock", "\"Hold steady, Dyer. Crouch in darkened alcoves with lamps off when it sweeps. Use blasting charges on glacial barriers and fractured masonry.\"")
			GameState.state_changed.emit()
		_radio_readout.text = "[ARKHAM SHIP · LOCKED]\n\"Dyer, crouch [SHIFT] in dark alcoves with your lamp off [L] to let it pass. Blast ice walls & cracked masonry with charges [C].\"%s" % extra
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
	card.custom_minimum_size = Vector2(560, 320)
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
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
	_end_title.add_theme_font_size_override("font_size", 32)
	_end_title.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_end_title)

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
	close_log()
	hide_chapter_card()
	var stamps := {
		"escape": ["SURVIVED", COL_CYAN],
		"sea_true": ["WORLD UNSEALED", COL_CYAN],
		"insight": ["RECORDED", COL_CYAN],
		"cold": ["LOST · EXPOSURE", COL_FLARE_HI],
		"madness": ["LOST · PSYCHOSIS", COL_FLARE_HI],
	}
	var st: Array = stamps.get(kind, ["FILED", COL_BRASS_HI])
	_end_stamp.text = "[ %s ]" % st[0]
	_end_stamp.add_theme_color_override("font_color", st[1])
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	_end_eyebrow.text = "DISPATCH · LOG %s · %s · SEVERED %d · INSIGHT %d%%" % [GameState.seed_code, d_lbl, GameState.kills, roundi(GameState.insight)]
	_end_title.text = title
	_end_body.text = body
	_ending_overlay.visible = true


func hide_ending() -> void:
	if _ending_overlay:
		_ending_overlay.visible = false
