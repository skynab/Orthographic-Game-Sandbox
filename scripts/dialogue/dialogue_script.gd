class_name DialogueScript
extends RefCounted
## A parsed .dlg conversation file. The syntax is documented in docs/DIALOGUE.md.
##
## Each `~ title` section becomes an Array of statements (Dictionaries):
##   {type: "line",    speaker, text, cond, line}
##   {type: "choices", options: [{text, cond, body, line}], line}
##   {type: "if",      branches: [{cond, body}], else_body, line}
##   {type: "do",      expr, line}
##   {type: "goto",    target, line}
## `cond` is "" when there's no condition. `line` is the 1-based source line.
## A goto target like "crew.dlg:juno" jumps into another file (a path relative
## to this file's folder, or a full res:// path); those are checked at runtime
## and by --self-check, not when parsing.

const END := "END"

var path := ""
## title -> Array of statements
var sections: Dictionary = {}
var errors: PackedStringArray = []
## Cross-file goto targets ("file.dlg:section"), for checking once all files load.
var external_gotos: PackedStringArray = []

var _speaker_re := RegEx.create_from_string("^([A-Za-z_][A-Za-z0-9_]*):\\s+(.*)$")
var _cond_re := RegEx.create_from_string("^(.*?)\\s*\\[if\\s+(.+)\\]\\s*$")


static func load_file(file_path: String) -> DialogueScript:
	var dlg := DialogueScript.new()
	dlg.path = file_path
	if not FileAccess.file_exists(file_path):
		dlg.errors.append("%s: file not found" % file_path)
		return dlg
	dlg.parse(FileAccess.get_file_as_string(file_path))
	return dlg


static func from_text(text: String, label: String = "<text>") -> DialogueScript:
	var dlg := DialogueScript.new()
	dlg.path = label
	dlg.parse(text)
	return dlg


func parse(text: String) -> void:
	sections.clear()
	errors.clear()
	var section_lines: Dictionary = {}
	var current := ""
	var raw := text.replace("\r\n", "\n").split("\n")
	for i in raw.size():
		var line_no := i + 1
		var source: String = raw[i]
		var stripped := source.strip_edges()
		if stripped.is_empty() or stripped.begins_with("#"):
			continue
		var indent := _indent_of(source)
		if stripped.begins_with("~"):
			if indent != 0:
				_error(line_no, "section titles (~) can't be indented")
			current = stripped.substr(1).strip_edges()
			if current.is_empty():
				_error(line_no, "section title is empty")
			elif section_lines.has(current):
				_error(line_no, "duplicate section '%s'" % current)
			section_lines[current] = []
			continue
		if current.is_empty():
			_error(line_no, "text before the first ~ section")
			continue
		section_lines[current].append({"indent": indent, "text": stripped, "line": line_no})

	for title in section_lines:
		var lines: Array = section_lines[title]
		var first_indent: int = lines[0].indent if not lines.is_empty() else 0
		if first_indent != 0:
			_error(lines[0].line, "a section's first line can't be indented")
		sections[title] = _parse_block(lines, 0, 0)[0]
	for title in sections:
		_check_gotos(sections[title])


## "crew.dlg:juno" -> ["res://data/dialogue/crew.dlg", "juno"], relative to this file.
func split_external(target: String) -> PackedStringArray:
	var at := target.rfind(":")
	var file := target.substr(0, at)
	if not file.begins_with("res://"):
		file = path.get_base_dir().path_join(file)
	return PackedStringArray([file, target.substr(at + 1)])


func has_errors() -> bool:
	return not errors.is_empty()


## Parses lines[start..] at exactly `indent`. Returns [statements, next_index].
func _parse_block(lines: Array, start: int, indent: int) -> Array:
	var body: Array = []
	var i := start
	while i < lines.size():
		var entry: Dictionary = lines[i]
		if entry.indent < indent:
			break
		if entry.indent > indent:
			_error(entry.line, "unexpected indentation")
			i += 1
			continue
		var text: String = entry.text
		if text.begins_with("- "):
			var options: Array = []
			while i < lines.size() and lines[i].indent == indent and String(lines[i].text).begins_with("- "):
				var option_entry: Dictionary = lines[i]
				var split := _split_condition(String(option_entry.text).substr(2).strip_edges())
				var parsed := _parse_block(lines, i + 1, indent + 1)
				options.append({"text": split[0], "cond": split[1], "body": parsed[0], "line": option_entry.line})
				i = parsed[1]
			body.append({"type": "choices", "options": options, "line": entry.line})
		elif text.begins_with("if "):
			var branches: Array = []
			var else_body: Array = []
			var parsed := _parse_block(lines, i + 1, indent + 1)
			branches.append({"cond": text.substr(3).strip_edges(), "body": parsed[0]})
			i = parsed[1]
			while i < lines.size() and lines[i].indent == indent:
				var follow: String = lines[i].text
				if follow.begins_with("elif "):
					parsed = _parse_block(lines, i + 1, indent + 1)
					branches.append({"cond": follow.substr(5).strip_edges(), "body": parsed[0]})
					i = parsed[1]
				elif follow == "else":
					parsed = _parse_block(lines, i + 1, indent + 1)
					else_body = parsed[0]
					i = parsed[1]
					break
				else:
					break
			body.append({"type": "if", "branches": branches, "else_body": else_body, "line": entry.line})
		elif text == "else" or text.begins_with("elif "):
			_error(entry.line, "'%s' without a matching 'if' above it" % text.get_slice(" ", 0))
			i += 1
		elif text.begins_with("do "):
			body.append({"type": "do", "expr": text.substr(3).strip_edges(), "line": entry.line})
			i += 1
		elif text.begins_with("=>"):
			body.append({"type": "goto", "target": text.substr(2).strip_edges(), "line": entry.line})
			i += 1
		else:
			body.append(_parse_line(entry))
			i += 1
	return [body, i]


func _parse_line(entry: Dictionary) -> Dictionary:
	var split := _split_condition(entry.text)
	var text: String = split[0]
	var speaker := ""
	var found := _speaker_re.search(text)
	if found:
		speaker = found.get_string(1)
		text = found.get_string(2)
	return {"type": "line", "speaker": speaker, "text": text, "cond": split[1], "line": entry.line}


## "Some text [if cond]" -> ["Some text", "cond"]; no condition -> [text, ""].
func _split_condition(text: String) -> Array:
	var found := _cond_re.search(text)
	if found:
		return [found.get_string(1), found.get_string(2).strip_edges()]
	return [text, ""]


func _check_gotos(body: Array) -> void:
	for statement: Dictionary in body:
		match statement.type:
			"goto":
				if ":" in statement.target:
					external_gotos.append(statement.target)
				elif statement.target != END and not sections.has(statement.target):
					_error(statement.line, "'=> %s' goes to a section that doesn't exist" % statement.target)
			"choices":
				for option: Dictionary in statement.options:
					_check_gotos(option.body)
			"if":
				for branch: Dictionary in statement.branches:
					_check_gotos(branch.body)
				_check_gotos(statement.else_body)


func _indent_of(source: String) -> int:
	var tabs := 0
	var spaces := 0
	for c in source:
		if c == "\t":
			tabs += 1
		elif c == " ":
			spaces += 1
		else:
			break
	return tabs + int(spaces / 4.0)


func _error(line_no: int, message: String) -> void:
	errors.append("%s:%d: %s" % [path, line_no, message])
