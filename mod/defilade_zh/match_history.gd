extends RefCounted
## Defilade_es: historial de partidas del jugador.
## Lee los registros que el propio juego escribe en user://play_logs y guarda el resultado de cada partida en
## user://defilade_zh/partidas.json, porque el juego borra los registros antiguos. No envía nada ni toca la partida.
## El modo libre (BATTLE SANDBOX) y las partidas en las que solo se mira no se guardan.

const LOGS := "user://play_logs"
const STORE := "user://defilade_zh/partidas.json"

const WON := "won"
const LOST := "lost"
const SURRENDERED := "surrendered"  # se rindió el jugador; si se rinde otro de su equipo es una derrota
const LEFT := "left"  # salió al menú o cerró el juego
const CUT := "cut"  # se cerró el anfitrión, se cayó la conexión o falló el juego
const DRAWN := "drawn"

var matches: Array = []  # de la más antigua a la más reciente
var _read: Array = []  # registros terminados que ya no hace falta volver a leer
var _logs: String
var _store: String


func _init(logs := LOGS, store := STORE) -> void:
	_logs = logs
	_store = store
	_load()


## Añade las partidas nuevas y devuelve las que acaban de terminar en la sesión actual.
func update() -> Array:
	var names := _log_names()
	var known := {}
	for m: Dictionary in matches:
		known[m.id] = true
	var fresh := []
	var before := matches.size()
	var read_before := _read.duplicate()
	for i in names.size():
		var file: String = names[i]
		var current := i == names.size() - 1
		if _read.has(file):
			continue
		for m: Dictionary in parse(file, FileAccess.get_file_as_string(_logs.path_join(file)), current):
			if known.has(m.id):
				continue
			matches.append(m)
			if current:
				fresh.append(m)
		if not current:
			_read.append(file)
	_read = _read.filter(func(file: String) -> bool: return names.has(file))
	if matches.size() != before or _read != read_before:
		matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
		_save()
	return fresh


## Partidas de un registro. live: el juego sigue escribiéndolo, así que una partida sin final aún puede estar en curso.
static func parse(file: String, text: String, live: bool) -> Array:
	var found := []
	var open := {}
	var quit := false
	var forfeit := false
	var line_re := RegEx.create_from_string("(?m)^(\\d+):(\\d\\d):(\\d\\d)\\.\\d+ +(MATCH +start|MATCH +over|MENU|LOG +closed) *(.*)$")
	for hit in line_re.search_all(text):
		var at := int(hit.get_string(1)) * 3600 + int(hit.get_string(2)) * 60 + int(hit.get_string(3))
		var kind := hit.get_string(4)
		var rest := hit.get_string(5).strip_edges()
		if kind.ends_with("start"):
			_finish(found, open, CUT, at)
			open = _start(file, at, rest)
			quit = false
			forfeit = false
		elif open.is_empty():
			continue
		elif kind.ends_with("over"):
			_over(open, rest, forfeit)
			_finish(found, open, open.result, at)
			open = {}
		elif kind.ends_with("closed"):
			_finish(found, open, LEFT, at)
			open = {}
		elif rest == "FORFEIT":
			forfeit = true
		elif rest.begins_with("QUIT"):
			quit = true
		elif rest.begins_with("the front end"):
			_finish(found, open, LEFT if quit else CUT, at)
			open = {}
	if not live:
		_finish(found, open, CUT, -1)
	return found


static func _start(file: String, at: int, rest: String) -> Dictionary:
	var parts := Array(rest.split("|")).map(func(p: String) -> String: return p.strip_edges())
	var own := ""
	var net := ""
	var rules := ""
	for p: String in parts:
		if p.contains("(you)"):
			for side in p.split(" v "):
				if side.contains("(you)"):
					own = side.get_slice("(you)", 0).strip_edges()
		elif p.begins_with("single player") or p.begins_with("hosting") or p.begins_with("joined"):
			net = p
		elif p.begins_with("rules "):
			rules = p.trim_prefix("rules ")
	var stamp := file.trim_prefix("play_").trim_suffix(".log")
	var day := stamp.get_slice("_", 0)
	var began := Time.get_unix_time_from_datetime_string(day + "T" + stamp.get_slice("_", 1).replace("-", ":")) + at
	return {
		"id": "%s+%06d" % [stamp, at],
		"date": Time.get_datetime_string_from_unix_time(began, true).left(16),
		"mode": parts[0],
		"rules": rules,
		"style": parts[1].get_slice(",", 1).strip_edges() if parts.size() > 1 and parts[1].contains(",") else "",
		"online": net.contains("VERSUS"),
		"seconds": 0,
		"why": "",
		"result": "",
		"_own": own,
		"_at": at,
	}


static func _over(m: Dictionary, rest: String, forfeit: bool) -> void:
	var own_forfeit := rest.contains(": %s forfeited" % m._own)
	if rest.contains("(you won)"):
		m.result = WON
	elif rest.contains("(you lost)"):
		m.result = SURRENDERED if forfeit and own_forfeit else LOST
	else:
		m.result = DRAWN
	if rest.contains("forfeited"):
		m.why = "forfeit"
	elif rest.contains("out of tickets"):
		m.why = "tickets"
	elif rest.contains("army is broken"):
		m.why = "broken"
	var clock := RegEx.create_from_string("after (?:(\\d+):)?(\\d+):(\\d\\d)").search(rest)
	if clock != null:
		m.seconds = int(clock.get_string(1)) * 3600 + int(clock.get_string(2)) * 60 + int(clock.get_string(3))


static func _finish(found: Array, m: Dictionary, result: String, at: int) -> void:
	if m.is_empty() or m._own == "" or m.mode == "BATTLE SANDBOX":
		return
	m.result = result
	if m.seconds == 0 and at >= 0:
		m.seconds = at - m._at
	m.erase("_own")
	m.erase("_at")
	found.append(m)


## Recuento de las partidas en línea o de las jugadas contra la IA. percent es -1 si no hay ninguna que cuente.
func totals(online: bool) -> Dictionary:
	var t := {WON: 0, LOST: 0, SURRENDERED: 0, LEFT: 0, CUT: 0, DRAWN: 0}
	for m: Dictionary in matches:
		if m.online == online and t.has(m.result):
			t[m.result] += 1
	var counted: int = t[WON] + t[LOST]
	t.percent = roundi(100.0 * t[WON] / counted) if counted > 0 else -1
	return t


func _log_names() -> Array:
	var names := []
	for file in DirAccess.get_files_at(_logs):
		if file.begins_with("play_") and file.ends_with(".log") and not file.contains("_battle"):
			names.append(file)
	names.sort()
	return names


func _load() -> void:
	if not FileAccess.file_exists(_store):
		return
	var json := JSON.new()
	var data: Variant = json.data if json.parse(FileAccess.get_file_as_string(_store)) == OK else null
	if data is Dictionary and data.get("matches") is Array and data.get("read") is Array:
		matches = data.matches
		_read = data.read
	else:
		DirAccess.rename_absolute(_store, _store + ".roto")  # no sobrescribir un historial que quizá se pueda recuperar


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(_store.get_base_dir())
	var f := FileAccess.open(_store + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("[Historial] No se ha podido guardar")
		return
	f.store_string(JSON.stringify({"version": 1, "read": _read, "matches": matches}, "\t"))
	f.close()
	DirAccess.rename_absolute(_store + ".tmp", _store)
