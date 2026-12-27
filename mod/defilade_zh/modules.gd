extends Node
## The mod's features, each one loaded apart so the player can switch it off and one failing never takes the rest down.

const TRANSLATION := "traduccion"
const CAMERA := "camara"
const AMMO := "municion"
const AMMO_CHOICES := {"siempre": "SIEMPRE", "poca": "SI QUEDA POCA", "nunca": "NUNCA"}
const LIST := [
	{"id": TRANSLATION, "name": "Traducción al español", "say": "El cambio se aplica al reiniciar el juego.", "script": ""},
	{"id": "ficha", "name": "Ficha de la unidad", "say": "Panel con los datos de la unidad que señalas.", "script": "ficha.gd"},
	{"id": "historial", "name": "Historial de partidas", "say": "Tarjeta de la última partida y página con tus estadísticas.", "script": "match_history_view.gd"},
	{"id": CAMERA, "name": "Cámara", "say": "Cámara libre y zoom. Apagada, solo queda la del juego.", "script": "free_camera.gd", "settings": [
		{"key": "zoom_al_raton", "name": "Zoom hacia el ratón", "usual": true},
		{"key": "velocidad_giro", "name": "Cámara libre: velocidad de giro", "usual": 120, "choices": {60: "LENTA", 120: "NORMAL", 180: "RÁPIDA", 240: "MUY RÁPIDA"}},
		{"key": "giro_invertido", "name": "Cámara libre: invertir el giro", "usual": false},
	]},
	{"id": AMMO, "name": "Munición de tus unidades", "say": "Línea en su icono: naranja o roja si queda poca. En verde, las cajas para otros.", "script": "unit_ammo.gd", "settings": [
		{"key": "en_la_lista", "name": "En la lista, arriba a la izquierda", "usual": "siempre", "choices": AMMO_CHOICES},
		{"key": "en_el_mapa", "name": "Sobre el mapa, en cada unidad", "usual": "siempre", "choices": AMMO_CHOICES},
	]},
]
const _SETTINGS := preload("mod_settings.gd")
const _SECTION := "modulos"
const _PROBLEMS := preload("problem_log.gd")
const _REPORT := preload("problem_report.gd")

var _base_dir: String
var _running := {}
var _problems := _PROBLEMS.new()


func _init(base_dir: String) -> void:
	_base_dir = base_dir
	name = "DefiladeEsModules"


func _ready() -> void:
	OS.add_logger(_problems)
	for module: Dictionary in LIST:
		if is_on(module.id):
			_start(module)
	var menu := _load("mod_menu.gd")
	if menu != null:
		add_child(menu.new(self))
	if _is_maintainer():
		var record := _load("session_log.gd")
		if record != null:
			add_child(record.new("Defilade %s | mod %s" % [_game_version(), _mod_version()], _problems))


func _exit_tree() -> void:
	OS.remove_logger(_problems)


func has_problems() -> bool:
	return not _problems.found().is_empty()


func report() -> String:
	var active: Array[String] = []
	for module: Dictionary in LIST:
		if is_on(module.id):
			active.append(module.name)
	return _REPORT.text(_game_version(), _mod_version(), active, _problems.found())


static func is_on(id: String) -> bool:
	return _SETTINGS.value(_SECTION, id, true)


## What the player chose for one of a module's own settings; the usual value when there is none or it makes no sense.
static func setting(id: String, key: String) -> Variant:
	for module: Dictionary in LIST:
		if module.id == id:
			for option: Dictionary in module.settings:
				if option.key == key:
					var chosen: Variant = _SETTINGS.value(id, key, option.usual)
					return chosen if not option.has("choices") or option.choices.has(chosen) else option.usual
	return null


static func put_setting(id: String, key: String, chosen: Variant) -> void:
	_SETTINGS.put(id, key, chosen)


func switch(module: Dictionary, on: bool) -> void:
	_SETTINGS.put(_SECTION, module.id, on)
	if on:
		_start(module)
	elif is_instance_valid(_running.get(module.id)):
		_running[module.id].queue_free()
		_running.erase(module.id)


func _start(module: Dictionary) -> void:
	if module.script == "" or _running.has(module.id):
		return
	var script := _load(module.script)
	if script == null:
		return
	var node: Node = script.new()
	if node.has_method(&"setup"):
		node.call(&"setup", _base_dir)
	_running[module.id] = node
	add_child(node)


func _mod_version() -> String:
	return FileAccess.get_file_as_string(_base_dir.path_join("VERSION")).strip_edges()


static func _game_version() -> String:
	for known: Dictionary in ProjectSettings.get_global_class_list():
		if known["class"] == &"BuildStamp":
			var stamp: Variant = load(known["path"])
			if stamp is GDScript:
				return str(stamp.get_script_constant_map().get("VERSION", "versión desconocida"))
	return "versión desconocida"


## The copy installed from the project keeps logs that the shared one does not.
func _is_maintainer() -> bool:
	var config := ConfigFile.new()
	config.load(_base_dir.path_join("config.cfg"))
	return config.get_value("defilade_zh", "log_missing", false) == true


func _load(file: String) -> GDScript:
	var path := _base_dir.path_join(file)
	var script := load(path) as GDScript if FileAccess.file_exists(path) else null
	if script == null or not script.can_instantiate():
		push_warning("[Módulos] No se ha podido cargar " + file)
		return null
	return script
