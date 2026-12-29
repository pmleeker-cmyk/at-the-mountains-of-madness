extends Control
class_name HudUI
## The in-game heads-up display: vitals (top left), compass + goal plate (top
## centre), zone name and quick buttons (top right), the pocket strip (bottom
## left), the journal hint (bottom right), subtitles, and the small tags that
## float over things in the world.
##
## Layout rules that keep it calm:
## - Under the goal plate there is ONE message slot. It shows either an urgent
##   alert (Shoggoth, whiteout, aiming...) or a toast, never both stacked.
## - Quiet states (HIDDEN IN SHADOW, DEPTH COVER) are a small tag under the
##   vitals, not a banner.
## - While a dialog, journal or other menu is open, the bottom strip, messages,
##   subtitles and floating tags step aside so nothing collides with the card.
## - On campus (chapter 0) there are no vitals, alerts or status tags at all.

const COL_SNOW := MenuStyle.COL_VELLUM
const COL_BRASS := MenuStyle.COL_BRASS
const COL_BRASS_HI := MenuStyle.COL_BRASS_HI
const COL_FLARE := MenuStyle.COL_CRIMSON
const COL_FLARE_HI := MenuStyle.COL_FLARE_HI
const COL_OCHRE := Color(0.80, 0.60, 0.28)
const COL_CYAN := MenuStyle.COL_CYAN
const COL_VIOLET := MenuStyle.COL_VIOLET
const COL_THERMITE := Color(0.68, 0.96, 1.0)
const COL_STEALTH := MenuStyle.COL_VERDIGRIS

## Distance from the screen edge to every HUD group.
const EDGE := 16.0
## Widest a toast, alert or subtitle may get before it wraps to a second line.
const MSG_MAX_W := 640.0
## How solid the dark plates behind HUD text are (1.0 = fully opaque).
const PLATE_ALPHA := 0.80
## HUD type sizes. Larger than the menu scale: the HUD is read at a glance, often from a sofa.
const HUD_FS_TEXT := 14 # messages, prompts, objective, pocket strip values
const HUD_FS_LABEL := 12 # the small engraved captions (HEAT / SAN / ECHO, pocket strip names)
## Warnings teach, then trust: a warning spells out its counter keys for its first few
## encounters, then shows only the threat's name. Taking damage brings the keys back for a while.
const ADVICE_TEACH_COUNT := 3 # encounters that get the full wording
const ADVICE_REENCOUNTER_SEC := 8.0 # gap before the same warning counts as a new encounter
const ADVICE_AFTER_HIT_SEC := 20.0 # full wording returns for this long after any damage
var _advice_seen: Dictionary = {} # warning name -> encounters so far (this session)
var _advice_last_t: Dictionary = {} # warning name -> clock time it was last on screen
var _advice_head: Dictionary = {} # channel ("banner" / "danger") -> warning name showing now
var _advice_clock: float = 0.0
var _advice_full_t: float = 0.0
const COL_HUD_QUIET := Color("efe6d2", 0.86) # resting colour of HUD captions and corner buttons
## Floating world tags stay below the top-centre stack and above the subtitle line.
const TAG_TOP := 128.0
const TAG_BOTTOM := 150.0

var _hud_root: Control
var _damage_rect: ColorRect
var _frost_rect: ColorRect
var _sanity_rect: ColorRect

var _vitals_panel: PanelContainer
var _vitals_box: VBoxContainer
var _heat_row: HBoxContainer
var _heat_bar: ProgressBar
var _heat_label: Label
var _heat_delta_label: Label
var _san_row: HBoxContainer
var _san_bar: ProgressBar
var _san_label: Label
var _san_delta_label: Label
var _echo_row: HBoxContainer
var _echo_bar: ProgressBar
var _insight_row: HBoxContainer
var _insight_label: Label
var _insight_bar: ProgressBar
var _insight_tier_label: Label
var _chapter_status_pill: PanelContainer # Ch. V-VIII live mechanics readout under vitals (keeps pocket strip narrow)
var _chapter_status_label: Label
var _status_pill: PanelContainer # quiet state tag under the vitals
var _status_pill_label: Label

var _hit_edge_left: ColorRect
var _hit_edge_right: ColorRect
var _dmg_panel: PanelContainer
var _dmg_label: Label
var last_damage_attribution: String = ""

var _zone_label: Label
var _zone_actions: HBoxContainer
var _lamp_btn: Button
var _radio_btn: Button
var _mute_btn: Button
var _journal_btn: Button

var _bottom_bar: HBoxContainer
var _pack_panel: PanelContainer
var _pack_label: Label # full pocket text; shown as-is on campus, drawn as pips on expeditions
var _pack_row: HBoxContainer # the pip / gauge version of the pocket text
var _pack_camera_group: Control
var _pack_dash_group: Control
var _pack_signature: String = ""
var _alert_panel: PanelContainer
var _banner_label: Label # current banner text; on screen only while it is an urgent alert
var _banner_kind: String = "" # "critical", "notice", "status", "ambient" or ""
var _surveyor_strip: _SurveyorStrip
var _thought_panel: PanelContainer
var _thought_label: Label
var _tutorial_panel: PanelContainer
var _tutorial_label: Label
var _tutorial_skip_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _prompt_panel: PanelContainer
var _prompt_key: PanelContainer
var _prompt_label: Label
var _danger_panel: PanelContainer
var _danger_label: Label
var _danger_style_hot: StyleBox
var _danger_style_calm: StyleBox
var _objective_label: Label
var _holdout_bar: ProgressBar # thin countdown strip under the alert during the Chapter I gate holdout
var _directive_pill: PanelContainer # quiet tag: the companion's once-a-chapter directive is ready
var _directive_label: Label
var _directive_ready_t: float = 0.0 # seconds the directive has been ready this spell (full wording at first, then compact)

const GATE_HOLDOUT_SEC := 11.0 # length of the gate-unsealing holdout (GameState.gate_open_timer starts here)
const DIRECTIVE_FULL_SEC := 7.0 # how long the cue spells out the directive's name before shrinking
const VITAL_IDLE_FADE_SEC := 3.0 # seconds a full, steady meter waits before fading quietly into the corner
const VITAL_IDLE_ALPHA := 0.28 # resting opacity of a full, unchanged meter
var actors: Actors3D # set by MainGame; the HUD reads rising tendrils and falling ice from it
var game = null # set by MainGame; the HUD reads Ch. V-VIII live mechanics state from it
var _float_root: Control
var _aim_overlay: _AimTrajectoryOverlay

var _toast_timer: float = 0.0
var _thought_timer: float = 0.0
var _dmg_timer: float = 0.0
var _heat_flash_timer: float = 0.0
var _san_flash_timer: float = 0.0
var _heat_idle_t: float = 0.0
var _san_idle_t: float = 0.0
var _last_heat_track: float = 100.0
var _last_san_track: float = 100.0
var _hit_left_alpha: float = 0.0
var _hit_right_alpha: float = 0.0
var _prev_heat_sample: float = 100.0
var _heat_rate_smooth: float = 0.0
var _hud_time: float = 0.0
var _live_refresh_accum: float = 0.0
var _float_items: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	set_gameplay_visible(false)

	GameState.toast_requested.connect(_on_toast)
	GameState.field_thought.connect(_on_field_thought)
	GameState.float_text_requested.connect(_on_float_text)
	GameState.damage_taken.connect(_on_damage_taken)
	GameState.input_device_changed.connect(refresh)
	GameState.insight_tier_changed.connect(_on_insight_tier_changed)


## Runs every frame, even while a menu has the game paused, so the HUD can step
## aside the moment a dialog opens and come back when it closes.
func _process(_delta: float) -> void:
	_sync_layers()


func _make_bar(fill_col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(112, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(MenuStyle.COL_VELLUM, 0.16)
	bar.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	bar.add_theme_stylebox_override("fill", fg)
	return bar


## A dark translucent plate with an optional 1px hairline: the backing for every
## HUD group, so text reads the same over white snow and black vaults.
func _plate(alpha: float = PLATE_ALPHA, border_col: Color = Color(MenuStyle.COL_BRASS, 0.32), pad_x: int = 12, pad_y: int = 6) -> StyleBoxFlat:
	var sb := MenuStyle.strip_style(alpha, border_col)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## Styles a HUD label on the HUD's own type scale ("micro" captions, everything else text size).
func _hud_label(lbl: Label, role: String, col: Color) -> void:
	lbl.add_theme_font_size_override("font_size", HUD_FS_LABEL if role == "micro" else HUD_FS_TEXT)
	lbl.add_theme_color_override("font_color", COL_HUD_QUIET if col == MenuStyle.COL_VELLUM_DIM else col)


## Passes a warning through the teach-then-trust rule. `text` is "NAME · what to press";
## returns it whole while it is still being taught, and only NAME after that. Call with ""
## when the channel shows no warning, so its next appearance counts as a new encounter.
func _advise(channel: String, text: String) -> String:
	var cut := text.find(" · ")
	var head := text.substr(0, cut) if cut > 0 else text
	var teaches := cut > 0 and text.substr(cut).contains("[") # only wording that names a key is ever trimmed
	if head != String(_advice_head.get(channel, "")):
		_advice_head[channel] = head
		if teaches and _advice_clock - float(_advice_last_t.get(head, -INF)) > ADVICE_REENCOUNTER_SEC:
			_advice_seen[head] = int(_advice_seen.get(head, 0)) + 1
	if not teaches:
		return text
	_advice_last_t[head] = _advice_clock
	if GameState.fx_full_advice or _advice_full_t > 0.0 or int(_advice_seen.get(head, 0)) <= ADVICE_TEACH_COUNT:
		return text
	return head


func _panel(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A small flat text button for the top-right corner and the journal hint.
func _quiet_button(text: String) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = text
	btn.flat = true
	btn.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	btn.add_theme_color_override("font_color", COL_HUD_QUIET)
	btn.add_theme_color_override("font_hover_color", MenuStyle.COL_BRASS_HI)
	btn.add_theme_color_override("font_pressed_color", MenuStyle.COL_BRASS)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 2
	empty.content_margin_right = 2
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, empty)
	return btn


## Sets a label's text and lets it wrap only when it would be wider than max_w.
func _set_fitted_text(lbl: Label, text: String, max_w: float = MSG_MAX_W) -> void:
	lbl.text = text
	var font := lbl.get_theme_font("font")
	var font_size := lbl.get_theme_font_size("font_size")
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if text_w > max_w:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size.x = max_w
	else:
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.custom_minimum_size.x = 0.0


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

	_hit_edge_left = ColorRect.new()
	_hit_edge_left.anchor_left = 0.0
	_hit_edge_left.anchor_right = 0.0
	_hit_edge_left.anchor_top = 0.0
	_hit_edge_left.anchor_bottom = 1.0
	_hit_edge_left.offset_left = 0.0
	_hit_edge_left.offset_right = 44.0
	_hit_edge_left.color = Color(0.92, 0.22, 0.18, 0.0)
	_hit_edge_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hit_edge_left)

	_hit_edge_right = ColorRect.new()
	_hit_edge_right.anchor_left = 1.0
	_hit_edge_right.anchor_right = 1.0
	_hit_edge_right.anchor_top = 0.0
	_hit_edge_right.anchor_bottom = 1.0
	_hit_edge_right.offset_left = -44.0
	_hit_edge_right.offset_right = 0.0
	_hit_edge_right.color = Color(0.92, 0.22, 0.18, 0.0)
	_hit_edge_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hit_edge_right)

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

	_build_top_left()
	_build_top_right()
	_build_top_centre()
	_build_bottom()
	_build_world_tags()


## Top left: Heat / Sanity / Echo meters on one plate, with the quiet status
## tag (HIDDEN IN SHADOW, DEPTH COVER...) tucked underneath.
func _build_top_left() -> void:
	var left_col := VBoxContainer.new()
	left_col.position = Vector2(EDGE, EDGE - 4.0)
	left_col.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(left_col)

	_vitals_panel = _panel(_plate(0.42, Color(MenuStyle.COL_BRASS, 0.0), 10, 7))
	_vitals_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_col.add_child(_vitals_panel)

	_vitals_box = VBoxContainer.new()
	_vitals_box.add_theme_constant_override("separation", 7)
	_vitals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_panel.add_child(_vitals_box)

	for spec in [["HEAT", COL_OCHRE], ["SAN", COL_SNOW], ["ECHO", COL_FLARE_HI]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.text = spec[0]
		lbl.custom_minimum_size = Vector2(50, 0)
		_hud_label(lbl, "micro", COL_FLARE_HI if spec[0] == "ECHO" else MenuStyle.COL_VELLUM_DIM)
		var bar := _make_bar(spec[1])
		row.add_child(lbl)
		row.add_child(bar)
		if spec[0] == "HEAT" or spec[0] == "SAN":
			var d_lbl := Label.new()
			d_lbl.text = ""
			d_lbl.visible = false
			_hud_label(d_lbl, "micro", COL_FLARE_HI)
			row.add_child(d_lbl)
			if spec[0] == "HEAT":
				_heat_delta_label = d_lbl
			else:
				_san_delta_label = d_lbl
		_vitals_box.add_child(row)
		if spec[0] == "HEAT":
			_heat_row = row
			_heat_bar = bar
			_heat_label = lbl
		elif spec[0] == "SAN":
			_san_row = row
			_san_bar = bar
			_san_label = lbl
		else:
			_echo_row = row
			_echo_bar = bar
			_echo_row.visible = false

	_insight_row = HBoxContainer.new()
	_insight_row.add_theme_constant_override("separation", 10)
	_insight_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insight_label = Label.new()
	_insight_label.text = "INS"
	_insight_label.custom_minimum_size = Vector2(50, 0)
	_hud_label(_insight_label, "micro", COL_VIOLET)
	_insight_bar = _make_bar(COL_VIOLET)
	_insight_tier_label = Label.new()
	_insight_tier_label.text = ""
	_hud_label(_insight_tier_label, "micro", COL_VIOLET)
	_insight_row.add_child(_insight_label)
	_insight_row.add_child(_insight_bar)
	_insight_row.add_child(_insight_tier_label)
	_insight_row.visible = false
	_vitals_box.add_child(_insight_row)

	_chapter_status_pill = _panel(_plate(0.56, Color(MenuStyle.COL_BRASS, 0.42), 10, 3))
	_chapter_status_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_chapter_status_pill.visible = false
	left_col.add_child(_chapter_status_pill)
	_chapter_status_label = Label.new()
	_hud_label(_chapter_status_label, "micro", COL_SNOW)
	_chapter_status_pill.add_child(_chapter_status_label)

	_status_pill = _panel(_plate(0.62, Color(COL_STEALTH, 0.55), 10, 3))
	_status_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_status_pill.visible = false
	left_col.add_child(_status_pill)
	_status_pill_label = Label.new()
	_hud_label(_status_pill_label, "micro", COL_STEALTH)
	_status_pill.add_child(_status_pill_label)

	# Companion Field Directive: one small brass tag, only while the directive is unspent
	_directive_pill = _panel(_plate(0.50, Color(MenuStyle.COL_BRASS, 0.40), 10, 3))
	_directive_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_directive_pill.visible = false
	left_col.add_child(_directive_pill)
	_directive_label = Label.new()
	_hud_label(_directive_label, "micro", COL_BRASS_HI)
	_directive_pill.add_child(_directive_label)


## Top right: quiet zone nameplate only (quick-action clutter trimmed; keybinds still live).
func _build_top_right() -> void:
	var right_col := VBoxContainer.new()
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.offset_left = -360
	right_col.offset_right = -EDGE
	right_col.offset_top = EDGE - 4.0
	right_col.offset_bottom = 90
	right_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(right_col)

	var zone_panel := _panel(_plate(0.28, Color(MenuStyle.COL_BRASS, 0.0), 12, 5))
	zone_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	right_col.add_child(zone_panel)
	var zone_box := VBoxContainer.new()
	zone_box.add_theme_constant_override("separation", 2)
	zone_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_panel.add_child(zone_box)

	_zone_label = Label.new()
	_zone_label.text = "LAKE'S CAMP"
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zone_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_zone_label.add_theme_color_override("font_color", COL_HUD_QUIET)
	zone_box.add_child(_zone_label)

	# Keep quick buttons wired in the tree for rebind/test hooks, but hide the noisy corner strip
	_zone_actions = HBoxContainer.new()
	_zone_actions.alignment = BoxContainer.ALIGNMENT_END
	_zone_actions.add_theme_constant_override("separation", MenuStyle.GAP)
	_zone_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_actions.visible = false
	zone_box.add_child(_zone_actions)

	_lamp_btn = _quiet_button("LAMP [L]")
	_lamp_btn.pressed.connect(func():
		if GameState.is_menu_paused() or GameState.ended:
			return
		GameState.lamp_on = (not GameState.lamp_on) and GameState.battery > 0.0
		AudioEngine.play_sfx("lamp_on" if GameState.lamp_on else "lamp_off")
		GameState.note_tutorial_lamp()
		refresh()
	)
	_zone_actions.add_child(_lamp_btn)

	_radio_btn = _quiet_button("RADIO [R]")
	_radio_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.radio.toggle_radio()
	)
	_zone_actions.add_child(_radio_btn)

	_mute_btn = _quiet_button("AUDIO")
	_mute_btn.pressed.connect(func():
		GameState.muted = not GameState.muted
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		refresh()
	)
	_zone_actions.add_child(_mute_btn)


## Top centre: the brass bearing strip with the goal line on one plate, and
## under it the single message slot shared by urgent alerts and toasts.
func _build_top_centre() -> void:
	var top_col := VBoxContainer.new()
	top_col.anchor_left = 0.0
	top_col.anchor_right = 1.0
	top_col.offset_top = EDGE - 4.0
	top_col.offset_bottom = EDGE - 4.0
	top_col.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	top_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_col)

	var goal_plate := _panel(_plate(0.36, Color(MenuStyle.COL_BRASS, 0.10), 14, 5))
	goal_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_col.add_child(goal_plate)
	var goal_box := VBoxContainer.new()
	goal_box.add_theme_constant_override("separation", 3)
	goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_plate.add_child(goal_box)

	# 1931 Brass Surveyor's Bearing Strip (diegetic expedition traverse & sonar strip)
	_surveyor_strip = _SurveyorStrip.new()
	_surveyor_strip.custom_minimum_size = Vector2(500, 20)
	_surveyor_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_box.add_child(_surveyor_strip)

	# What to do next, always on screen, under the strip whose gold pointer shows where
	_objective_label = Label.new()
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_objective_label.add_theme_color_override("font_color", COL_BRASS_HI)
	goal_box.add_child(_objective_label)

	# Urgent alert (climax / weather / windup / aiming)
	_alert_panel = _panel(_plate(0.86, COL_FLARE_HI, 16, 5))
	_alert_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_alert_panel.visible = false
	top_col.add_child(_alert_panel)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_alert_panel.add_child(_banner_label)

	# Gate holdout countdown: a thin strip directly under the alert, filling as the seal gives way
	_holdout_bar = ProgressBar.new()
	_holdout_bar.custom_minimum_size = Vector2(300, 5)
	_holdout_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_holdout_bar.max_value = 1.0
	_holdout_bar.show_percentage = false
	_holdout_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb_bg := StyleBoxFlat.new()
	hb_bg.bg_color = Color(0.02, 0.02, 0.025, 0.80)
	hb_bg.border_color = Color(COL_FLARE_HI, 0.55)
	hb_bg.set_border_width_all(1)
	var hb_fill := StyleBoxFlat.new()
	hb_fill.bg_color = COL_FLARE_HI
	_holdout_bar.add_theme_stylebox_override("background", hb_bg)
	_holdout_bar.add_theme_stylebox_override("fill", hb_fill)
	_holdout_bar.visible = false
	top_col.add_child(_holdout_bar)

	# Toast notification (same slot as the alert; they never show together)
	_toast_panel = _panel(_plate(0.78, Color(MenuStyle.COL_BRASS, 0.45), 14, 5))
	_toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toast_panel.visible = false
	top_col.add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_toast_label.add_theme_color_override("font_color", COL_SNOW)
	_toast_panel.add_child(_toast_label)

	# Damage Attribution Pill: names the exact source, vital loss, and counter for 2.8s on hit
	_dmg_panel = _panel(_plate(0.88, Color(COL_FLARE_HI, 0.85), 14, 4))
	_dmg_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dmg_panel.visible = false
	top_col.add_child(_dmg_panel)
	_dmg_label = Label.new()
	_dmg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dmg_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_dmg_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.82))
	_dmg_panel.add_child(_dmg_label)


## Bottom: the low pocket strip on the left, the journal hint on the right,
## and the subtitle line floating above them.
func _build_bottom() -> void:
	_bottom_bar = HBoxContainer.new()
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_left = EDGE
	_bottom_bar.offset_right = -EDGE
	_bottom_bar.offset_top = -(EDGE - 4.0) - 30.0
	_bottom_bar.offset_bottom = -(EDGE - 4.0)
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_bottom_bar)

	# Bottom-left pocket strip (quiet, frameless, zero visual clutter)
	_pack_panel = _panel(_plate(0.28, Color(MenuStyle.COL_BRASS, 0.0), 10, 4))
	_pack_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pack_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bottom_bar.add_child(_pack_panel)
	var pack_box := HBoxContainer.new()
	pack_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pack_panel.add_child(pack_box)

	_pack_label = Label.new()
	_pack_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_label(_pack_label, "caption", MenuStyle.COL_VELLUM)
	pack_box.add_child(_pack_label)

	_pack_row = HBoxContainer.new()
	_pack_row.add_theme_constant_override("separation", 14)
	_pack_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack_box.add_child(_pack_row)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(spacer)

	# Bottom-right journal hint (frameless at rest; brass hairline on hover/focus)
	_journal_btn = _quiet_button("[TAB] JOURNAL")
	_journal_btn.flat = false
	_journal_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var j_style := _plate(0.42, Color(MenuStyle.COL_BRASS, 0.0), 12, 4)
	var j_hover := _plate(0.86, MenuStyle.COL_BRASS, 12, 4)
	_journal_btn.add_theme_stylebox_override("normal", j_style)
	_journal_btn.add_theme_stylebox_override("hover", j_hover)
	_journal_btn.add_theme_stylebox_override("pressed", j_hover)
	_journal_btn.add_theme_stylebox_override("focus", MenuStyle.focus_style())
	_journal_btn.pressed.connect(func():
		var m := get_parent().get_node_or_null("ModalsUI")
		if m:
			m.journal.toggle_journal()
	)
	_bottom_bar.add_child(_journal_btn)

	# Solo Dyer field observation subtitle: centred, sitting clear above the strip
	var sub_col := VBoxContainer.new()
	sub_col.anchor_left = 0.0
	sub_col.anchor_right = 1.0
	sub_col.anchor_top = 1.0
	sub_col.anchor_bottom = 1.0
	sub_col.offset_top = -160
	sub_col.offset_bottom = -(EDGE - 4.0) - 30.0 - MenuStyle.GAP
	sub_col.alignment = BoxContainer.ALIGNMENT_END
	sub_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(sub_col)

	_thought_panel = _panel(_plate(0.72, Color(0, 0, 0, 0), 16, 5))
	_thought_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_thought_panel.visible = false
	sub_col.add_child(_thought_panel)
	_thought_label = Label.new()
	_thought_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thought_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_thought_label.add_theme_color_override("font_color", COL_SNOW)
	_thought_panel.add_child(_thought_label)

	# Part 5 Guided Opening prompt: one short sentence in Dyer's voice + clickable Skip button
	_tutorial_panel = _panel(_plate(0.84, Color(MenuStyle.COL_BRASS, 0.58), 14, 6))
	_tutorial_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_panel.visible = false
	sub_col.add_child(_tutorial_panel)
	var tut_row := HBoxContainer.new()
	tut_row.add_theme_constant_override("separation", 14)
	tut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tut_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.add_child(tut_row)
	_tutorial_label = Label.new()
	_tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_tutorial_label.add_theme_color_override("font_color", COL_SNOW)
	tut_row.add_child(_tutorial_label)
	_tutorial_skip_btn = _quiet_button("SKIP")
	_tutorial_skip_btn.name = "TutorialSkipBtn"
	_tutorial_skip_btn.add_theme_color_override("font_color", COL_BRASS_HI)
	_tutorial_skip_btn.pressed.connect(func():
		AudioEngine.play_sfx("paper", -6.0)
		GameState.skip_tutorial(true)
		refresh()
	)
	tut_row.add_child(_tutorial_skip_btn)


## The small tags that float over things in the world: the brass "[E] ..."
## prompt and the red danger warning.
func _build_world_tags() -> void:
	# World-projected interaction prompt: a keycap, then what the key does
	_prompt_panel = _panel(_plate(0.90, MenuStyle.COL_BRASS, 8, 4))
	_prompt_panel.visible = false
	_hud_root.add_child(_prompt_panel)
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 8)
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(prompt_row)
	_prompt_key = MenuStyle.keycap("E")
	prompt_row.add_child(_prompt_key)
	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_prompt_label.add_theme_color_override("font_color", COL_SNOW)
	prompt_row.add_child(_prompt_label)

	# World-projected danger warning (red: never used for anything helpful)
	_danger_style_hot = _plate(0.92, COL_FLARE_HI, 10, 4)
	(_danger_style_hot as StyleBoxFlat).bg_color = Color(0.20, 0.05, 0.04, 0.92)
	_danger_style_calm = _plate(0.48, Color(MenuStyle.COL_BRASS, 0.22), 8, 3)
	_danger_panel = _panel(_danger_style_hot)
	_danger_panel.visible = false
	_hud_root.add_child(_danger_panel)
	_danger_label = Label.new()
	_danger_label.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	_danger_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.80))
	_danger_panel.add_child(_danger_label)


func set_gameplay_visible(vis: bool) -> void:
	if _hud_root:
		_hud_root.visible = vis
	# Every scene change passes through here first, so messages left over from
	# the last scene (a creature warning, a field thought) never follow the
	# player onto campus or into the next chapter.
	clear_transients()
	_heat_idle_t = 0.0
	_san_idle_t = 0.0
	_last_heat_track = GameState.heat
	_last_san_track = GameState.sanity
	if _heat_row:
		_heat_row.modulate.a = 1.0
	if _san_row:
		_san_row.modulate.a = 1.0
	if _vitals_panel:
		_vitals_panel.modulate.a = 1.0
	_prev_heat_sample = GameState.heat
	_heat_rate_smooth = 0.0


## Clears ephemeral messages, thoughts, alerts, damage markers, and floating labels.
func clear_transients() -> void:
	_toast_timer = 0.0
	_thought_timer = 0.0
	_dmg_timer = 0.0
	_heat_flash_timer = 0.0
	_san_flash_timer = 0.0
	_hit_left_alpha = 0.0
	_hit_right_alpha = 0.0
	if _banner_label:
		_banner_label.text = ""
	_banner_kind = ""
	if _alert_panel:
		_alert_panel.visible = false
	if _toast_panel:
		_toast_panel.visible = false
		_thought_panel.visible = false
		_prompt_panel.visible = false
		_danger_panel.visible = false
	if _tutorial_panel:
		_tutorial_panel.visible = false
	if _dmg_panel:
		_dmg_panel.visible = false
	if _heat_delta_label:
		_heat_delta_label.visible = false
	if _san_delta_label:
		_san_delta_label.visible = false
	if _hit_edge_left:
		_hit_edge_left.color.a = 0.0
	if _hit_edge_right:
		_hit_edge_right.color.a = 0.0
	for it in _float_items:
		var lbl: Label = it["label"]
		if is_instance_valid(lbl):
			lbl.queue_free()
	_float_items.clear()


## True while a dialog, journal, puzzle, chapter card or the ending is on top.
func _menu_on_top() -> bool:
	return GameState.is_menu_paused() or GameState.ended


## Decides which of the overlapping-prone parts may be on screen right now.
func _sync_layers() -> void:
	if not _bottom_bar:
		return
	var covered := _menu_on_top()
	var on_campus := GameState.chapter == 0
	_bottom_bar.visible = not covered
	# One message slot: a critical alert beats a toast, a toast beats a standing notice.
	var toast_live := _toast_timer > 0.0
	var alert_on := (not covered) and (not on_campus) and _banner_label.text != "" \
		and (_banner_kind == "critical" or (_banner_kind == "notice" and not toast_live))
	_alert_panel.visible = alert_on
	_toast_panel.visible = toast_live and not alert_on and not covered
	if _dmg_panel:
		_dmg_panel.visible = (not covered) and (not on_campus) and _dmg_timer > 0.0 and _dmg_label.text != ""
	if _chapter_status_pill:
		_chapter_status_pill.visible = (not covered) and (not on_campus) and _chapter_status_label.text != ""
	_status_pill.visible = (not covered) and (not on_campus) and _banner_kind == "status" and _banner_label.text != ""
	var tut_prompt := GameState.get_tutorial_prompt()
	var show_tut := (not covered) and tut_prompt != ""
	if _tutorial_panel:
		_tutorial_panel.visible = show_tut
		if show_tut:
			var full_tut := "DYER: \"%s\"" % tut_prompt
			if _tutorial_label.text != full_tut:
				_set_fitted_text(_tutorial_label, full_tut, 660.0)
	_thought_panel.visible = _thought_timer > 0.0 and not covered and not show_tut
	if _holdout_bar:
		_holdout_bar.visible = (not covered) and gate_holdout_active()
		if _holdout_bar.visible:
			_holdout_bar.value = gate_holdout_progress()
	if _directive_pill:
		# Stays out of the way of an aim, a critical alert and the stealth tag's slot stays its own
		_directive_pill.visible = (not covered) and (not on_campus) and GameState.started \
			and GameState.can_trigger_companion_directive() and not GameState.aim_active
		if _directive_pill.visible:
			_directive_label.text = companion_directive_cue()
			_directive_pill.modulate.a = 1.0 if _directive_ready_t < DIRECTIVE_FULL_SEC else 0.62
	if covered:
		_prompt_panel.visible = false
		_danger_panel.visible = false


## True during Chapter I's gate-unsealing holdout: the seal is giving way and the
## player must hold the threshold until it opens.
func gate_holdout_active() -> bool:
	return GameState.escape_active and GameState.escape_mode == "open" and not GameState.gate_opened


## 0 (holdout just begun) .. 1 (gate about to open).
func gate_holdout_progress() -> float:
	return clampf(1.0 - GameState.gate_open_timer / GATE_HOLDOUT_SEC, 0.0, 1.0)


## The directive cue's wording: the directive's name for the first few seconds it
## is ready, then just a brass diamond and the radio key.
func companion_directive_cue() -> String:
	if not GameState.can_trigger_companion_directive():
		return ""
	var comp: Dictionary = GameState.ScholarRPGScript.COMPANIONS.get(GameState.equipped_companion, {})
	var dname := String(comp.get("directive_name", "FIELD DIRECTIVE"))
	var text := "◆ %s READY · RADIO [R]" % dname if _directive_ready_t < DIRECTIVE_FULL_SEC else "◆ DIRECTIVE · [R]"
	return GameState.key_text(text)


## A short uppercase name in the pocket strip, e.g. FLARES.
func _pack_caption(text: String, col: Color = MenuStyle.COL_VELLUM_DIM) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_label(lbl, "micro", col)
	return lbl


## A count or value in the pocket strip, e.g. the 3 in CAMERA 3.
func _pack_value(text: String, col: Color = MenuStyle.COL_VELLUM) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_label(lbl, "caption", col)
	return lbl


## The bare key name for a hint such as "[V]", following controller / rebinds.
func _key_name(hint: String) -> String:
	return GameState.key_text(hint).trim_prefix("[").trim_suffix("]")


## One group in the pocket strip: clean open spacing instead of noisy vertical divider pipes.
func _pack_group(parts: Array) -> HBoxContainer:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in parts:
		group.add_child(part)
	_pack_row.add_child(group)
	return group


## Rebuilds the expedition pocket strip as pips and gauges. status_count < 0
## means the chapter status is free text shown in _chapter_status_pill under vitals
## rather than widening the bottom strip.
func _rebuild_pack_row(status_name: String, status_count: int, status_col: Color) -> void:
	_pack_camera_group = null
	_pack_dash_group = null
	for child in _pack_row.get_children():
		_pack_row.remove_child(child)
		child.queue_free()

	var pad := GameState.using_controller
	var flare_parts: Array = [MenuStyle.keycap(_key_name("[F]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("FLARES"), _Pips.new(GameState.flares, 5, COL_FLARE_HI)]
	if GameState.thermite_flares > 0:
		flare_parts.append(_Pips.new(GameState.thermite_flares, GameState.thermite_flares, COL_THERMITE))
	_pack_group(flare_parts)

	var lamp_lit := GameState.lamp_on and not GameState.lamp_hooded and GameState.battery > 0.0
	var lamp_col := COL_FLARE_HI if GameState.battery < 20.0 else (COL_BRASS_HI if lamp_lit else Color(MenuStyle.COL_VELLUM, 0.45))
	_pack_group([_pack_caption("LAMP"), _Gauge.new(GameState.battery / 100.0, lamp_col)])

	_pack_camera_group = _pack_group([MenuStyle.keycap(_key_name("[V]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("CAM"), _pack_value(str(GameState.flashbulbs))])
	_pack_camera_group.visible = GameState.flashbulbs > 0 or GameState.camera_cd > 0.0
	_pack_dash_group = _pack_group([MenuStyle.keycap(_key_name("[SPACE]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("DASH")])

	# Hide zero-progress Chapter I mural pips while still at Lake's Camp / Glacier so the strip stays spare
	var show_status_pips := status_count >= 0 and (status_count > 0 or GameState.chapter != 1 or GameState.player_x >= GameState.ruins_start_x - 10.0)
	if show_status_pips:
		_pack_group([_pack_caption(status_name), _Pips.new(status_count, 3, status_col, true)])

	if GameState.has_pickaxe:
		_pack_group([MenuStyle.keycap(_key_name("[X]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("TEMP. PICK" if GameState.pick_tempered else "PICK", COL_BRASS_HI if GameState.pick_tempered else MenuStyle.COL_VELLUM_DIM)])
	if GameState.flasks > 0:
		_pack_group([MenuStyle.keycap(_key_name("[Q]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("FLASK"), _pack_value(str(GameState.flasks))])
	if GameState.charges > 0:
		_pack_group([MenuStyle.keycap(_key_name("[C]"), MenuStyle.COL_BRASS_HI, pad), _pack_caption("CHARGE"), _pack_value(str(GameState.charges))])


func _sync_vitals_bars() -> void:
	if not _heat_bar:
		return
	var in_study := GameState.chapter == 0
	_heat_bar.value = GameState.heat
	_san_bar.value = GameState.sanity
	_echo_bar.value = GameState.echo
	_echo_row.visible = (not in_study) and GameState.echo >= 5.0
	if _insight_row and _insight_bar:
		_insight_row.visible = (not in_study) and GameState.insight >= 1.0
		_insight_bar.value = GameState.insight
		if _insight_tier_label:
			var tier := GameState.get_insight_tier()
			_insight_tier_label.text = "AWAKENED" if tier >= 3 else ("FRACTURED" if tier == 2 else ("LIMINAL" if tier == 1 else "%d" % roundi(GameState.insight)))


func refresh() -> void:
	if not _heat_bar:
		return
	var in_study := GameState.chapter == 0
	if _vitals_box:
		_vitals_box.visible = not in_study
		_vitals_panel.visible = not in_study
	_sync_vitals_bars()

	var z := GameState.get_current_zone()
	_zone_label.text = String(z.get("label", "LAKE'S CAMP"))
	_lamp_btn.visible = not in_study
	_lamp_btn.text = GameState.key_text("LAMP HOODED" if GameState.lamp_hooded else ("LAMP [L]" if (GameState.lamp_on and GameState.battery > 0.0) else "LAMP OFF [L]"))
	_radio_btn.text = GameState.key_text("RADIO [R]")
	var show_mute_key := (not GameState.using_controller) or GameState.pad_label("toggle_mute") != "?"
	_mute_btn.text = GameState.key_text(("MUTED [M]" if GameState.muted else "AUDIO [M]") if show_mute_key else ("MUTED" if GameState.muted else "AUDIO"))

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
	# The chapter's own progress: a "n of 3" counter where there is one, else a line of text.
	var obj := "MURALS %d/3" % GameState.murals_decoded.size()
	var status_name := "MURALS"
	var status_count := GameState.murals_decoded.size()
	var status_col: Color = COL_CYAN
	if in_study:
		var ready_n := GameState.get_ready_letters().size()
		var mail_suffix := ("  ·  ✉ %d MAIL READY" % ready_n) if ready_n > 0 else ""
		obj = "%s  ·  MISKATONIC UNIVERSITY%s" % [GameState.get_campus_date_label(), mail_suffix]
	elif GameState.chapter == 8:
		obj = "MIDNIGHT WATCH" # the goal line carries the live countdown; a second, slower-refreshing copy here disagreed with it
		status_count = -1
	elif GameState.chapter == 7:
		obj = "EIBON THRESHOLD · COMMORIOM"
		status_count = -1
	elif GameState.chapter == 6:
		obj = GameState.dunwich_hud_status
		status_count = -1
	elif GameState.chapter == 5:
		obj = GameState.innsmouth_hud_status
		status_count = -1
	elif GameState.chapter == 4:
		obj = "WARDS %d/3" % lit_b
		status_name = "WARDS"
		status_count = lit_b
		status_col = COL_BRASS_HI
	elif GameState.chapter == 3:
		obj = "PYLONS %d/3" % att_p
		status_name = "PYLONS"
		status_count = att_p
		status_col = COL_VIOLET
	elif GameState.chapter == 2:
		obj = "BEACONS %d/3" % lit_b
		status_name = "BEACONS"
		status_count = lit_b
	if status_count < 0:
		status_name = obj

	if _chapter_status_label:
		_chapter_status_label.text = status_name if (not in_study and status_count < 0 and status_name != "") else ""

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
	# On campus the plain line is all there is; on expeditions the same facts
	# are drawn as pips and gauges, rebuilt only when something changed.
	_pack_label.visible = in_study
	_pack_row.visible = not in_study
	var near_ruins := GameState.chapter != 1 or GameState.player_x >= GameState.ruins_start_x - 10.0
	var cam_shown := GameState.flashbulbs > 0 or GameState.camera_cd > 0.0
	var signature := "%s|%s|%s|%s|%s|%s|%d|%d|%s" % [
		_pack_label.text, GameState.lamp_on, GameState.lamp_hooded, in_study, near_ruins, cam_shown,
		GameState.custom_keybinds.hash(), GameState.custom_joybinds.hash(), GameState.using_controller,
	]
	if signature != _pack_signature:
		_pack_signature = signature
		if not in_study:
			_rebuild_pack_row(status_name, status_count, status_col)

	var banner_col: Color = COL_BRASS_HI
	_banner_kind = "critical"
	if GameState.aim_active:
		var is_therm_aim := GameState.aim_kind == "flare" and GameState.thermite_flares > 0
		var tool_lbl := "THERMITE [F]" if is_therm_aim else ("FLARE [F]" if GameState.aim_kind == "flare" else "CHARGE [C]")
		_banner_label.text = "AIMING %s · RELEASE TO THROW" % tool_lbl
		banner_col = COL_THERMITE if is_therm_aim else (COL_FLARE_HI if GameState.aim_kind == "flare" else COL_BRASS_HI)
	elif GameState.chapter == 5 and GameState.shoggoth_windup > 0.0:
		_banner_label.text = "▲ DEEP ONE LUNGING · DASH [SPACE] OR FLARE [F]"
		banner_col = COL_FLARE_HI
	elif GameState.chapter == 7 and GameState.shoggoth_windup > 0.0:
		_banner_label.text = "▲ VOORMIS POUNCING · DASH [SPACE] OR FLARE [F]"
		banner_col = COL_FLARE_HI
	elif GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0:
		_banner_label.text = "▲ SHOGGOTH LASHING · DASH [SPACE] OR DROP [S+SPACE]"
		banner_col = COL_FLARE_HI
	elif GameState.shoggoth_windup > 0.0:
		_banner_label.text = "▲ SHOGGOTH COILING · DASH [SPACE] OR FLARE [F]"
		banner_col = COL_FLARE_HI
	elif actors != null and not actors.elder_node.is_empty() and float(actors.elder_node.get("drone_windup", 0.0)) > 0.0:
		_banner_label.text = "✦ ELDER PIPING · DOUSE [L] OR FLASH [V]"
		banner_col = COL_CYAN
	elif GameState.chapter == 6 and game != null and game.dunwich.shock_telegraph > 0.0 and not game.dunwich.banished:
		_banner_label.text = "▲ UNSEEN TREMOR · DASH [SPACE] OR JUMP [W]!"
		banner_col = COL_VIOLET
	elif GameState.chapter == 5 and game != null and game.innsmouth.tide_level >= 1.25 and GameState.player_y < 0.85 and not bool(GameState.get_current_zone().get("indoor", false)):
		_banner_label.text = "▲ SPRING TIDE SURGE · CLIMB TO HIGHER LEDGE!"
		banner_col = COL_CYAN
	elif GameState.chapter == 8 and GameState.stregoicavar_eclipse_timer > 0.0:
		_banner_label.text = "✦ MIDSUMMER ECLIPSE · ALL SPANS SOLID (%.1fS) — SHATTER THE BLACK STONE!" % GameState.stregoicavar_eclipse_timer
		banner_col = COL_CYAN
		_banner_kind = "notice"
	elif GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0 and absf(GameState.player_x - GameState.stregoicavar_shadow_x) < 3.4:
		_banner_label.text = "✦ MONOLITH SHADOW · STEP CLEAR OR SEEK WATCH-FIRE!"
		banner_col = COL_VIOLET
	elif GameState.escape_active and GameState.escape_mode == "seal":
		var dist := maxi(0, roundi(GameState.player_x - GameState.stove_x))
		_banner_label.text = "▲ COLLAPSE IN PROGRESS · FLEE TO LAKE'S CAMP (%dM)" % dist
		banner_col = COL_FLARE_HI
		_banner_kind = "notice"
	elif GameState.escape_active and GameState.escape_mode == "open":
		_banner_kind = "notice"
		if not GameState.gate_opened:
			_banner_label.text = "▲ GATE UNSEALING · HOLD THE THRESHOLD (%.1fS)" % maxf(0.0, GameState.gate_open_timer)
			banner_col = COL_FLARE_HI
		else:
			_banner_label.text = "✦ THE FIVE-POINTED GATE IS OPEN · STEP BEYOND"
			banner_col = COL_CYAN
	elif GameState.gust_state in ["active", "blowing"]:
		_banner_label.text = "◆ KATABATIC WHITEOUT · SHELTERED" if GameState.sheltered_wind else "▲ KATABATIC WHITEOUT · CROUCH [S/SHIFT] OR CAIRN"
		banner_col = COL_CYAN if GameState.sheltered_wind else COL_FLARE_HI
		if GameState.sheltered_wind:
			_banner_kind = "notice"
	elif GameState.gust_state == "warn":
		_banner_label.text = "KATABATIC GALE RISING · TAKE COVER"
		banner_col = COL_OCHRE
		_banner_kind = "notice"
	elif GameState.is_lamp_sputtering():
		_banner_label.text = "LAMP SPUTTERING · STAND STILL + [X] TO KNOCK"
		banner_col = COL_BRASS_HI
		_banner_kind = "status"
	elif GameState.in_low_tunnel:
		_banner_label.text = "CONCEALED IN LOW ARCH CULVERT"
		_banner_kind = "status"
	elif GameState.hidden_full:
		_banner_label.text = "CONCEALED · LAMP HOODED" if GameState.lamp_hooded else "HIDDEN IN SHADOW"
		_banner_kind = "status"
	elif GameState.hidden:
		_banner_label.text = "KILL HEADLAMP [L] TO HIDE"
		_banner_kind = "status"
	elif GameState.depth_cover_active:
		_banner_label.text = "DEPTH COVER (-35% ECHO)"
		_banner_kind = "status"
	elif GameState.frost_buffer_timer > 0.0:
		_banner_label.text = "FROST SHIELD · %dS" % ceili(GameState.frost_buffer_timer)
		banner_col = COL_BRASS_HI
		_banner_kind = "status"
	elif GameState.chapter == 0 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "MISKATONIC CAMPUS · ARKHAM, OCTOBER 1931"
		_banner_kind = "ambient"
	elif GameState.chapter == 4 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER IV · MISKATONIC CAMPUS WARDS (%d / 3)" % lit_b
		_banner_kind = "ambient"
	elif GameState.chapter == 3 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER III · ATTUNE ASTRAL PYLONS (%d / 3)" % att_p
		_banner_kind = "ambient"
	elif GameState.chapter == 2 and GameState.chapter_transition_timer <= 0.0:
		_banner_label.text = "CHAPTER II · IGNITE ELDER BEACONS (%d / 3)" % lit_b
		_banner_kind = "ambient"
	else:
		_banner_label.text = ""
		_banner_kind = ""
	if _banner_kind == "critical" and not GameState.aim_active:
		_banner_label.text = _advise("banner", _banner_label.text)
	else:
		_advise("banner", "")
	# "ambient" lines only repeat the zone name and the pocket-strip counter, so
	# they are kept as text but never drawn. "status" lines go to the quiet tag.
	_set_fitted_text(_banner_label, GameState.key_text(_banner_label.text))
	_banner_label.add_theme_color_override("font_color", banner_col)
	(_alert_panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(banner_col, 0.85)
	_status_pill_label.text = _banner_label.text if _banner_kind == "status" else ""
	_sync_layers()
	if _surveyor_strip:
		_surveyor_strip.queue_redraw()


static func simulate_ballistic_arc(kind: String, vx: float, vy: float, steps: int = 26, step_dt: float = 0.05, flares: Array = []) -> Dictionary:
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
				if not GameState.is_platform_solid_at(plat, flares):
					continue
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
	_advice_clock += dt
	_advice_full_t = maxf(0.0, _advice_full_t - dt)
	if GameState.started and not GameState.ended and not GameState.is_menu_paused():
		_sync_vitals_bars()
		_live_refresh_accum += dt
		if _live_refresh_accum >= 0.12:
			_live_refresh_accum = 0.0
			refresh()
	# A toast's clock only runs while it is actually on screen, so one that had
	# to wait behind a critical alert still gets its full reading time.
	if _toast_timer > 0.0 and not _alert_panel.visible:
		_toast_timer -= dt
	if _thought_timer > 0.0:
		_thought_timer -= dt
	if _dmg_timer > 0.0:
		_dmg_timer = maxf(0.0, _dmg_timer - dt)
	if _heat_flash_timer > 0.0:
		_heat_flash_timer = maxf(0.0, _heat_flash_timer - dt)
	if _san_flash_timer > 0.0:
		_san_flash_timer = maxf(0.0, _san_flash_timer - dt)
	_hit_left_alpha = maxf(0.0, _hit_left_alpha - dt * 1.15)
	_hit_right_alpha = maxf(0.0, _hit_right_alpha - dt * 1.15)
	if GameState.can_trigger_companion_directive() and not _menu_on_top():
		_directive_ready_t += dt
	elif not GameState.can_trigger_companion_directive():
		_directive_ready_t = 0.0 # spent, or a new chapter not begun: spell it out again next time
	_sync_layers()

	# Quiet HUD: fade full, unchanged Heat/Sanity meters into the corner and snap them back the instant they drop or matter
	if GameState.started and not GameState.is_menu_paused() and GameState.chapter > 0:
		var heat_busy := absf(GameState.heat - _last_heat_track) > 0.12 or GameState.heat < 92.0 or _heat_flash_timer > 0.0 or GameState.frost_buffer_timer > 0.0 or GameState.gust_intensity > 0.15
		_heat_idle_t = 0.0 if heat_busy else (_heat_idle_t + dt)
		_last_heat_track = GameState.heat
		var san_busy := absf(GameState.sanity - _last_san_track) > 0.12 or GameState.sanity < 92.0 or _san_flash_timer > 0.0
		_san_idle_t = 0.0 if san_busy else (_san_idle_t + dt)
		_last_san_track = GameState.sanity
		var h_target := VITAL_IDLE_ALPHA if _heat_idle_t >= VITAL_IDLE_FADE_SEC else 1.0
		var s_target := VITAL_IDLE_ALPHA if _san_idle_t >= VITAL_IDLE_FADE_SEC else 1.0
		if _heat_row:
			_heat_row.modulate.a = 1.0 if heat_busy else lerpf(_heat_row.modulate.a, h_target, clampf(dt * 3.0, 0.0, 1.0))
		if _san_row:
			_san_row.modulate.a = 1.0 if san_busy else lerpf(_san_row.modulate.a, s_target, clampf(dt * 3.0, 0.0, 1.0))
		if _vitals_panel:
			var all_quiet := (not heat_busy) and (not san_busy) and _heat_idle_t >= VITAL_IDLE_FADE_SEC and _san_idle_t >= VITAL_IDLE_FADE_SEC and (not _echo_row.visible) and (not _insight_row.visible)
			var p_target := 0.36 if all_quiet else 1.0
			_vitals_panel.modulate.a = 1.0 if not all_quiet else lerpf(_vitals_panel.modulate.a, p_target, clampf(dt * 3.0, 0.0, 1.0))

	if is_instance_valid(_pack_camera_group):
		_pack_camera_group.visible = GameState.flashbulbs > 0 or GameState.camera_cd > 0.0
		_pack_camera_group.modulate.a = 0.40 if (GameState.camera_cd > 0.0 or GameState.flashbulbs <= 0) else 1.0
	if is_instance_valid(_pack_dash_group):
		_pack_dash_group.modulate.a = 0.36 if GameState.dash_cd > 0.0 else 0.62
	if _pack_panel:
		var pack_active := GameState.chapter == 0 or GameState.aim_active or GameState.battery < 25.0 or GameState.flares <= 1 or GameState.dash_cd > 0.0 or GameState.camera_cd > 0.0
		_pack_panel.modulate.a = 1.0 if pack_active else 0.78

	_damage_rect.color.a = clampf(GameState.hit_flash * 0.65, 0.0, 0.45)
	if _hit_edge_left:
		_hit_edge_left.color.a = clampf(_hit_left_alpha, 0.0, 0.55)
	if _hit_edge_right:
		_hit_edge_right.color.a = clampf(_hit_right_alpha, 0.0, 0.55)
	_frost_rect.color.a = clampf((64.0 - GameState.heat) / 140.0 + GameState.gust_intensity * 0.14, 0.0, 0.34)
	if _heat_bar:
		var h_fg := _heat_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if h_fg:
			var hf := clampf((_heat_flash_timer - 1.15) / 0.45, 0.0, 1.0)
			var base_hcol := COL_BRASS_HI if GameState.frost_buffer_timer > 0.0 else COL_OCHRE
			h_fg.bg_color = base_hcol.lerp(Color(1.0, 0.34, 0.28), hf)
	if _heat_delta_label:
		_heat_delta_label.visible = _heat_flash_timer > 0.0 and _heat_delta_label.text != ""
		_heat_delta_label.modulate.a = clampf(_heat_flash_timer * 1.4, 0.0, 1.0)
	if _san_bar:
		var s_fg := _san_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if s_fg:
			var sf := clampf((_san_flash_timer - 1.15) / 0.45, 0.0, 1.0)
			s_fg.bg_color = COL_SNOW.lerp(Color(1.0, 0.34, 0.34), sf)
	if _san_delta_label:
		_san_delta_label.visible = _san_flash_timer > 0.0 and _san_delta_label.text != ""
		_san_delta_label.modulate.a = clampf(_san_flash_timer * 1.4, 0.0, 1.0)
	if _heat_label and dt > 0.0001 and GameState.started and not GameState.is_menu_paused():
		var h_rate := (GameState.heat - _prev_heat_sample) / dt
		_prev_heat_sample = GameState.heat
		if _heat_flash_timer <= 0.0 and absf(h_rate) < 35.0:
			_heat_rate_smooth = lerpf(_heat_rate_smooth, h_rate, clampf(dt * 4.0, 0.0, 1.0))
		if _heat_flash_timer > 1.1:
			_heat_label.text = "HEAT ◆" if GameState.frost_buffer_timer > 0.0 else "HEAT"
			_heat_label.add_theme_color_override("font_color", COL_FLARE_HI)
		elif GameState.frost_buffer_timer > 0.0:
			_heat_label.text = "HEAT ◆"
			_heat_label.add_theme_color_override("font_color", COL_BRASS_HI)
		elif _heat_rate_smooth > 0.45:
			_heat_label.text = "HEAT ▲"
			_heat_label.add_theme_color_override("font_color", COL_BRASS_HI)
		elif _heat_rate_smooth < -0.75:
			_heat_label.text = "HEAT ▼"
			_heat_label.add_theme_color_override("font_color", COL_CYAN)
		else:
			_heat_label.text = "HEAT"
			_heat_label.add_theme_color_override("font_color", COL_HUD_QUIET)
	if _sanity_rect:
		if GameState.sanity < 45.0:
			var strain := clampf((45.0 - GameState.sanity) / 45.0, 0.0, 1.0)
			var pulse := 0.55 + 0.45 * sin(_hud_time * (2.4 + strain * 2.2))
			_sanity_rect.color.a = strain * 0.16 * pulse
		else:
			_sanity_rect.color.a = 0.0
	if _san_label:
		var slip := (not GameState.fx_steady_instruments) and GameState.sanity < 35.0 and fmod(_hud_time, 6.4) > 6.18
		_san_label.text = ("CRACK" if GameState.sanity < 20.0 else "MIND") if slip else "SAN"
		_san_label.add_theme_color_override("font_color", COL_FLARE_HI if (slip or GameState.sanity < 25.0) else Color(0.84, 0.79, 0.68, 0.85))
	if _journal_btn:
		if (not GameState.fx_steady_instruments) and GameState.sanity < 20.0:
			_journal_btn.text = GameState.key_text("[TAB] JOURNAL · IT KNOWS")
			_journal_btn.add_theme_color_override("font_color", COL_FLARE_HI)
		else:
			_journal_btn.text = GameState.key_text("[TAB] JOURNAL")
			_journal_btn.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.82))
	if _surveyor_strip:
		_surveyor_strip.pulse_time = _hud_time
		_surveyor_strip.queue_redraw()
	if _aim_overlay:
		_aim_overlay.cam = cam
		_aim_overlay.actors = actors
		_aim_overlay.pulse_time = _hud_time
		_aim_overlay.queue_redraw()

	var dyer_rect := get_dyer_screen_rect(cam)
	var view := get_viewport_rect().size

	# Update floating 3D->2D world texts (kept clear of Dyer's head and body)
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
			var fsz := lbl.get_combined_minimum_size()
			var fpos := p2 - fsz * 0.5
			fpos = _push_clear_of_dyer(fpos, fsz, dyer_rect, view, float(it["wx"]) - GameState.player_x)
			lbl.position = fpos
			lbl.modulate.a = clampf(float(it["life"]) * 1.4, 0.0, 1.0)

	_update_objective()
	_update_danger_tag(cam, dyer_rect)

	# Diegetic interaction prompt projected over the nearest 3D object
	if not GameState.started or GameState.is_menu_paused() or GameState.ended or not cam or GameState.aim_active:
		_prompt_panel.visible = false
		return

	var p_text := ""
	var p_wx := GameState.player_x
	var p_wy := GameState.player_y + 2.45
	var p_elder := false
	var h := GameState.get_nearest_hotspot(2.9)
	if not h.is_empty() and not (h["id"] == "gate" and GameState.escape_active):
		var h_lbl := String(h["label"])
		var h_kind := String(h.get("kind", ""))
		if h_kind == "mural" and String(h["id"]) == GameState.shifted_mural_id and not GameState.shifted_mural_redecoded:
			h_lbl += " (ALTERED RELIEF)"
		p_elder = h_kind in ["mural", "beacon", "pylon", "gate", "zann_pipe", "yith_scroll"] or (h_kind == "elder_tablet" and GameState.chapter in [1, 2, 3, 7])
		p_text = "[E] %s%s" % ["✦ " if p_elder else "", h_lbl]
		p_wx = float(h["x"])
		p_wy = float(h.get("y", 0.0)) + 2.28
	elif GameState.chapter == 6 and not GameState.ch6_horror_visible and GameState.ch6_verses_done < 3 and absf(GameState.ch6_horror_x - GameState.player_x) <= 8.5:
		p_text = "[E] Scatter Powder of Ibn-Ghazi (Reveal Horror)"
		p_wx = GameState.ch6_horror_x
		p_wy = 2.35
	else:
		var near_iw := false
		for iw in GameState.ice_walls:
			if absf(float(iw["x"]) - GameState.player_x) < 2.8 and GameState.player_y < 1.5:
				p_text = "[C] Blast Ice Wall · [X] Chip" if GameState.charges > 0 else "[X] Chip Ice Wall"
				p_wx = float(iw["x"])
				p_wy = 2.45
				near_iw = true
				break
		if not near_iw and GameState.player_y < 0.5 and not GameState.in_low_tunnel:
			for tun in GameState.low_tunnels:
				var tx0: float = float(tun["x0"])
				var tx1: float = float(tun["x1"])
				if absf(GameState.player_x - tx0) < 1.65 or absf(GameState.player_x - tx1) < 1.65:
					p_text = "[S / SHIFT] Crouch-Slide Under Arch"
					p_wx = (tx0 + tx1) * 0.5
					p_wy = 2.25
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
					p_wy = 2.45
					break

	if p_text == "":
		_prompt_panel.visible = false
	else:
		_set_prompt_text(GameState.key_text(p_text))
		var p_sb := _prompt_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if p_sb:
			p_sb.border_color = COL_CYAN if p_elder else MenuStyle.COL_BRASS
		_prompt_label.add_theme_color_override("font_color", COL_CYAN if p_elder else COL_SNOW)
		_prompt_panel.visible = true
		var screen_pos := cam.unproject_position(Vector3(p_wx, p_wy, 0.0))
		var psz := _prompt_panel.get_combined_minimum_size().max(_prompt_panel.size)
		var raw_pos := Vector2(
			clampf(screen_pos.x - psz.x * 0.5, EDGE, view.x - psz.x - EDGE),
			clampf(screen_pos.y - 38.0, TAG_TOP, view.y - TAG_BOTTOM - psz.y)
		)
		_prompt_panel.position = _push_clear_of_dyer(raw_pos, psz, dyer_rect, view, p_wx - GameState.player_x)
	_keep_tags_apart(dyer_rect)


## Splits "[E] Open Crate" into a keycap (E) and the words after it, and shrinks
## the tag back to fit when the new text is shorter than the last one.
func _set_prompt_text(text: String) -> void:
	var key := ""
	var rest := text
	var close := text.find("]")
	if text.begins_with("[") and close > 0:
		key = text.substr(1, close - 1)
		rest = text.substr(close + 1).strip_edges()
	var key_lbl: Label = _prompt_key.get_node("Key")
	if key_lbl.text == key and _prompt_label.text == rest:
		return
	_prompt_key.visible = key != ""
	key_lbl.text = key
	_prompt_label.text = rest
	_prompt_panel.reset_size()


## The goal line on the top-centre plate: what to do, which way, and how far.
func _update_objective() -> void:
	if GameState.get_tutorial_prompt() != "":
		_objective_label.visible = false
		_objective_label.text = ""
		return
	var obj := GameState.current_objective()
	_objective_label.visible = not obj.is_empty()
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
	_set_fitted_text(_objective_label, text, 500.0)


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
				best = {"x": float(cr["x"]), "y": 1.7, "text": "▲ OPEN CREVASSE · JUMP [W]" if bool(cr["cracked"]) else "▲ THIN ICE · JUMP [W] OR CREEP [S/SHIFT]"}
	if GameState.player_y < 1.15:
		for sv in GameState.steam_vents:
			var d := absf(float(sv["x"]) - px)
			if d < 5.0 and d < best_d:
				best_d = d
				var vent_text := "VENT · CROSS NOW"
				if bool(sv["erupting"]):
					vent_text = "▲ STEAM ERUPTING · WAIT"
				elif bool(sv["telegraph"]):
					vent_text = "▲ STEAM ABOUT TO BURST · KEEP BACK"
				best = {"x": float(sv["x"]), "y": 2.0, "text": vent_text, "calm": not vent_text.begins_with("▲")}
	if GameState.player_y < 0.8:
		for fp in GameState.fungal_patches:
			if bool(fp.get("purged", false)):
				continue
			var d := absf(float(fp["x"]) - px)
			if d < 5.0 and d < best_d:
				best_d = d
				best = {"x": float(fp["x"]), "y": 1.65, "text": "▲ CELLAR MOLD · JUMP [W] OR FLARE [F]"}
	if GameState.haunter_manifest > 0.12:
		for tr in GameState.trapezohedrons:
			var d := absf(float(tr["x"]) - px)
			if d < 6.0 and d < best_d:
				best_d = d
				best = {"x": px, "y": GameState.player_y + 2.5, "text": "▲ DARKNESS STIRS · LAMP [L] OR FLASH [V]"}
	if actors:
		if GameState.player_y < 0.65:
			for t in actors.tendrils:
				var d := absf(float(t["x"]) - px)
				if d < 4.0 and d < best_d:
					best_d = d
					best = {"x": float(t["x"]), "y": 2.2, "text": "▲ TENDRIL · SLASH [X] OR STEP AWAY"}
		for ic in actors.icicles:
			var d := absf(float(ic["x"]) - px)
			if d < 2.6 and d < best_d:
				best_d = d
				best = {"x": float(ic["x"]), "y": GameState.player_y + 2.6, "text": "▲ FALLING ICE · MOVE"}
		if not actors.elder_node.is_empty():
			var et: Dictionary = actors.elder_node
			var ex := float(et.get("x", -999.0))
			var ey := float(et.get("y", 0.0))
			var ed := absf(ex - px)
			if float(et.get("drone_windup", 0.0)) > 0.0 and ed < 11.0:
				best_d = -1.0
				best = {"x": ex, "y": ey + 2.65, "text": "✦ ELDER PIPING · DOUSE [L] OR FLASH [V]", "in_banner": true}
			elif float(et.get("alert", 0.0)) > 0.25 and ed < 7.5 and ed < best_d:
				best_d = ed
				best = {"x": ex, "y": ey + 2.65, "text": "▲ ELDER THING · DOUSE [L] OR PICK [X]"}
	var shog_present := GameState.chapter in [1, 2, 3, 4] and (GameState.chapter >= 2 or px > GameState.ruins_start_x - 10.0 or GameState.escape_active or GameState.shoggoth_flash > 0.05)
	if shog_present:
		var sd := absf(GameState.shoggoth_x - px)
		if GameState.shoggoth_windup > 0.0 and sd < 10.0 and sd < best_d:
			best_d = sd
			best = {"x": GameState.shoggoth_x, "y": 2.75, "text": "▲ SHOGGOTH COILING · DASH [SPACE] OR FLASH [V]", "in_banner": true}
		elif GameState.shoggoth_stun > 0.0 and sd < 6.0 and sd < best_d:
			best_d = sd
			best = {"x": GameState.shoggoth_x, "y": 2.75, "text": "SHOGGOTH STUNNED · MOVE PAST", "calm": true}
		elif sd < 5.5 and GameState.player_y < 1.85 and sd < best_d:
			best_d = sd
			best = {"x": GameState.shoggoth_x, "y": 2.75, "text": "▲ SHOGGOTH · PICK [X] / FLASH [V] / FLARE [F]"}
	elif GameState.chapter in [5, 7]:
		var cname := "DEEP ONE" if GameState.chapter == 5 else "VOORMIS"
		var sx := GameState.shoggoth_x
		if game != null and game.mythos != null:
			var st: Dictionary = game.mythos.stalker
			if not st.is_empty():
				sx = float(st.get("x", sx))
		var sd := absf(sx - px)
		if GameState.shoggoth_windup > 0.0 and sd < 10.0 and sd < best_d:
			best_d = sd
			best = {"x": sx, "y": 2.45, "text": "▲ %s LUNGING · DASH [SPACE] OR PARRY [X]" % cname, "in_banner": true}
		elif GameState.shoggoth_stun > 0.0 and sd < 6.0 and sd < best_d:
			best_d = sd
			best = {"x": sx, "y": 2.45, "text": "%s STUNNED · MOVE PAST" % cname, "calm": true}
		elif sd < 5.5 and GameState.player_y < 1.85 and sd < best_d:
			best_d = sd
			best = {"x": sx, "y": 2.45, "text": "▲ %s · PICK [X] / FLASH [V] / FLARE [F]" % cname}
		if GameState.chapter == 5 and game != null and game.innsmouth.tide_level >= 1.25 and GameState.player_y < 0.85 and not bool(GameState.get_current_zone().get("indoor", false)) and 2.0 < best_d:
			best_d = 2.0
			best = {"x": px, "y": GameState.player_y + 2.35, "text": "▲ SPRING TIDE SURGE · CLIMB TO LEDGE", "in_banner": true}
	elif GameState.chapter == 6 and game != null and not game.dunwich.banished:
		var dd := absf(game.dunwich.entity_x - px)
		if game.dunwich.shock_telegraph > 0.0 and dd < 10.0 and dd < best_d:
			best_d = dd
			best = {"x": game.dunwich.entity_x, "y": 2.6, "text": "▲ UNSEEN TREMOR · DASH [SPACE] OR JUMP [W]", "in_banner": true}
		elif game.dunwich.is_entity_visible() and dd < 7.5 and dd < best_d:
			best_d = dd
			best = {"x": game.dunwich.entity_x, "y": 2.6, "text": "▲ DUNWICH HORROR · REACH ALTAR OR FLASH [V]"}
	elif GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0:
		var md := absf(GameState.stregoicavar_shadow_x - px)
		if md < 5.0 and md < best_d:
			best_d = md
			best = {"x": GameState.stregoicavar_shadow_x, "y": 2.6, "text": "✦ MONOLITH SHADOW · STEP CLEAR OR SEEK FIRE", "in_banner": true}
	return best


## Projected screen-space bounding box around Dyer's head and body (with generous breathing
## room) so no prompt, danger warning, or floating label ever obscures his silhouette.
func get_dyer_screen_rect(cam: Camera3D) -> Rect2:
	if cam == null or not GameState.started:
		return Rect2()
	var feet_w := Vector3(GameState.player_x, GameState.player_y - 0.05, GameState.player_z)
	var head_w := Vector3(GameState.player_x, GameState.player_y + 2.08, GameState.player_z)
	if cam.is_position_behind(feet_w) and cam.is_position_behind(head_w):
		return Rect2()
	var left_w := Vector3(GameState.player_x - 0.56, GameState.player_y + 1.0, GameState.player_z)
	var right_w := Vector3(GameState.player_x + 0.56, GameState.player_y + 1.0, GameState.player_z)
	var p_feet := cam.unproject_position(feet_w)
	var p_head := cam.unproject_position(head_w)
	var p_left := cam.unproject_position(left_w)
	var p_right := cam.unproject_position(right_w)
	var min_x := minf(minf(p_left.x, p_right.x), minf(p_feet.x, p_head.x)) - 16.0
	var max_x := maxf(maxf(p_left.x, p_right.x), maxf(p_feet.x, p_head.x)) + 16.0
	var min_y := minf(p_head.y, p_feet.y) - 22.0
	var max_y := maxf(p_head.y, p_feet.y) + 8.0
	return Rect2(Vector2(min_x, min_y), Vector2(maxf(48.0, max_x - min_x), maxf(84.0, max_y - min_y)))


## Shifts a HUD tag out of Dyer's screen-space silhouette rectangle while keeping it inside
## safe viewport bounds (preferring cleanly above his head, otherwise beside him).
func _push_clear_of_dyer(pos: Vector2, sz: Vector2, dyer_rect: Rect2, view: Vector2, prefer_dx: float = 0.0) -> Vector2:
	var max_x := maxf(EDGE, view.x - sz.x - EDGE)
	var max_y := maxf(TAG_TOP, view.y - TAG_BOTTOM - sz.y)
	var out := Vector2(clampf(pos.x, EDGE, max_x), clampf(pos.y, TAG_TOP, max_y))
	if dyer_rect.size.x <= 0.0 or not Rect2(out, sz).intersects(dyer_rect):
		return out
	# 1. Preferred: cleanly above Dyer's head with breathing room
	var above_y := dyer_rect.position.y - sz.y - 10.0
	if above_y >= TAG_TOP:
		return Vector2(out.x, above_y)
	# 2. Otherwise step to the clear side of Dyer (preferring the side of the object/threat)
	var right_x := dyer_rect.end.x + 12.0
	var left_x := dyer_rect.position.x - sz.x - 12.0
	var can_right := right_x <= max_x
	var can_left := left_x >= EDGE
	if can_right and can_left:
		var go_right := prefer_dx >= 0.0 if absf(prefer_dx) > 0.15 else (view.x - dyer_rect.end.x >= dyer_rect.position.x)
		out.x = right_x if go_right else left_x
	elif can_right:
		out.x = right_x
	elif can_left:
		out.x = left_x
	else:
		out.y = TAG_TOP
	return out


func _update_danger_tag(cam: Camera3D, dyer_rect: Rect2 = Rect2()) -> void:
	var danger := {}
	if GameState.started and not GameState.ended and not GameState.is_menu_paused() and cam:
		danger = nearest_danger()
	if danger.is_empty():
		_advise("danger", "")
		_danger_panel.visible = false
		return
	var danger_text := GameState.key_text(_advise("danger", String(danger["text"])))
	if _danger_label.text != danger_text:
		_danger_label.text = danger_text
		_danger_panel.reset_size()
	var calm := bool(danger.get("calm", false))
	if calm and _prompt_panel.visible:
		_danger_panel.visible = false
		return
	if bool(danger.get("in_banner", false)) and _alert_panel != null and _alert_panel.visible and _banner_kind == "critical":
		_danger_panel.visible = false
		return
	_danger_panel.add_theme_stylebox_override("panel", _danger_style_calm if calm else _danger_style_hot)
	_danger_label.add_theme_color_override("font_color", COL_BRASS_HI if calm else Color(1.0, 0.86, 0.80))
	_danger_panel.visible = true
	var sp := cam.unproject_position(Vector3(float(danger["x"]), float(danger["y"]), 0.0))
	var view := get_viewport_rect().size
	var dsz := _danger_panel.get_combined_minimum_size().max(_danger_panel.size)
	var raw_pos := Vector2(
		clampf(sp.x - dsz.x * 0.5, EDGE, view.x - dsz.x - EDGE),
		clampf(sp.y - 34.0, TAG_TOP, view.y - TAG_BOTTOM - dsz.y))
	_danger_panel.position = _push_clear_of_dyer(raw_pos, dsz, dyer_rect, view, float(danger["x"]) - GameState.player_x)


## Keeps the danger tag clear of the interaction prompt AND Dyer's silhouette when both are
## showing, without ever pushing either tag above TAG_TOP into the top HUD.
func _keep_tags_apart(dyer_rect: Rect2 = Rect2()) -> void:
	if not (_danger_panel.visible and _prompt_panel.visible):
		return
	var view := get_viewport_rect().size
	var dsz := _danger_panel.get_combined_minimum_size().max(_danger_panel.size)
	var psz := _prompt_panel.get_combined_minimum_size().max(_prompt_panel.size)
	var a := Rect2(_danger_panel.position, dsz).grow(12.0)
	var b := Rect2(_prompt_panel.position, psz)
	if a.intersects(b):
		var above_y := _prompt_panel.position.y - dsz.y - 12.0
		if above_y >= TAG_TOP:
			_danger_panel.position.y = above_y
		else:
			var below_y := clampf(_prompt_panel.position.y + psz.y + 12.0, TAG_TOP, maxf(TAG_TOP, view.y - TAG_BOTTOM - dsz.y))
			_danger_panel.position.y = below_y
		_danger_panel.position = _push_clear_of_dyer(_danger_panel.position, dsz, dyer_rect, view, 1.0)


func _on_insight_tier_changed(new_tier: int, old_tier: int) -> void:
	if GameState.chapter == 0 or new_tier <= old_tier:
		return
	if new_tier == 1:
		_on_toast("INSIGHT LIMINAL (30+) · GIFT: +0.35s Windups · COST: Earlier Whispers", 4.2)
	elif new_tier == 2:
		_on_toast("INSIGHT FRACTURED (60+) · GIFT: Secret Caches Marked · COST: +25% Stalker Senses", 4.2)
	elif new_tier >= 3:
		_on_toast("INSIGHT AWAKENED (85+) · GIFT: Apparatus Clarity · COST: Reality Thins", 4.2)


func _on_toast(msg: String, duration: float) -> void:
	_set_fitted_text(_toast_label, GameState.key_text(msg))
	_toast_timer = duration
	_sync_layers()


func _on_field_thought(msg: String, duration: float) -> void:
	_set_fitted_text(_thought_label, GameState.key_text("DYER: \"%s\"" % msg), 760.0)
	_thought_timer = duration
	_sync_layers()


func _on_float_text(wx: float, wy: float, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = GameState.key_text(txt)
	lbl.add_theme_font_size_override("font_size", HUD_FS_TEXT)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	_float_root.add_child(lbl)
	_float_items.append({"label": lbl, "wx": wx, "wy": wy, "life": 1.1})


func _on_damage_taken(h_loss: float, s_loss: float, msg: String, source_x: float) -> void:
	_advice_full_t = ADVICE_AFTER_HIT_SEC
	var dir_prefix := ""
	var dir_suffix := ""
	if not is_nan(source_x):
		var dx := source_x - GameState.player_x
		if dx < -0.35:
			dir_prefix = "◀ "
			_hit_left_alpha = 0.52
		elif dx > 0.35:
			dir_suffix = " ▶"
			_hit_right_alpha = 0.52
		else:
			_hit_left_alpha = maxf(_hit_left_alpha, 0.28)
			_hit_right_alpha = maxf(_hit_right_alpha, 0.28)
	else:
		_hit_left_alpha = maxf(_hit_left_alpha, 0.28)
		_hit_right_alpha = maxf(_hit_right_alpha, 0.28)

	var losses: Array[String] = []
	if h_loss >= 0.5:
		var hi := maxi(1, roundi(h_loss))
		losses.append("-%d HEAT" % hi)
		if _heat_delta_label:
			_heat_delta_label.text = "-%d" % hi
			_heat_delta_label.visible = true
		_heat_flash_timer = 1.65
	if s_loss >= 0.5:
		var si := maxi(1, roundi(s_loss))
		losses.append("-%d SAN" % si)
		if _san_delta_label:
			_san_delta_label.text = "-%d" % si
			_san_delta_label.visible = true
		_san_flash_timer = 1.65

	var src_label := "%s%s%s" % [dir_prefix, msg, dir_suffix]
	var parts: Array[String] = [src_label]
	if not losses.is_empty():
		parts.append("  ".join(losses))
	var counter := String(GameState.DAMAGE_COUNTERS.get(msg, ""))
	if counter != "":
		parts.append(counter)
	var line := GameState.key_text("  ·  ".join(parts))
	last_damage_attribution = line
	if _dmg_label:
		_set_fitted_text(_dmg_label, line, 760.0)
	_dmg_timer = 2.8
	_sync_layers()


class _SurveyorStrip extends Control:
	var pulse_time: float = 0.0

	func _draw() -> void:
		if not GameState.started or GameState.world_len <= 1.0:
			return
		var w := size.x
		var cy := size.y * 0.56
		var inv := 1.0 / GameState.world_len

		# Thin antique brass hairline (the dark plate behind it belongs to the HUD)
		draw_line(Vector2(0.0, cy), Vector2(w, cy), Color(0.72, 0.58, 0.34, 0.52), 1.0)

		# Ch. VIII Sweeping Monolith Shadow band on Surveyor Strip
		if GameState.chapter == 8 and GameState.stregoicavar_midnight_timer > 0.0:
			var sh_c := clampf(GameState.stregoicavar_shadow_x * inv, 0.0, 1.0) * w
			var sh_hw := clampf(3.2 * inv * w, 8.0, 32.0)
			var sh_pulse := 0.28 + 0.14 * sin(pulse_time * 4.5)
			draw_rect(Rect2(Vector2(sh_c - sh_hw, cy - 6.0), Vector2(sh_hw * 2.0, 12.0)), Color(0.62, 0.24, 0.78, sh_pulse), true)
			draw_line(Vector2(sh_c, cy - 7.0), Vector2(sh_c, cy + 7.0), Color(0.84, 0.42, 0.96, 0.85), 1.5)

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
				var shifted := String(h["id"]) == GameState.shifted_mural_id and not GameState.shifted_mural_redecoded
				var done := GameState.murals_decoded.has(h["id"])
				var pts := PackedVector2Array([Vector2(hx, cy - 4.0), Vector2(hx + 3.5, cy), Vector2(hx, cy + 4.0), Vector2(hx - 3.5, cy)])
				if shifted:
					var sp := 0.65 + 0.35 * sin(pulse_time * 6.0)
					draw_circle(Vector2(hx, cy), 5.0 + sp * 1.5, Color(0.80, 0.44, 1.0, 0.25 * sp))
					draw_colored_polygon(pts, Color(0.86, 0.52, 1.0, 1.0))
				else:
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

		# Shoggoth sonar / shriek / windup / catwalk-lash blip (only when revealed — carries brass hairline tell)
		if GameState.sonar_ping_timer > 0.0 or GameState.shoggoth_flash > 0.1 or GameState.shoggoth_windup > 0.0 or GameState.shoggoth_lash_windup > 0.0 or GameState.shoggoth_lash_active > 0.0 or GameState.escape_active:
			var sx := clampf(GameState.shoggoth_x * inv, 0.0, 1.0) * w
			var p := 0.55 + 0.45 * sin(pulse_time * 12.0)
			draw_circle(Vector2(sx, cy), 3.8 + p * 1.6, Color(0.95, 0.24, 0.18, 0.85))
			draw_line(Vector2(sx, cy - 6.5), Vector2(sx, cy + 6.5), Color(0.92, 0.78, 0.46, 0.85), 1.0)
		# Unreliable Instruments: phantom sonar blip (soft red without brass hairline; vanishes if standing still in lamplight or Steady Instruments is on)
		if GameState.phantom_blip_timer > 0.0 and GameState.phantom_blip_x >= 0.0 and not GameState.fx_steady_instruments and GameState.chapter != 0:
			var fx := clampf(GameState.phantom_blip_x * inv, 0.0, 1.0) * w
			var fa := clampf(GameState.phantom_blip_timer / 1.5, 0.0, 1.0) * (0.45 + 0.25 * sin(pulse_time * 7.5))
			draw_circle(Vector2(fx, cy), 3.6, Color(0.92, 0.28, 0.22, fa))

		# Where the current goal is: a bright gold pointer above the line with a gentle pulse halo
		var goal_x := float(GameState.current_objective().get("x", -1.0))
		if goal_x >= 0.0:
			var gx := clampf(goal_x * inv, 0.0, 1.0) * w
			var bob := sin(pulse_time * 4.0) * 1.2
			var g_pulse := 0.5 + 0.5 * sin(pulse_time * 3.2)
			draw_circle(Vector2(gx, cy - 9.5 + bob), 5.8 + g_pulse * 2.2, Color(1.0, 0.84, 0.36, 0.14 + g_pulse * 0.12))
			var goal_tri := PackedVector2Array([Vector2(gx - 4.5, cy - 13.0 + bob), Vector2(gx + 4.5, cy - 13.0 + bob), Vector2(gx, cy - 6.0 + bob)])
			draw_colored_polygon(goal_tri, Color(1.0, 0.84, 0.36, 1.0))

		# Prof. Dyer crisp ivory surveyor triangle (shifts up when standing on elevated catwalk/shelf)
		var px := clampf(GameState.player_x * inv, 0.0, 1.0) * w
		var elev_off := -2.6 if GameState.player_y > 1.2 else 0.0
		var tri := PackedVector2Array([Vector2(px, cy - 6.5 + elev_off), Vector2(px + 4.2, cy + 1.5 + elev_off), Vector2(px - 4.2, cy + 1.5 + elev_off)])
		draw_colored_polygon(tri, Color(0.94, 0.92, 0.84, 1.0))


## A row of small pips: filled ones are what you have, hollow ones are empty
## slots. Round for supplies, diamond for chapter progress.
class _Pips extends Control:
	const STEP := 11.0
	var filled: int = 0
	var total: int = 0
	var col: Color = Color.WHITE
	var diamond: bool = false

	func _init(p_filled: int = 0, p_total: int = 0, p_col: Color = Color.WHITE, p_diamond: bool = false) -> void:
		filled = p_filled
		total = maxi(p_total, p_filled)
		col = p_col
		diamond = p_diamond
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(maxf(0.0, float(total) * STEP - 3.0), 10.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var cy := size.y * 0.5
		for i in range(total):
			var c := Vector2(4.0 + float(i) * STEP, cy)
			var on := i < filled
			if diamond:
				var pts := PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)])
				if on:
					draw_colored_polygon(pts, col)
				else:
					pts.append(pts[0])
					draw_polyline(pts, Color(col, 0.55), 1.0, true)
			elif on:
				draw_circle(c, 3.5, col)
			else:
				draw_arc(c, 3.0, 0.0, TAU, 16, Color(col, 0.55), 1.0, true)


## A tiny battery-style gauge for the headlamp: a brass outline that drains.
class _Gauge extends Control:
	var level: float = 1.0
	var col: Color = Color.WHITE

	func _init(p_level: float = 1.0, p_col: Color = Color.WHITE) -> void:
		level = clampf(p_level, 0.0, 1.0)
		col = p_col
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(34.0, 9.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var body := Rect2(0.5, 0.5, size.x - 4.0, size.y - 1.0)
		draw_rect(body, Color(col, 0.7), false, 1.0)
		draw_rect(Rect2(size.x - 3.0, size.y * 0.5 - 2.0, 2.0, 4.0), Color(col, 0.7), true)
		var inner_w := (body.size.x - 4.0) * level
		if inner_w > 0.5:
			draw_rect(Rect2(body.position.x + 2.0, body.position.y + 2.0, inner_w, body.size.y - 4.0), col, true)


class _AimTrajectoryOverlay extends Control:
	var cam: Camera3D = null
	var actors: Actors3D = null
	var pulse_time: float = 0.0

	func _draw() -> void:
		if not GameState.started or GameState.ended or GameState.is_menu_paused() or not GameState.aim_active or cam == null:
			return
		var live_flares: Array = actors.flares if actors != null else []
		var arc := HudUI.simulate_ballistic_arc(GameState.aim_kind, GameState.aim_vx, GameState.aim_vy, 28, 0.048, live_flares)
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


