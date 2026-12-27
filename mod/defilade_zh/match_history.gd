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
const DEFEATS := [LOST, SURRENDERED, LEFT]  # rendirse o irse es perder; una partida cortada no depende del jugador
const NO_DATA := -1  # el juego solo anota las bajas en el PC que lleva la batalla: al unirse a la sala de otro no hay
const _BATTLE_START_GAP := 120  # segundos entre el inicio en el registro del juego y en el de la batalla

var matches: Array = []  # de la más antigua a la más reciente
var _read: Array = []  # registros terminados que ya no hace falta volver a leer
var _seen := ""  # la última partida cuya tarjeta ha visto el jugador
var _logs: String
var _store: String


func _init(logs := LOGS, store := STORE) -> void:
	_logs = logs
	_store = store
	_load()


## Añade las partidas nuevas.
func update() -> void:
	var first_time := matches.is_empty() and _read.is_empty()
	var names := _log_names()
	var known := {}
	for m: Dictionary in matches:
		known[m.id] = true
	var before := matches.size()
	var read_before := _read.duplicate()
	var battles := _battle_logs(names)
	for i in names.size():
		var file: String = names[i]
		var current := i == names.size() - 1
		if _read.has(file):
			continue
		for m: Dictionary in parse(file, FileAccess.get_file_as_string(_logs.path_join(file)), current):
			if known.has(m.id):
				continue
			_add_casualties(m, battles)
			matches.append(m)
			if first_time and not current:
				_seen = m.id
		if not current:
			_read.append(file)
	_read = _read.filter(func(file: String) -> bool: return names.has(file))
	if matches.size() != before or _read != read_before:
		matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
		_save()


## La última partida, si el jugador aún no ha visto su tarjeta; vacío si no hay nada nuevo.
func unseen() -> Dictionary:
	return {} if matches.is_empty() or matches.back().id == _seen else matches.back()


func mark_seen() -> void:
	if not unseen().is_empty():
		_seen = matches.back().id
		_save()


## Partidas de un registro. live: el juego sigue escribiéndolo, así que una partida sin final aún puede estar en curso.
static func parse(file: String, text: String, live: bool) -> Array:
	var found := []
	var open := {}
	var quit := false
	var forfeit := false
	var teams := ""
	var with_ai := false  # algún asiento lo lleva la IA
	var line_re := RegEx.create_from_string("(?m)^(\\d+):(\\d\\d):(\\d\\d)\\.\\d+ +(MATCH +start|MATCH +over|MENU|LOG +closed|KILLED|KNOCKED|PRINT +\\[(?:net|seats)\\](?=.*(?:humans|people) \\[)) *(.*)$")
	var teams_re := RegEx.create_from_string("\\b\\dv\\d(?:v\\d)*\\b")
	var ai_re := RegEx.create_from_string("(?:humans|people) \\[[^\\]]*false|seats \\[[^\\]]")
	for hit in line_re.search_all(text):
		var at := int(hit.get_string(1)) * 3600 + int(hit.get_string(2)) * 60 + int(hit.get_string(3))
		var kind := hit.get_string(4)
		var rest := hit.get_string(5).strip_edges()
		if kind.ends_with("start"):
			_finish(found, open, CUT, at)
			open = _start(file, at, rest)
			open.teams = teams
			open.online = open.online and not with_ai
			teams = ""
			with_ai = false
			quit = false
			forfeit = false
		elif kind.begins_with("PRINT"):
			var size := teams_re.search(rest)
			teams = size.get_string() if size != null else ""
			with_ai = ai_re.search(rest) != null
		elif open.is_empty():
			continue
		elif kind == "KILLED" or kind == "KNOCKED":
			_casualty(open, kind, rest)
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
	var sides := []
	var own := ""
	var net := ""
	var seed_text := ""
	var rules := ""
	for p: String in parts:
		if p.contains(" v ") and sides.is_empty():
			for side in p.split(" v "):
				var side_name := side.get_slice("(", 0).strip_edges()
				sides.append(side_name)
				if side.contains("(you)"):
					own = side_name
		elif p.begins_with("seed "):
			seed_text = p
		elif p.begins_with("single player") or p.begins_with("hosting") or p.begins_with("joined"):
			net = p
		elif p.begins_with("rules "):
			rules = p.trim_prefix("rules ")
	var stamp := file.trim_prefix("play_").trim_suffix(".log").trim_suffix("_battle")
	var began := _stamp_time(stamp) + at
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
		"teams": "",  # "2v2"; vacío si el juego no lo anota
		"side": _faction(own),
		"enemy": _faction(sides.filter(func(side: String) -> bool: return side != own).front() if sides.size() > 1 else ""),
		"kills": NO_DATA,
		"deaths": NO_DATA,
		"vehicles_destroyed": NO_DATA,
		"vehicles_lost": NO_DATA,
		"_own": own,
		"_sides": sides,
		"_seed": seed_text,
		"_began": began,
		"_at": at,
		"_split": net.contains("own process"),
	}


## "BLUE II" es el segundo ejército del bando BLUE.
static func _faction(side: String) -> String:
	return side.trim_suffix(" II")


## "REBELS RIFLEMAN (dead) at 1,2" o "BLUE TRUCK (knocked out) at 1,2  by RED T-90": el primer nombre es de quien cae.
static func _casualty(m: Dictionary, kind: String, rest: String) -> void:
	var victim := ""
	for side: String in m._sides:
		if rest.begins_with(side + " ") and side.length() > victim.length():
			victim = side
	if victim == "":
		return
	var ours: bool = victim == m._own
	var key := ("deaths" if ours else "kills") if kind == "KILLED" else ("vehicles_lost" if ours else "vehicles_destroyed")
	m[key] = maxi(m[key], 0) + 1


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
	if m.kills != NO_DATA or m.deaths != NO_DATA:
		_zero_missing(m)
	found.append(m)


## Con un registro que sí anota bajas, lo que no aparece es un cero y no un dato que falta.
static func _zero_missing(m: Dictionary) -> void:
	for key in ["kills", "deaths", "vehicles_destroyed", "vehicles_lost"]:
		m[key] = maxi(m[key], 0)


## Si la batalla va en su propio proceso, las bajas están en su registro (play_..._battle.log), no en el del juego.
func _add_casualties(m: Dictionary, battles: Array) -> void:
	if m._split:
		for file: String in battles:
			var stamp := file.trim_prefix("play_").trim_suffix("_battle.log")
			var opened := _stamp_time(stamp)
			if absf(opened - m._began) > _BATTLE_START_GAP:
				continue
			for b: Dictionary in parse(file, FileAccess.get_file_as_string(_logs.path_join(file)), false):
				if b._seed == m._seed and b._own == m._own:
					for key in ["kills", "deaths", "vehicles_destroyed", "vehicles_lost"]:
						m[key] = b[key]
					_zero_missing(m)
	for key: String in m.keys():
		if key.begins_with("_"):
			m.erase(key)


static func _stamp_time(stamp: String) -> float:
	return Time.get_unix_time_from_datetime_string(stamp.get_slice("_", 0) + "T" + stamp.get_slice("_", 1).replace("-", ":"))


## Las partidas PvP (todos los asientos son de personas) o las PvE (la IA lleva alguno), de la más antigua a la más reciente.
func played(online: bool) -> Array:
	return matches.filter(func(m: Dictionary) -> bool: return m.online == online)


## Estadísticas de una lista de partidas. Las cortadas y los empates solo se enumeran: no cuentan en ratios, rachas, bajas ni tiempos.
static func stats(list: Array) -> Dictionary:
	var t := {WON: 0, LOST: 0, SURRENDERED: 0, LEFT: 0, CUT: 0, DRAWN: 0}
	t.merge({"kills": 0, "deaths": 0, "with_casualties": 0, "seconds": 0, "streak": 0, "best_streak": 0})
	for m: Dictionary in list:
		if not t.has(m.result):
			continue
		t[m.result] += 1
		if not _counts(m):
			continue
		t.seconds += int(m.seconds)
		var step := 1 if m.result == WON else -1
		t.streak = t.streak + step if signi(t.streak) == step else step
		t.best_streak = maxi(t.best_streak, t.streak)
		if m.kills != NO_DATA:
			t.with_casualties += 1
			t.kills += int(m.kills)
			t.deaths += int(m.deaths)
	t.defeats = DEFEATS.reduce(func(sum: int, result: String) -> int: return sum + t[result], 0)
	t.counted = t[WON] + t.defeats
	t.win_percent = roundi(100.0 * t[WON] / t.counted) if t.counted > 0 else 0
	t.win_ratio = ratio(t[WON], t.defeats)
	t.kill_ratio = ratio(t.kills, t.deaths)
	return t


static func _counts(m: Dictionary) -> bool:
	return m.result == WON or DEFEATS.has(m.result)


## Como en los shooters: sin ninguna derrota o baja propia, el ratio es el número de victorias o bajas causadas.
static func ratio(good: int, bad: int) -> float:
	return float(good) / maxi(bad, 1)


## Estadísticas separadas por un dato de la partida ("side", "style"...), de la opción más jugada a la menos.
static func stats_by(list: Array, key: String) -> Array:
	var groups := {}
	for m: Dictionary in list:
		if m[key] != "" and _counts(m):
			groups.get_or_add(m[key], []).append(m)
	var rows := []
	for value: String in groups:
		var row := stats(groups[value])
		row.value = value
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.counted > b.counted)
	return rows


func _battle_logs(names: Array) -> Array:
	if names.all(func(file: String) -> bool: return _read.has(file)):
		return []
	return Array(DirAccess.get_files_at(_logs)).filter(func(file: String) -> bool: return file.begins_with("play_") and file.ends_with("_battle.log"))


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
		_seen = str(data.get("seen", ""))
	else:
		DirAccess.rename_absolute(_store, _store + ".roto")  # no sobrescribir un historial que quizá se pueda recuperar


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(_store.get_base_dir())
	var f := FileAccess.open(_store + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("[Historial] No se ha podido guardar")
		return
	f.store_string(JSON.stringify({"version": 1, "read": _read, "seen": _seen, "matches": matches}, "\t"))
	f.close()
	DirAccess.rename_absolute(_store + ".tmp", _store)
