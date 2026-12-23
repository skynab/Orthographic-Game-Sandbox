class_name DialogueRunner
extends RefCounted
## Steps through a DialogueScript. Pull-based: next() returns the next event,
## and when it's a choice, choose() picks one before the next next().
##   {type: "line", speaker: String, text: String}
##   {type: "choices", options: PackedStringArray}
##   {type: "end"}
## Conditions, `do` lines and {interpolations} run as Godot Expressions against
## a DialogueContext.

var dialogue: DialogueScript
var context: DialogueContext
## Loads another file for a cross-file goto. The Dialogue autoload passes its cache.
var loader: Callable = func(file_path: String) -> DialogueScript: return DialogueScript.load_file(file_path)

## Frames of {body: Array, index: int}; the top one is executing.
var _stack: Array = []
## Options currently on offer (already filtered by their conditions).
var _pending: Array = []
var _expressions: Dictionary = {}
var _interp_re := RegEx.create_from_string("\\{([^{}]+)\\}")


func _init(script_to_run: DialogueScript, ctx: DialogueContext = null) -> void:
	dialogue = script_to_run
	context = ctx if ctx else DialogueContext.new()


func start(title: String = "start") -> bool:
	_stack.clear()
	_pending.clear()
	if not dialogue.sections.has(title):
		push_error("%s: no section '~ %s'" % [dialogue.path, title])
		return false
	_stack.append({"body": dialogue.sections[title], "index": 0})
	return true


func is_waiting_for_choice() -> bool:
	return not _pending.is_empty()


func next() -> Dictionary:
	if is_waiting_for_choice():
		return {"type": "choices", "options": _option_texts()}
	while not _stack.is_empty():
		var frame: Dictionary = _stack.back()
		var body: Array = frame.body
		if frame.index >= body.size():
			_stack.pop_back()
			continue
		var statement: Dictionary = body[frame.index]
		frame.index += 1
		match statement.type:
			"line":
				if _passes(statement.cond, statement.line):
					return {"type": "line", "speaker": statement.speaker, "text": interpolate(statement.text, statement.line)}
			"do":
				evaluate(statement.expr, statement.line)
			"goto":
				_stack.clear()
				var target: String = statement.target
				if ":" in target:
					var parts := dialogue.split_external(target)
					var other: DialogueScript = loader.call(parts[0])
					if other == null or not other.sections.has(parts[1]):
						push_error("%s:%d: '=> %s' goes nowhere" % [dialogue.path, statement.line, target])
						continue
					dialogue = other
					_expressions.clear()
					target = parts[1]
				if dialogue.sections.has(target):
					_stack.append({"body": dialogue.sections[target], "index": 0})
			"if":
				var taken := false
				for branch: Dictionary in statement.branches:
					if _passes(branch.cond, statement.line):
						_stack.append({"body": branch.body, "index": 0})
						taken = true
						break
				if not taken and not statement.else_body.is_empty():
					_stack.append({"body": statement.else_body, "index": 0})
			"choices":
				_pending = statement.options.filter(func(option: Dictionary) -> bool:
					return _passes(option.cond, option.line))
				if is_waiting_for_choice():
					return {"type": "choices", "options": _option_texts()}
	return {"type": "end"}


func choose(index: int) -> void:
	if index < 0 or index >= _pending.size():
		push_error("%s: choice %d is out of range" % [dialogue.path, index])
		return
	var option: Dictionary = _pending[index]
	_pending.clear()
	_stack.append({"body": option.body, "index": 0})


## Run one expression; null (and an error) if it doesn't parse or fails.
func evaluate(code: String, line: int = 0) -> Variant:
	var expression: Expression = _expressions.get(code)
	if expression == null:
		expression = Expression.new()
		if expression.parse(code, DialogueContext.INPUT_NAMES) != OK:
			push_error("%s:%d: can't parse '%s': %s" % [dialogue.path, line, code, expression.get_error_text()])
			return null
		_expressions[code] = expression
	var result: Variant = expression.execute(context.input_values(), context, false)
	if expression.has_execute_failed():
		push_error("%s:%d: '%s' failed: %s" % [dialogue.path, line, code, expression.get_error_text()])
		return null
	return result


## Replace every {expression} in `text` with its value.
func interpolate(text: String, line: int = 0) -> String:
	var out := text
	for found in _interp_re.search_all(text):
		out = out.replace(found.get_string(0), str(evaluate(found.get_string(1), line)))
	return out


func _passes(cond: String, line: int) -> bool:
	if cond.is_empty():
		return true
	var result: Variant = evaluate(cond, line)
	return result is bool and result


func _option_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for option: Dictionary in _pending:
		texts.append(interpolate(option.text, option.line))
	return texts
