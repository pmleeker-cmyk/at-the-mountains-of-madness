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
var hydro_pinged: bool = false # a Morse ping has been sent at the bearing the needle stands on now

const HYDRO_EAR_SHADOW := 0.85 # how much the hull shadows the ear-tube turned away from the carrier

var assay_selected: int = 0  # 0..2
var assay_target: int = 1    # 0=Abyssal Gold, 1=Yuggoth Tok'l, 2=Elder Soapstone
var assay_reagent_tested: bool = false
var assay_sg: float = 16.4   # the balance reading; gold and Tok'l overlap, so the acid streak must settle it

## What each drawer's label card says its mineral weighs and how it streaks.
const ASSAY_KEYS: Array[String] = ["SG 15-22 · GREEN-GOLD", "SG 12-18 · VIOLET-BLACK", "SG 4-6 · NO REACTION"]

var _hydro_return_paid: bool = false # the first returned ping's Echo relief, once per opening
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
var _aux_btn: Button # the extra action some puzzles have (Morse ping, acid drop)
var _confirm_btn: Button # the one main action: sound / lock / decode / confirm


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_puzzle() -> void:
	var case := ApparatusKit.build_case(ui, "", "")
	_overlay = case["overlay"]
	_card = case["card"]
	_card_sb = case["style"]
	_head_lbl = case["head"]
	_sub_lbl = case["sub"]
	_status_lbl = case["status"]
	_ctrl_box = case["hints"]
	_whisper_lbl = case["whisper"]
	_back_btn = case["back"]
	_back_btn.pressed.connect(close_puzzle)

	var frame := ApparatusKit.well()
	(case["body"] as VBoxContainer).add_child(frame)
	_canvas = MythosPuzzleCanvas.new()
	_canvas.screen = self
	_canvas.custom_minimum_size = Vector2(612, 262)
	frame.add_child(_canvas)

	_aux_btn = ApparatusKit.action_button()
	_aux_btn.pressed.connect(trigger_aux_action)
	(case["actions"] as HBoxContainer).add_child(_aux_btn)
	_confirm_btn = ApparatusKit.action_button("primary")
	_confirm_btn.pressed.connect(func(): submit_attempt())
	(case["actions"] as HBoxContainer).add_child(_confirm_btn)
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


## The one-sentence objective under the instrument's name.
func _instructions(kind: String) -> String:
	match kind:
		"zann_pipe":
			return "Tune each reed until its beat dies and it chimes true, then sound the chord."
		"gilman_sextant":
			return "Warp mirror and prism until the sighted triangle sums to 225°."
		"yith_scroll":
			return "Shift the three strips until every crest meets the centre hairline."
		"u29_hydrophone":
			return "Centre the carrier between both ear-tubes, send a Morse ping, then lock."
		"geology_assay":
			return "Weigh it, drop the acid, then match both readings to a drawer card."
	return ""


## Fills the footer for the open puzzle: key hints on the left (their badges
## also work as mouse buttons) and the action buttons on the right, worded for
## the device in use.
func _rebuild_controls() -> void:
	var kb_lr := "%s · %s" % [GameState.key_label("move_left"), GameState.key_label("move_right")]
	var kb_ud := "%s · %s" % [GameState.key_label("jump"), GameState.key_label("sneak")]
	var lr: String = ui.focus.hint(kb_lr, "◀  ▶")
	var ud: String = ui.focus.hint(kb_ud, "▲  ▼")
	var left := func(): adjust_x(-1)
	var right := func(): adjust_x(1)
	var up := func(): adjust_y(1)
	var down := func(): adjust_y(-1)
	var hints: Array = []
	var confirm := "CONFIRM"
	var aux := ""
	match active_kind:
		"zann_pipe":
			hints = [[lr, "Pick reed", left, right], [ud, "Tune pitch", up, down]]
			confirm = "SOUND CHORD"
		"gilman_sextant":
			hints = [[lr, "Mirror", left, right], [ud, "Prism", up, down]]
			confirm = "LOCK SIGHT"
		"yith_scroll":
			hints = [[ud, "Pick strip", up, down], [lr, "Shift script", left, right]]
			confirm = "DECODE"
		"u29_hydrophone":
			hints = [[lr, "Turn bearing", left, right]]
			aux = "MORSE PING"
			confirm = "LOCK BEARING"
		"geology_assay":
			hints = [[lr, "Pick specimen", left, right]]
			aux = "ACID DROP"
	ApparatusKit.set_hints(_ctrl_box, hints)
	_aux_btn.visible = aux != ""
	_aux_btn.text = "%s %s" % [aux, ui.focus.hint("[%s]" % GameState.key_label("dash"), "[X]")]
	_confirm_btn.text = "%s %s" % [confirm, ui.focus.hint("[%s]" % GameState.key_label("interact"), "[A]")]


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
			_head_lbl.text = "ZANN'S FIVE-REED PITCH-PIPE"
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
			_status_lbl.text = "A wrong chord carries down the gallery (+14 Echo)."
		"gilman_sextant":
			_head_lbl.text = "GILMAN'S NON-EUCLIDEAN SEXTANT"
			sextant_target_m = rng.randi_range(-3, 3)
			if sextant_target_m == 0:
				sextant_target_m = 2
			sextant_target_p = rng.randi_range(-3, 3)
			if sextant_target_p == 0:
				sextant_target_p = -2
			sextant_mirror = clampi(-sextant_target_m, -4, 4)
			sextant_prism = 0
			_status_lbl.text = "A false sight costs +12 Echo."
		"yith_scroll":
			_head_lbl.text = "YITHIAN SCROLL-CASE"
			yith_selected = 0
			yith_target = [rng.randi_range(0, 4), rng.randi_range(0, 4), rng.randi_range(0, 4)]
			yith_offsets = [(yith_target[0] + 2) % 5, (yith_target[1] + 4) % 5, (yith_target[2] + 1) % 5]
			_status_lbl.text = "A false decode costs +10 Echo."
		"u29_hydrophone":
			_head_lbl.text = "U-29 HYDROPHONE & MORSE KEY"
			hydro_target = rng.randi_range(0, 11)
			hydro_bearing = (hydro_target + 5) % 12
			hydro_pinged = false
			_hydro_return_paid = false
			_status_lbl.text = "A false bearing costs +12 Echo."
		"geology_assay":
			_head_lbl.text = "MISKATONIC MINERALOGY ASSAY"
			assay_target = rng.randi_range(0, 2)
			assay_selected = (assay_target + 1) % 3
			# Gold and Tok'l both weigh in between 15 and 18, so the balance alone cannot tell them apart
			assay_sg = snappedf(rng.randf_range(4.6, 5.4) if assay_target == 2 else rng.randf_range(15.4, 17.6), 0.1)
			assay_reagent_tested = false
			_status_lbl.text = "A wrong classification costs +8 Echo."

	if GameState.has_insight_puzzle_clarity():
		match kind:
			"zann_pipe":
				_status_lbl.text += " · [INSIGHT 85+] Reed 1 resonates at notch %d." % (int(zann_target[0]) + 1)
			"gilman_sextant":
				_status_lbl.text += " · [INSIGHT 85+] The horizon mirror shows its true mark."
			"yith_scroll":
				_status_lbl.text += " · [INSIGHT 85+] Strip 1 phase-locks at %d." % (int(yith_target[0]) + 1)
			"u29_hydrophone":
				_status_lbl.text += " · [INSIGHT 85+] Carrier echoes near %03d°." % (hydro_target * 30)
			"geology_assay":
				_status_lbl.text += " · [INSIGHT 85+] Sample #%d shows non-terrestrial density." % (assay_target + 1)

	var note := field_note(kind)
	if note != "":
		_status_lbl.text += "\n" + note
	_sub_lbl.text = _instructions(kind)
	_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	_rebuild_controls()
	GameState.mythos_puzzle_open = true
	ApparatusKit.apply_responsive_scale(_card)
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
	GameState.pulse_haptics(0.08, 0.04, 0.03)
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
			set_hydro_bearing(hydro_bearing + step)
		"geology_assay":
			assay_selected = posmod(assay_selected + step, 3)
			AudioEngine.play_sfx("brass", -5.0)
	_canvas.queue_redraw()


## Turns the hydrophone to a bearing (0..11, 30 degree steps). A ping belongs to
## the bearing it was sent on, so turning away from it puts the key lamp out.
func set_hydro_bearing(bearing: int) -> void:
	var next := posmod(bearing, 12)
	if next != hydro_bearing:
		hydro_pinged = false
	hydro_bearing = next
	# The carrier's hum rises as the needle swings onto it
	var ears := get_hydro_ear_levels()
	AudioEngine.play_sfx("dial_turn", lerpf(-9.0, -3.0, minf(ears[0], ears[1])), lerpf(0.86, 1.14, (ears[0] + ears[1]) * 0.5))
	if _canvas:
		_canvas.queue_redraw()


## Signed angle from the needle to the carrier, in radians (-PI..PI). Positive
## means the carrier lies clockwise of the needle, to starboard.
func get_hydro_delta() -> float:
	return wrapf(float(hydro_target - hydro_bearing) * (TAU / 12.0), -PI, PI)


## [port, starboard] ear-tube levels, 0..1. Overall loudness falls away from the
## carrier; the tube on the far side is shadowed in proportion to sin(delta), so
## the two read level only dead ahead (both full) or dead astern (both faint).
func get_hydro_ear_levels() -> Array[float]:
	var d := get_hydro_delta()
	var overall := clampf((1.0 + cos(d)) * 0.5, 0.08, 1.0)
	var balance := sin(d) # > 0: carrier to starboard
	var port := overall * (1.0 - maxf(0.0, balance) * HYDRO_EAR_SHADOW)
	var starboard := overall * (1.0 - maxf(0.0, -balance) * HYDRO_EAR_SHADOW)
	return [clampf(port, 0.04, 1.0), clampf(starboard, 0.04, 1.0)]


## True once a ping has been sent on the carrier's own bearing and come back.
func hydro_ping_returned() -> bool:
	return hydro_pinged and hydro_bearing == hydro_target


## Whether reed `i`'s harmonic notch is engraved on its track yet.
func zann_notch_visible(i: int) -> bool:
	return zann_reeds[i] == zann_target[i] or i < zann_clue_reeds() or GameState.has_insight_puzzle_clarity()


# --- Field notes: what Dyer has already found in the world pays off at the instrument ---

## Reeds whose fingering the decoded murals have shown: two per mural rubbed, up to all five.
func zann_clue_reeds() -> int:
	return mini(5, GameState.murals_decoded.size() * 2)


## True once Lake's relay has been logged on the radio: his log gives the transit's prism mark.
func sextant_clue() -> bool:
	return bool(GameState.radio_used.get("lake", false))


## True once the U-29 ghost band has been logged: its carrier's quadrant is known.
func hydro_clue() -> bool:
	return bool(GameState.radio_used.get("u29", false))


## True once recovered expedition logs (>= 2) or the Arkham ship band anchor Strip 1.
func yith_clue() -> bool:
	return GameState.logs_read >= 2 or bool(GameState.radio_used.get("ship", false))


## True once the Elder Specimen or expedition logs (>= 2) record regional stratum density.
func assay_clue() -> bool:
	return GameState.has_specimen_notes or GameState.logs_read >= 2


## The line under the instrument saying what Dyer's own finds tell him about it,
## or where such a find might be made. "" for instruments with no tie to the field.
func field_note(kind: String) -> String:
	match kind:
		"zann_pipe":
			var n := zann_clue_reeds()
			if n >= 5:
				return "[FIELD NOTE] Your mural rubbings show the pipers' fingering for every reed."
			if n > 0:
				return "[FIELD NOTE] Your mural rubbings show the pipers' fingering for reeds 1-%d. More murals, more reeds." % n
			return "[FIELD NOTE] None yet. The murals here show pipers at their reeds."
		"gilman_sextant":
			if sextant_clue():
				return "[FIELD NOTE] Lake's relay read off the elder prism's mark: %+d." % sextant_target_p
			return "[FIELD NOTE] None yet. Lake's last relay may give a transit reading."
		"u29_hydrophone":
			if hydro_clue():
				var q := int(hydro_target / 3) * 90
				return "[FIELD NOTE] The U-29's own carrier was logged between %03d° and %03d°." % [q, (q + 90) % 360]
			return "[FIELD NOTE] None yet. A dead submarine still transmits on the ghost bands."
		"yith_scroll":
			if yith_clue():
				return "[FIELD NOTE] Recovered expedition notes match Strip 1's opening wave to notch %d." % (int(yith_target[0]) + 1)
			return "[FIELD NOTE] None yet. Expedition logs or the Arkham ship band help anchor Strip 1."
		"geology_assay":
			if assay_clue():
				if assay_target == 2:
					return "[FIELD NOTE] Field strata notes flag a light non-metallic deposit here (SG under 6); confirm with acid."
				return "[FIELD NOTE] Field strata notes flag a heavy metal deposit here (SG over 15); use the acid streak to tell them apart."
			return "[FIELD NOTE] None yet. Expedition logs or Specimen anatomy notes record regional stratum densities."
	return ""


## 0 (sight far out) .. 1 (triangle closes at 225 degrees), for the hot/cold gauge.
func get_sextant_convergence() -> float:
	return clampf(1.0 - float(225 - get_sextant_angle_sum()) / 90.0, 0.0, 1.0)


## The small note beside a vernier (0 = horizon mirror, 1 = elder prism). Never
## says where a vernier belongs, except the mirror's at Insight 85+.
func sextant_vernier_note(row: int) -> String:
	if sextant_mirror == sextant_target_m and sextant_prism == sextant_target_p:
		return "set true"
	if row == 0 and GameState.has_insight_puzzle_clarity():
		return "true at %+d" % sextant_target_m
	if row == 1 and sextant_clue():
		return "Lake's mark: %+d" % sextant_target_p
	return ""


func adjust_y(step: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	GameState.pulse_haptics(0.08, 0.04, 0.03)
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
		if hydro_bearing == hydro_target:
			# The reward for pinging on the carrier: the hull answers, and the answer steadies the nerves
			AudioEngine.play_sfx("sonar", -8.0, 1.12)
			if not _hydro_return_paid:
				_hydro_return_paid = true
				GameState.echo = maxf(0.0, GameState.echo - 6.0)
				GameState.state_changed.emit()
			_status_lbl.text = "PING RETURNED · %03d° — the hull answers (-6 Echo). Lock the bearing." % (hydro_bearing * 30)
			_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_SIGNAL)
		else:
			_status_lbl.text = "PING SENT · %03d° — nothing comes back. Level the ear-tubes first." % (hydro_bearing * 30)
			_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	elif active_kind == "geology_assay":
		assay_reagent_tested = true
		AudioEngine.play_sfx("ammonia_hiss", -6.0)
		var hints := [
			"THE REAGENT BUBBLES GREEN-GOLD on the streak plate.",
			"THE REAGENT SPARKS VIOLET-BLACK on the streak plate.",
			"THE REAGENT LIES INERT: no reaction on the streak plate.",
		]
		_status_lbl.text = hints[assay_target]
		_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_SIGNAL)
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
	var fail_msg := "MISALIGNED — the vibration carries into the dark"

	match active_kind:
		"zann_pipe":
			ok = true
			for i in range(5):
				if zann_reeds[i] != zann_target[i]:
					ok = false
					break
			AudioEngine.play_zann_chord(zann_reeds, ok)
			echo_cost = 14.0
			fail_msg = "DISSONANT CHORD — overtones ring down the gallery (+14 Echo)"
		"gilman_sextant":
			ok = (sextant_mirror == sextant_target_m and sextant_prism == sextant_target_p)
			echo_cost = 12.0
			fail_msg = "ANGLE SUM %d° · NEEDS 225° — the prism slips (+12 Echo)" % get_sextant_angle_sum()
		"yith_scroll":
			ok = (yith_offsets[0] == yith_target[0] and yith_offsets[1] == yith_target[1] and yith_offsets[2] == yith_target[2])
			echo_cost = 10.0
			fail_msg = "OUT OF PHASE — the metal strips clatter (+10 Echo)"
		"u29_hydrophone":
			if hydro_bearing == hydro_target and not hydro_pinged:
				# Right bearing, but unproven: no penalty, the lock simply will not take without a ping
				AudioEngine.play_sfx("brass", -4.0)
				_status_lbl.text = "THE LOCK WILL NOT TAKE — key a Morse ping on this bearing first."
				_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
				_canvas.queue_redraw()
				return false
			ok = (hydro_bearing == hydro_target)
			echo_cost = 12.0
			fail_msg = "BEARING %03d° OFF-CARRIER — feedback howls (+12 Echo)" % (hydro_bearing * 30)
		"geology_assay":
			ok = (assay_selected == assay_target)
			echo_cost = 8.0
			fail_msg = "ASSAY MISMATCH — wrong classification (+8 Echo)"

	if not ok:
		_shock_t = 0.45
		AudioEngine.play_sfx("damage")
		GameState.emit_echo(GameState.player_x, echo_cost, 7.5)
		_status_lbl.text = fail_msg
		_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_STRAIN)
		_canvas.queue_redraw()
		return false

	var solved_id := active_id
	var cb := _on_solved
	GameState.puzzle_locks[solved_id] = true
	close_puzzle()
	AudioEngine.play_sfx("dial_lock")
	AudioEngine.play_sfx("beacon")
	GameState.pulse_haptics(0.30, 0.48, 0.16)
	if cb.is_valid():
		cb.call()
	return true
