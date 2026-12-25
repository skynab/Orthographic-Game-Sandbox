extends Node
## Runs conversations.
##
## - Modal: one at a time. The DialogBox shows it, the player stands still in its
##   Talk state, and the UI calls advance() / choose().
## - Ambient: lines play on their own in a corner panel and nothing pauses
##   (radio calls now, crew chatter on the road later). Choices in an ambient
##   conversation always take the first available option.
##
## Lines are reported as {speaker, name, text, character: CharacterData or null}.

signal line_started(line: Dictionary)
signal choices_started(options: PackedStringArray)
signal conversation_ended
signal ambient_line_started(line: Dictionary)
signal ambient_ended

const CHARACTERS_DIR := "res://data/characters"
## Ambient lines stay up for their typing time plus this long.
const AMBIENT_CHARS_PER_SECOND := 40.0
const AMBIENT_HOLD := 1.8

var is_active := false
## The node the player is talking to (an Npc), if any.
var partner: Node3D

var _runner: DialogueRunner
var _title := ""
var _ambient: DialogueRunner
var _ambient_timer := 0.0
var _cast: Dictionary = {}
var _scripts: Dictionary = {}
var _context := DialogueContext.new()


func _ready() -> void:
	_load_cast()
	_paint_cast.call_deferred()


func start(path: String, title: String = "start", talking_to: Node3D = null) -> bool:
	if is_active:
		return false
	var runner := DialogueRunner.new(get_dialogue(path), _context)
	runner.loader = get_dialogue
	if not runner.start(title):
		return false
	_runner = runner
	_title = title
	is_active = true
	partner = talking_to
	EventBus.dialog_started.emit(StringName(title))
	_step()
	return true


## The file the current conversation is in ("" if none).
func current_file() -> String:
	return _runner.dialogue.path if _runner else ""


## Show the next line (the UI calls this when the player advances).
func advance() -> void:
	if is_active and not _runner.is_waiting_for_choice():
		_step()


func choose(index: int) -> void:
	if is_active and _runner.is_waiting_for_choice():
		_runner.choose(index)
		_step()


## Drop any conversation at once (the level is being swapped out under it).
func abort() -> void:
	_ambient = null
	if is_active:
		_finish()


func play_ambient(path: String, title: String) -> bool:
	var runner := DialogueRunner.new(get_dialogue(path), _context)
	runner.loader = get_dialogue
	if not runner.start(title):
		return false
	_ambient = runner
	_ambient_next()
	return true


func is_ambient_playing() -> bool:
	return _ambient != null


func character(id: String) -> CharacterData:
	return _cast.get(id.to_lower())


func get_dialogue(path: String) -> DialogueScript:
	if not _scripts.has(path):
		var dlg := DialogueScript.load_file(path)
		for error in dlg.errors:
			push_error(error)
		_scripts[path] = dlg
	return _scripts[path]


## Forget cached files so edited .dlg files are re-read.
func reload() -> void:
	_scripts.clear()


func _process(delta: float) -> void:
	if _ambient:
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			_ambient_next()


func _step() -> void:
	var event := _runner.next()
	match event.type:
		"line":
			line_started.emit(_describe(event))
		"choices":
			choices_started.emit(event.options)
		_:
			_finish()


func _finish() -> void:
	is_active = false
	partner = null
	_runner = null
	conversation_ended.emit()
	EventBus.dialog_ended.emit(StringName(_title))


func _ambient_next() -> void:
	var event := _ambient.next()
	while event.type == "choices":
		_ambient.choose(0)
		event = _ambient.next()
	if event.type == "line":
		var line := _describe(event)
		ambient_line_started.emit(line)
		_ambient_timer = String(line.text).length() / AMBIENT_CHARS_PER_SECOND + AMBIENT_HOLD
	else:
		_ambient = null
		ambient_ended.emit()


func _describe(event: Dictionary) -> Dictionary:
	var data := character(event.speaker)
	var shown_name: String = data.display_name if data else String(event.speaker).capitalize()
	return {"speaker": event.speaker, "name": shown_name, "text": event.text, "character": data}


## Paint every portrait while the title screen is up (about 40 ms all told),
## so the first conversation doesn't hitch.
func _paint_cast() -> void:
	for data: CharacterData in _cast.values():
		if data.portrait == null:
			PortraitPainter.texture(data, PortraitPainter.Frame.IDLE)


func _load_cast() -> void:
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir == null:
		return
	for file in dir.get_files():
		# Exported builds list resources as "name.tres.remap".
		var file_name := file.trim_suffix(".remap")
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			var data := load(CHARACTERS_DIR.path_join(file_name)) as CharacterData
			if data and data.id != &"":
				_cast[String(data.id).to_lower()] = data
