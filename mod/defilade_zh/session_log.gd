extends Node
## The maintainer's own record of each battle, to check afterwards that the modules did their work.
## Loaded only with log_missing, and left out of the shared package. It only reads.

const PATH := "user://defilade_zh/registro.txt"
const MOST_BYTES := 300_000
const EVERY := 10.0
const _AMMO := preload("unit_ammo.gd")
const _MODULES := preload("modules.gd")

var _problems: Logger
var _heading: String
var _wait := EVERY
var _battle := 0
var _noted := {}
var _doubts := {}  # seen once: only noted when still there the next time
var _slowest := INF


func _init(heading: String, problems: Logger) -> void:
	_heading = heading
	_problems = problems
	name = "DefiladeEsSessionLog"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if FileAccess.file_exists(PATH) and FileAccess.get_size(PATH) > MOST_BYTES:
		DirAccess.rename_absolute(PATH, PATH.get_basename() + "_anterior.txt")
	_write("== %s | %s" % [Time.get_date_string_from_system(), _heading])


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		look()


func _exit_tree() -> void:
	_end_battle()


func look() -> void:
	for problem: String in _problems.kinds():
		_note("FALLO " + problem)
	var marks := get_tree().root.get_node_or_null(_AMMO.MARKS)
	var own: Variant = marks.get("ours") if marks != null else null
	var battle := marks.get_instance_id() if own is Array and not own.is_empty() else 0
	if battle != _battle:
		_end_battle()
		_battle = battle
		if battle != 0:
			_noted.clear()
			_write("batalla: empieza")
	if battle == 0:
		return
	_slowest = minf(_slowest, Engine.get_frames_per_second())
	_note("ajustes: " + _chosen())
	for entry: Dictionary in own:
		_unit(entry)
	_plates()


func _unit(entry: Dictionary) -> void:
	if not entry.get("mine", false):  # the game's list also has the units of allies
		return
	var loads := _AMMO.loads_of(entry)
	_note("unidad %s: %s" % [entry.get("fig"), "sin munición propia" if loads.is_empty() else "%d tipos" % loads.size()])
	for left in loads:
		if is_nan(left) or left < 0.0 or left > 1.0:
			_note("RARO %s: munición %s" % [entry.get("fig"), left])
		elif left <= _AMMO.LITTLE:
			_note("unidad %s: ha llegado a tener poca" % entry.get("fig"))


## With the lines always shown, every unit in the list that has ammunition must have its line.
func _plates() -> void:
	var list := get_tree().root.get_node_or_null(_AMMO.LIST)
	var plates: Variant = list.get("_items") if list != null else null
	if not plates is Array or not _MODULES.is_on(_MODULES.AMMO) or _MODULES.setting(_MODULES.AMMO, "en_la_lista") != "siempre":
		return
	var doubts := {}
	for plate: Variant in plates:
		if not is_instance_valid(plate) or not plate.get("e") is Dictionary:
			continue
		if not _AMMO.loads_of(plate.e).is_empty() and not plate.has_node(NodePath(_AMMO.BAR)):
			var missing := "RARO %s: sin línea en la lista" % plate.e.get("fig")
			doubts[missing] = true
			if _doubts.has(missing):
				_note(missing)
	_doubts = doubts


func _chosen() -> String:
	var words: Array[String] = []
	for module: Dictionary in _MODULES.LIST:
		var on := _MODULES.is_on(module.id)
		words.append("%s=%s" % [module.id, "sí" if on else "no"])
		for option: Dictionary in _MODULES.options_of(module) if on else []:
			words.append("%s=%s" % [option.key, _MODULES.setting(module.id, option.key)])
	return ", ".join(words)


func _end_battle() -> void:
	if _battle != 0:
		_write("batalla: termina, mínimo %d fps" % _slowest)
	_battle = 0
	_slowest = INF


## Each thing once per battle.
func _note(what: String) -> void:
	if not _noted.has(what):
		_noted[what] = true
		_write(what)


func _write(line: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.READ_WRITE if FileAccess.file_exists(PATH) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line("%s  %s" % [Time.get_time_string_from_system(), line])
