class_name MenuPsychosis
extends RefCounted
## Low-Sanity effects on the menus: drifting cards, echoing headers, whispered margin notes.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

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

var ui: ModalsUI

# Psychosis animation state (always subtle & 100% usable)
var _psy_time: float = 0.0
var _slip_cd: float = 5.0
var _slip_active: float = 0.0
var _slip_variant: int = 0
var _phantom_note_present: bool = false


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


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


func update(delta: float) -> void:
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
	var border_col := MenuStyle.COL_BRASS.lerp(MenuStyle.COL_BLOOD_BRASS, strain * (0.55 + 0.35 * pulse))
	var tilt_deg := 0.0
	if tier == 2:
		tilt_deg = sin(_psy_time * 0.75) * 0.65
	elif tier == 3:
		tilt_deg = sin(_psy_time * 0.95) * 1.35 + sin(_psy_time * 3.1) * 0.18
	var tilt_rad := deg_to_rad(tilt_deg)

	# Journal psychosis styling
	if ui.journal._journal_card and ui.journal._journal_overlay.visible:
		ui.journal._journal_card.pivot_offset = ui.journal._journal_card.size * 0.5
		ui.journal._journal_card.rotation = lerpf(ui.journal._journal_card.rotation, tilt_rad, clampf(delta * 5.0, 0.0, 1.0))
		if ui.journal._journal_style:
			ui.journal._journal_style.border_color = border_col
			ui.journal._journal_style.bg_color = Color(0.08, 0.075, 0.065, 0.97).lerp(Color(0.09, 0.055, 0.055, 0.98), strain * 0.65)
		_apply_header_echo(ui.journal._journal_head, strain, tier)
		if _slip_active > 0.0:
			ui.journal._journal_head.text = JOURNAL_SLIPS[_slip_variant % JOURNAL_SLIPS.size()]
			ui.journal._journal_close_btn.text = ui.focus.hint("STAY HERE [TAB]", "STAY HERE [B]") if tier == 3 else ui.journal.close_label()
		else:
			ui.journal._journal_head.text = ui.journal._base_journal_head
			ui.journal._journal_close_btn.text = ui.journal.close_label()
		if ui.journal._journal_whisper:
			ui.journal._journal_whisper.visible = tier >= 1
			if tier >= 1:
				var idx := int(floor(_psy_time / 9.0)) % MARGINALIA_WHISPERS.size()
				ui.journal._journal_whisper.text = MARGINALIA_WHISPERS[idx]
				ui.journal._journal_whisper.modulate.a = 0.48 + 0.32 * strain
	elif ui.journal._journal_card:
		ui.journal._journal_card.rotation = 0.0

	# Radio psychosis styling
	if ui.radio._radio_card and ui.radio._radio_overlay.visible:
		ui.radio._radio_card.pivot_offset = ui.radio._radio_card.size * 0.5
		ui.radio._radio_card.rotation = lerpf(ui.radio._radio_card.rotation, -tilt_rad * 0.85, clampf(delta * 5.0, 0.0, 1.0))
		if ui.radio._radio_style:
			ui.radio._radio_style.border_color = border_col
			ui.radio._radio_style.bg_color = Color(0.10, 0.09, 0.08, 0.98).lerp(Color(0.11, 0.06, 0.06, 0.98), strain * 0.6)
		_apply_header_echo(ui.radio._radio_head, strain, tier)
		if _slip_active > 0.0:
			ui.radio._radio_head.text = RADIO_SLIPS[_slip_variant % RADIO_SLIPS.size()]
		else:
			ui.radio._radio_head.text = "REC-4 · SHORTWAVE TRANSCEIVER"
		# Phantom carrier twitch on the signal meter at low sanity (disabled under Steady Instruments)
		if tier >= 1 and ui.radio._radio_meter and not GameState.fx_steady_instruments:
			var jitter := sin(_psy_time * 13.0) * sin(_psy_time * 5.7) * (3.5 * strain)
			ui.radio._radio_meter.value = clampf(ui.radio._radio_base_strength + jitter, 4.0, 100.0)
	elif ui.radio._radio_card:
		ui.radio._radio_card.rotation = 0.0

	# Field Log / Star Lock psychosis styling (keeps choices & glyphs rock-solid)
	if ui.dialog._log_panel and ui.dialog._log_panel.visible:
		ui.dialog._log_panel.pivot_offset = ui.dialog._log_panel.size * 0.5
		ui.dialog._log_panel.rotation = lerpf(ui.dialog._log_panel.rotation, tilt_rad * 0.65, clampf(delta * 5.0, 0.0, 1.0))
		if ui.dialog._log_style:
			ui.dialog._log_style.border_color = border_col
			ui.dialog._log_style.bg_color = Color(0.11, 0.095, 0.075, 0.97).lerp(Color(0.11, 0.065, 0.06, 0.98), strain * 0.6)
		_apply_header_echo(ui.dialog._log_title, strain, tier)
		if _slip_active > 0.0 and ui.dialog._log_choices.is_empty():
			ui.dialog._log_hint.text = LOG_HINT_SLIPS[_slip_variant % LOG_HINT_SLIPS.size()]
		else:
			ui.dialog._log_hint.text = ui.dialog.close_hint()
		if ui.dialog._log_whisper:
			ui.dialog._log_whisper.visible = tier >= 1 and ui.dialog._log_choices.is_empty()
			if ui.dialog._log_whisper.visible:
				var widx := (int(floor(_psy_time / 10.0)) + 2) % MARGINALIA_WHISPERS.size()
				ui.dialog._log_whisper.text = MARGINALIA_WHISPERS[widx]
				ui.dialog._log_whisper.modulate.a = 0.45 + 0.35 * strain
	elif ui.dialog._log_panel:
		ui.dialog._log_panel.rotation = 0.0

	# Mural Rubbing Slate subtle psychosis styling (glyph buttons stay rock-solid)
	if ui.rubbing._rub_card and ui.rubbing._rub_overlay.visible:
		ui.rubbing._rub_card.pivot_offset = ui.rubbing._rub_card.size * 0.5
		ui.rubbing._rub_card.rotation = lerpf(ui.rubbing._rub_card.rotation, tilt_rad * 0.55, clampf(delta * 5.0, 0.0, 1.0))
		if ui.rubbing._rub_style:
			ui.rubbing._rub_style.border_color = border_col
			ui.rubbing._rub_style.bg_color = Color(0.08, 0.075, 0.068, 0.98).lerp(Color(0.095, 0.055, 0.055, 0.98), strain * 0.6)
		_apply_header_echo(ui.rubbing._rub_head, strain, tier)
		if ui.rubbing._rub_whisper:
			ui.rubbing._rub_whisper.visible = tier >= 1
			if tier >= 1:
				var rwidx := (int(floor(_psy_time / 8.0)) + 1) % MARGINALIA_WHISPERS.size()
				ui.rubbing._rub_whisper.text = MARGINALIA_WHISPERS[rwidx]
				ui.rubbing._rub_whisper.modulate.a = 0.50 + 0.35 * strain
	elif ui.rubbing._rub_card:
		ui.rubbing._rub_card.rotation = 0.0

	# Tactile 3-Ring Star-Lock Dial subtle psychosis styling (keeps all rings & glyphs 100% readable)
	if ui.star_lock._star_card and ui.star_lock._star_overlay.visible:
		ui.star_lock._star_card.pivot_offset = ui.star_lock._star_card.size * 0.5
		ui.star_lock._star_card.rotation = lerpf(ui.star_lock._star_card.rotation, -tilt_rad * 0.50, clampf(delta * 5.0, 0.0, 1.0))
		if ui.star_lock._star_style:
			ui.star_lock._star_style.border_color = border_col
			ui.star_lock._star_style.bg_color = Color(0.08, 0.076, 0.068, 0.98).lerp(Color(0.095, 0.055, 0.055, 0.98), strain * 0.58)
		_apply_header_echo(ui.star_lock._star_head, strain, tier)
		if ui.star_lock._star_dial:
			ui.star_lock._star_dial.tick_anim(delta, strain)
		if ui.star_lock._star_whisper:
			ui.star_lock._star_whisper.visible = tier >= 1
			if tier >= 1:
				var swidx := (int(floor(_psy_time / 8.5)) + 3) % MARGINALIA_WHISPERS.size()
				ui.star_lock._star_whisper.text = MARGINALIA_WHISPERS[swidx]
				ui.star_lock._star_whisper.modulate.a = 0.50 + 0.35 * strain
	elif ui.star_lock._star_card:
		ui.star_lock._star_card.rotation = 0.0

	ui.puzzle.update(delta, strain, tier, tilt_rad, MARGINALIA_WHISPERS[(int(floor(_psy_time / 8.0)) + 5) % MARGINALIA_WHISPERS.size()])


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
