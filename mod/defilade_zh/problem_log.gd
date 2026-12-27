extends Logger
## Notes this mod's own errors of the session, so the player can report them. Errors of the game are left alone.
## It costs nothing until something fails: Godot only calls it then.

const FOLDER := "/defilade_zh/"
const TAGS: Array[String] = ["[Defilade_zh]", "[Defilade_es]", "[Módulos]", "[Ajustes]", "[Historial]", "[Ficha"]
const MOST := 10

var _guard := Mutex.new()  # errors may come from any thread
var _times := {}


func found() -> Array[String]:
	var lines: Array[String] = []
	_guard.lock()
	for problem: String in _times:
		lines.append(problem if _times[problem] == 1 else "%s (%d veces)" % [problem, _times[problem]])
	_guard.unlock()
	return lines


## Without how many times each.
func kinds() -> Array:
	_guard.lock()
	var problems := _times.keys()
	_guard.unlock()
	return problems


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
	var said := code if rationale == "" else rationale
	var place := _place_in_mod(function, file, line, backtraces)
	if place == "" and not TAGS.any(said.begins_with):
		return
	var problem := said if place == "" else "%s - %s" % [place, said]
	_guard.lock()
	if _times.has(problem) or _times.size() < MOST:
		_times[problem] = _times.get(problem, 0) + 1
	_guard.unlock()


static func _place_in_mod(function: String, file: String, line: int, backtraces: Array[ScriptBacktrace]) -> String:
	if _is_ours(file):
		return "%s:%d %s" % [file.get_file(), line, function]
	for trace in backtraces:
		for i in trace.get_frame_count():
			if _is_ours(trace.get_frame_file(i)):
				return "%s:%d %s" % [trace.get_frame_file(i).get_file(), trace.get_frame_line(i), trace.get_frame_function(i)]
	return ""


static func _is_ours(file: String) -> bool:
	return file.replace("\\", "/").contains(FOLDER)
