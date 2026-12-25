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
var psychosis := MenuPsychosis.new(self)


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title._build_title()
	chapter_card._build_chapter_card()
	rubbing._build_mural_rubbing()
	star_lock._build_star_lock()
	journal._build_journal()
	radio._build_radio()
	dialog._build_log_panel()
	ending._build_ending()

	GameState.ending_triggered.connect(ending._on_ending_triggered)
	title.sync_title_controls()


func _main_game() -> MainGame:
	return get_tree().current_scene as MainGame


func _input(event: InputEvent) -> void:
	journal.handle_input(event)


func _process(delta: float) -> void:
	psychosis.update(delta)
