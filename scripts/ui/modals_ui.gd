extends Control
class_name ModalsUI
## Every menu and overlay in the game. This node only builds the parts below
## (scripts/ui/menus/) and passes engine input and frame updates on to them.

var title := TitleScreen.new(self)
var chapter_card := ChapterCard.new(self)
var journal := JournalScreen.new(self)
var radio := RadioScreen.new(self)
var dialog := DialogPanel.new(self)
var ending := EndingScreen.new(self)
var rubbing := MuralRubbingScreen.new(self)
var star_lock := StarLockScreen.new(self)
var puzzle := MythosPuzzleScreen.new(self)
var psychosis := MenuPsychosis.new(self)
var focus := MenuFocus.new(self)


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title._build_title()
	chapter_card._build_chapter_card()
	rubbing._build_mural_rubbing()
	star_lock._build_star_lock()
	puzzle._build_puzzle()
	journal._build_journal()
	radio._build_radio()
	dialog._build_log_panel()
	ending._build_ending()

	GameState.ending_triggered.connect(ending._on_ending_triggered)
	title.sync_title_controls()
	focus.setup()
	GameState.input_device_changed.connect(refresh_hints)
	refresh_hints()


## Rewrites the key hints on every menu for the device in use.
func refresh_hints() -> void:
	title.refresh_hints()
	journal.refresh_hints()
	chapter_card.refresh_hints()
	radio.refresh_hints()
	dialog.refresh_hints()
	rubbing.refresh_hints()
	star_lock.refresh_hints()
	puzzle.refresh_hints()


## Backs out of whichever menu is on top (Esc, or B on a controller).
## Returns false if no menu was open.
func close_top() -> bool:
	if GameState.mythos_puzzle_open:
		puzzle.close_puzzle()
	elif GameState.star_lock_open:
		star_lock.close_star_lock()
	elif GameState.mural_rubbing_open:
		rubbing.close_mural_rubbing()
	elif GameState.journal_open:
		journal.toggle_journal(false)
	elif GameState.radio_open:
		radio.toggle_radio(false)
	elif GameState.dialogue_open:
		GameState.gate_input.clear()
		dialog.close_log()
	else:
		return false
	return true


func _main_game() -> MainGame:
	var cs := get_tree().current_scene as MainGame
	if cs != null:
		return cs
	var p := get_parent()
	while p != null:
		if p is MainGame:
			return p as MainGame
		p = p.get_parent()
	return null


func _input(event: InputEvent) -> void:
	# While the journal waits for a new binding, the next press belongs to it alone
	if journal.is_listening_for_rebind():
		journal.handle_input(event)
	else:
		focus.handle_input(event)


func _process(delta: float) -> void:
	psychosis.update(delta)
	radio.update(delta)
	journal.update(delta)
	focus.update(delta)
