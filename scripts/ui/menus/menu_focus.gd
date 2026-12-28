class_name MenuFocus
extends RefCounted
## Controller support for the menus.
##
## Godot moves a highlight between buttons with the D-pad or left stick, but
## only once something is highlighted, and it does not treat the controller's A
## and B as "press" and "back". This part supplies the missing pieces:
##   - highlights a sensible button whenever a menu opens (controller in use)
##   - A presses the highlighted button, B backs out of the open menu
##   - LB / RB switch journal tabs, Y forces the star lock, X is a puzzle's extra action
##   - tells the menus which device is in use so their key hints can match
##
## With keyboard and mouse nothing is highlighted automatically, so those
## controls behave as they always have.

const STICK_WAKE := 0.5 # stick must move this far to count as "using the controller"

var ui: ModalsUI
var using_controller: bool:
	get:
		return GameState.using_controller


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func setup() -> void:
	GameState.set_using_controller(not Input.get_connected_joypads().is_empty())


## The right wording for whichever device the player last touched.
func hint(keyboard: String, pad: String) -> String:
	return pad if using_controller else keyboard


func set_using_controller(on: bool) -> void:
	GameState.set_using_controller(on)


## The menu on top right now: {"root": Control, "focus": Control or null,
## "closable": bool}. Empty during normal play.
func current_screen() -> Dictionary:
	if ui.ending.is_showing():
		return {"root": ui.ending.focus_root(), "focus": ui.ending.default_focus(), "closable": false}
	if GameState.journal_open:
		return {"root": ui.journal.focus_root(), "focus": ui.journal.default_focus(), "closable": true}
	if ui.title.is_showing():
		return {"root": ui.title.focus_root(), "focus": ui.title.default_focus(), "closable": false}
	if GameState.mythos_puzzle_open:
		return {"root": ui.puzzle.focus_root(), "focus": null, "closable": true}
	if GameState.star_lock_open:
		return {"root": ui.star_lock.focus_root(), "focus": null, "closable": true}
	if GameState.mural_rubbing_open:
		return {"root": ui.rubbing.focus_root(), "focus": ui.rubbing.default_focus(), "closable": true}
	if GameState.radio_open:
		return {"root": ui.radio.focus_root(), "focus": null, "closable": true}
	if GameState.dialogue_open:
		return {"root": ui.dialog.focus_root(), "focus": ui.dialog.default_focus(), "closable": true}
	return {}


func handle_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			set_using_controller(true)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= STICK_WAKE:
			set_using_controller(true)
	elif (event is InputEventKey and event.pressed) or event is InputEventMouseButton:
		set_using_controller(false)

	# Keyboard Esc on Title Screen closes Title Settings, Overwrite Confirm, or Term Options cleanly
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("ui_cancel") and not GameState.started:
		if GameState.journal_open:
			ui.journal.toggle_journal(false)
			ui.get_viewport().set_input_as_handled()
			return
		if ui.title.is_showing() and ui.title.is_confirm_open():
			ui.title.close_confirm()
			ui.get_viewport().set_input_as_handled()
			return
		if ui.title.is_showing() and ui.title.is_options_open():
			ui.title.close_options()
			ui.get_viewport().set_input_as_handled()
			return

	if not (event is InputEventJoypadButton and event.pressed):
		return
	var screen := current_screen()
	if screen.is_empty():
		return
	var handled := false
	match (event as InputEventJoypadButton).button_index:
		JOY_BUTTON_A:
			handled = press_focused(screen)
		JOY_BUTTON_B:
			if bool(screen["closable"]):
				handled = ui.close_top()
			elif ui.title.is_showing() and ui.title.is_confirm_open():
				ui.title.close_confirm()
				handled = true
			elif ui.title.is_showing() and ui.title.is_options_open():
				ui.title.close_options()
				handled = true
		JOY_BUTTON_LEFT_SHOULDER:
			if GameState.journal_open:
				ui.journal.step_tab(-1)
				handled = true
		JOY_BUTTON_RIGHT_SHOULDER:
			if GameState.journal_open:
				ui.journal.step_tab(1)
				handled = true
		JOY_BUTTON_X:
			if GameState.mythos_puzzle_open:
				ui.puzzle.trigger_aux_action()
				handled = true
			elif GameState.radio_open:
				ui.radio._on_consult_companion()
				handled = true
		JOY_BUTTON_Y:
			if GameState.star_lock_open:
				ui.star_lock.force_star_lock()
				handled = true
			elif GameState.radio_open:
				ui.radio.trigger_companion_directive_from_radio()
				handled = true
	if handled:
		ui.get_viewport().set_input_as_handled()


## Presses the highlighted button, if it belongs to the open menu.
func press_focused(screen: Dictionary) -> bool:
	var root: Control = screen["root"]
	var owner := ui.get_viewport().gui_get_focus_owner()
	if root == null or owner == null or not (owner is BaseButton) or not root.is_ancestor_of(owner):
		return false
	if (owner as BaseButton).disabled or not owner.is_visible_in_tree():
		return false
	(owner as BaseButton).pressed.emit()
	return true


## Keeps the highlight inside the open menu, and clears it during play.
func update(_delta: float) -> void:
	var owner := ui.get_viewport().gui_get_focus_owner()
	var ours := owner != null and ui.is_ancestor_of(owner)
	var screen := current_screen()
	if screen.is_empty() or screen["root"] == null:
		if ours:
			owner.release_focus()
		return
	var root: Control = screen["root"]
	var owner_invalid := owner != null and (not owner.is_visible_in_tree() or (owner is BaseButton and (owner as BaseButton).disabled))
	if ours and (not root.is_ancestor_of(owner) or owner_invalid):
		owner.release_focus()
		ours = false
	if not using_controller or ours:
		return
	var target: Control = screen["focus"]
	var target_disabled := target is BaseButton and (target as BaseButton).disabled
	if target != null and target.is_visible_in_tree() and not target_disabled:
		target.grab_focus()
