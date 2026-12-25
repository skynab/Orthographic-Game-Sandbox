extends Node
## Root of the game: owns the pixel viewport (world + camera) and the UI layer.
## Starts on the title screen; levels are swapped inside the viewport by
## SceneLoader. Closing the window saves first. F2 cycles test levels.
## When the story ends (EventBus.game_ended), the epilogue plays once the last
## conversation closes; then the game saves at Marrow Gate (so Continue lets you
## keep driving) and goes back to the title.
##
## Command-line flags (after `--`):
##   --new-game     skip the title screen
##   --self-check   load every data file, dialogue and level, report, and quit
##                  (a smoke test for exported builds)

## Where a new game starts.
@export var start_level: PackedScene
## Skip the title screen and start a new game straight away (handy for tests).
@export var show_title := true
## Levels F2 cycles through (debug).
@export var debug_levels: Array[PackedScene] = []

@onready var title_menu: Control = $UI/TitleMenu
@onready var pause_menu: Control = $UI/PauseMenu
@onready var options_menu: Control = $UI/OptionsMenu
@onready var epilogue: Control = $UI/Epilogue
@onready var garage: Control = $UI/Garage

## Overlays that would otherwise freeze, half-drawn, under a paused screen (the
## pause menu, the garage, the epilogue): hidden while the game is paused.
const HIDE_WHEN_PAUSED := ["UI/HUD", "UI/Hints", "UI/BarkLayer", "UI/AmbientPanel"]

## After the epilogue, where the saved game picks up.
const AFTER_ENDING_LEVEL := "res://scenes/world/hubs/outpost.tscn"

var _ending_pending := &""
## [file, section, partner] to go back to once the garage closes; empty if none.
var _garage_request: Array = []
## The garage page that request opens on ("upgrades" or "paint").
var _garage_page := "upgrades"

var _level_index := 0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	title_menu.continue_requested.connect(continue_game)
	title_menu.new_game_requested.connect(new_game)
	title_menu.load_requested.connect(load_slot)
	title_menu.quit_requested.connect(quit_game)
	pause_menu.title_requested.connect(return_to_title)
	pause_menu.quit_requested.connect(quit_game)
	title_menu.options_requested.connect(_open_options.bind(title_menu))
	pause_menu.options_requested.connect(_open_options.bind(pause_menu))
	EventBus.game_ended.connect(_on_game_ended)
	# The tree's frame signal fires even while paused (this node doesn't process then).
	get_tree().process_frame.connect(_sync_overlays)
	EventBus.dialog_ended.connect(func(_id: StringName) -> void: _play_ending.call_deferred())
	epilogue.finished.connect(_after_epilogue)
	EventBus.garage_requested.connect(func(section: String, page: String) -> void:
		_garage_request = [Dialogue.current_file(), section, Dialogue.partner]
		_garage_page = page)
	EventBus.dialog_ended.connect(func(_id: StringName) -> void: _open_garage.call_deferred())
	garage.closed.connect(_after_garage)
	var args := OS.get_cmdline_user_args()
	if "--self-check" in args:
		_self_check.call_deferred()
	elif "--new-game" in args or not show_title:
		new_game()
	else:
		_show_title()


## Start over (in `slot`, or the current one): the slot's old save is replaced
## at the first autosave.
func new_game(slot: int = -1) -> void:
	if slot >= 0:
		SaveManager.current_slot = slot
	_hide_title()
	GameState.new_game()
	SceneLoader.change_level(start_level)
	_level_index = maxi(debug_levels.find(start_level), 0)


## Pick up the newest save, whichever slot it's in.
func continue_game() -> void:
	var latest := SaveManager.latest_slot()
	if latest >= 0:
		SaveManager.current_slot = latest
	_hide_title()
	if SaveManager.load_game() != OK:
		new_game()


## Load a particular slot (the title's Load list).
func load_slot(slot: int) -> void:
	SaveManager.current_slot = slot
	_hide_title()
	if SaveManager.load_game(slot) != OK:
		new_game(slot)


func return_to_title() -> void:
	SaveManager.save_game()
	SceneLoader.unload_level()
	_show_title()


func quit_game() -> void:
	SaveManager.save_game()
	AudioManager.quit_quietly()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_next_level") and not debug_levels.is_empty():
		if title_menu.visible:
			_hide_title()
			GameState.new_game()
		_level_index = (_level_index + 1) % debug_levels.size()
		SceneLoader.change_level.call_deferred(debug_levels[_level_index])


func _sync_overlays() -> void:
	var show := not get_tree().paused
	for path: String in HIDE_WHEN_PAUSED:
		var overlay := get_node_or_null(path) as CanvasItem
		if overlay and overlay.visible != show:
			overlay.visible = show


func _open_garage() -> void:
	if _garage_request.is_empty() or Dialogue.is_active or garage.visible:
		return
	pause_menu.enabled = false
	garage.open(_garage_page)


func _after_garage() -> void:
	pause_menu.enabled = true
	var request := _garage_request
	_garage_request = []
	if request.size() == 3 and request[1] != "":
		var partner: Node3D = request[2] if is_instance_valid(request[2]) else null
		Dialogue.start(request[0], request[1], partner)


func _on_game_ended(ending: StringName) -> void:
	_ending_pending = ending
	if not Dialogue.is_active:
		_play_ending.call_deferred()


func _play_ending() -> void:
	if _ending_pending == &"" or Dialogue.is_active:
		return
	var ending := _ending_pending
	_ending_pending = &""
	pause_menu.enabled = false
	epilogue.play(ending)


func _after_epilogue() -> void:
	pause_menu.enabled = true
	SceneLoader.change_level_to_file(AFTER_ENDING_LEVEL)
	await get_tree().process_frame
	SaveManager.save_game()
	SceneLoader.unload_level()
	_show_title()


func _self_check() -> void:
	var problems := PackedStringArray()
	if Database.items.is_empty() or Database.quests.is_empty() or Database.upgrades.is_empty():
		problems.append("data resources missing")
	if Dialogue.character("ilse") == null:
		problems.append("characters missing")
	var dialogue_files := 0
	var dir := DirAccess.open("res://data/dialogue")
	for file in (dir.get_files() if dir else PackedStringArray()):
		if file.ends_with(".dlg"):
			dialogue_files += 1
			var dlg := DialogueScript.load_file("res://data/dialogue/" + file)
			problems.append_array(dlg.errors)
			for target in dlg.external_gotos:
				var parts := dlg.split_external(target)
				if not DialogueScript.load_file(parts[0]).sections.has(parts[1]):
					problems.append("%s: '=> %s' goes nowhere" % [file, target])
	if dialogue_files == 0:
		problems.append("no .dlg files (check the export filter)")
	var scripts := 0
	var folders := ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		var listing := DirAccess.open(folder)
		if listing == null:
			continue
		for sub in listing.get_directories():
			folders.append(folder.path_join(sub))
		for file in listing.get_files():
			if file.ends_with(".gd") or file.ends_with(".gd.remap"):
				var script_path := folder.path_join(file.trim_suffix(".remap"))
				var script := load(script_path) as Script
				scripts += 1
				if script == null or not script.can_instantiate():
					problems.append("script doesn't compile: " + script_path)
	for level in debug_levels:
		var instance := level.instantiate() if level else null
		if instance == null:
			problems.append("a level failed to load")
		else:
			instance.free()
	print("SELF-CHECK items=%d quests=%d upgrades=%d dialogue_files=%d levels=%d scripts=%d" % [
		Database.items.size(), Database.quests.size(), Database.upgrades.size(), dialogue_files, debug_levels.size(), scripts])
	for problem in problems:
		print("SELF-CHECK problem: ", problem)
	print("SELF-CHECK ", "OK" if problems.is_empty() else "FAILED")
	get_tree().quit(0 if problems.is_empty() else 1)


func _open_options(from: Control) -> void:
	from.set_active(false)
	options_menu.open()
	await options_menu.closed
	from.set_active(true)


func _show_title() -> void:
	get_tree().paused = false
	AudioManager.play_music(&"hub")
	pause_menu.enabled = false
	title_menu.open()


func _hide_title() -> void:
	title_menu.close()
	pause_menu.enabled = true
