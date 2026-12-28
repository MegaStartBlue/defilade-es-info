extends Node
## The mod's features, each one loaded apart so the player can switch it off and one failing never takes the rest down.

const TRANSLATION := "traduccion"
const CAMERA := "camara"
const AMMO := "municion"
const IDENTITY := "identificacion"
const TEXTS := "Textos y datos"
const MAP := "En el mapa"
const VIEW := "Vista"
## In the order of the menu.
const GROUPS: Array[String] = [TEXTS, MAP, VIEW]
const AMMO_CHOICES := {"siempre": "Siempre", "poca": "Si queda poca", "nunca": "Nunca"}
## Orange and red are left out: they are the warnings.
const AMMO_COLOURS := {
	"arena": Color(0.90, 0.80, 0.52),
	"blanco": Color(0.96, 0.96, 0.96),
	"gris": Color(0.62, 0.66, 0.70),
	"amarillo": Color(1.0, 0.90, 0.20),
	"lima": Color(0.60, 1.0, 0.20),
	"verde_vivo": Color(0.25, 0.80, 0.25),
	"verde": Color(0.36, 0.84, 0.74),
	"celeste": Color(0.45, 0.88, 1.0),
	"azul": Color(0.30, 0.45, 1.0),
	"violeta": Color(0.70, 0.50, 1.0),
	"magenta": Color(0.95, 0.30, 0.85),
	"rosa": Color(1.0, 0.60, 0.78),
}
const AMMO_COLOUR_NAMES := {
	"arena": "Arena",
	"blanco": "Blanco",
	"gris": "Gris",
	"amarillo": "Amarillo",
	"lima": "Lima",
	"verde_vivo": "Verde",
	"verde": "Turquesa",
	"celeste": "Celeste",
	"azul": "Azul",
	"violeta": "Violeta",
	"magenta": "Magenta",
	"rosa": "Rosa",
}
## None of them is among the colours for the player's side, so an enemy never looks like an ally.
const ENEMY_COLOURS := {
	"rojo": Color(1.0, 0.16, 0.13),
	"naranja": Color(1.0, 0.50, 0.05),
	"fucsia": Color(1.0, 0.08, 0.50),
	"granate": Color(0.66, 0.04, 0.10),
}
## The colour that the game gives each player in the match, instead of one of the list.
const MATCH_COLOUR := "partida"
const SIDE_COLOUR_NAMES := {
	MATCH_COLOUR: "El de la partida",
	"arena": "Arena",
	"blanco": "Blanco",
	"gris": "Gris",
	"amarillo": "Amarillo",
	"lima": "Lima",
	"verde_vivo": "Verde",
	"verde": "Turquesa",
	"celeste": "Celeste",
	"azul": "Azul",
	"violeta": "Violeta",
	"magenta": "Magenta",
	"rosa": "Rosa",
}
## "settings" and "look" are the module's page in the menu; "look" has a title of its own.
const LIST := [
	{"id": TRANSLATION, "group": TEXTS, "name": "Traducción al español", "say": "Los textos del juego en español. Los subtítulos del tutorial cambian al reiniciar.", "script": ""},
	{"id": "ficha", "group": TEXTS, "name": "Ficha de la unidad", "say": "Panel con los datos de la unidad que señalas.", "script": "ficha.gd"},
	{"id": "historial", "group": TEXTS, "name": "Historial de partidas", "say": "Tarjeta de la última partida y página con tus estadísticas.", "script": "match_history_view.gd"},
	{"id": CAMERA, "group": VIEW, "name": "Cámara", "say": "Cámara libre y zoom. Apagada, solo queda la del juego.", "script": "free_camera.gd", "settings": [
		{"key": "zoom_al_raton", "name": "Zoom hacia el ratón", "usual": true},
		{"key": "velocidad_giro", "name": "Velocidad de giro de la cámara libre", "usual": 120, "choices": {60: "Lenta", 120: "Normal", 180: "Rápida", 240: "Muy rápida"}},
		{"key": "giro_invertido", "name": "Invertir el giro de la cámara libre", "usual": false},
	]},
	{"id": AMMO, "group": MAP, "name": "Munición de tus unidades", "say": "Línea en su icono: lo que le queda y, con otro color, las cajas para otros.", "script": "unit_ammo.gd", "settings": [
		{"key": "en_la_lista", "name": "En la lista, arriba a la izquierda", "usual": "siempre", "choices": AMMO_CHOICES},
		{"key": "en_el_mapa", "name": "Sobre el mapa, en cada unidad", "usual": "siempre", "choices": AMMO_CHOICES},
	], "look_name": "Colores y grosor", "look": [
		{"key": "color_municion", "name": "Su munición", "usual": "arena", "choices": AMMO_COLOUR_NAMES, "colours": AMMO_COLOURS, "unlike": "color_cajas"},
		{"key": "color_avisos", "name": "Avisos de poca munición", "usual": "naranja_rojo", "choices": {"naranja_rojo": "Naranja y rojo", "daltonicos": "Daltónicos"}},
		{"key": "color_cajas", "name": "Cajas para otros", "usual": "verde", "choices": AMMO_COLOUR_NAMES, "colours": AMMO_COLOURS, "unlike": "color_municion"},
		{"key": "grosor", "name": "Grosor de la línea", "usual": "normal", "choices": {"fina": "Fina", "normal": "Normal", "gruesa": "Gruesa"}},
	]},
	{"id": IDENTITY, "group": MAP, "name": "Identificación de unidades", "say": "Marca en el mapa cuáles son tuyas, de tus aliados y del enemigo.", "script": "unit_identity.gd", "settings": [
		{"key": "marcar_propias", "name": "Marcar las tuyas", "usual": true},
		{"key": "marcar_aliadas", "name": "Marcar las de tus aliados", "usual": true},
		{"key": "marcar_enemigas", "name": "Marcar las del enemigo", "usual": true},
	], "look_name": "Diseño y colores", "look": [
		{"key": "forma_propias", "name": "Tus unidades", "usual": "marco", "choices": {"marco": "Marco", "esquinas": "Esquinas"}},
		{"key": "forma_seleccion", "name": "Al seleccionarlas", "usual": "esquinas", "choices": {"esquinas": "Esquinas blancas", "halo": "Halo de luz", "fondo": "Fondo", "fondo_vivo": "Fondo vivo"}},
		{"key": "forma_aliadas", "name": "Aliados", "usual": "barra_borde", "choices": {"barra_borde": "Barra y borde", "barra": "Barra", "barra_abajo": "Barra abajo"}},
		{"key": "forma_enemigas", "name": "Enemigos", "usual": "esquina", "choices": {"esquina": "Esquina", "puntas": "Puntas", "fondo": "Fondo", "recortado": "Recortado", "esquinas": "Solo esquinas", "barras": "Barras"}},
		{"key": "color_propias", "name": "Tu color", "usual": MATCH_COLOUR, "automatic": MATCH_COLOUR, "choices": SIDE_COLOUR_NAMES, "colours": AMMO_COLOURS, "unlike": "color_aliadas"},
		{"key": "color_aliadas", "name": "Color de aliados", "usual": MATCH_COLOUR, "automatic": MATCH_COLOUR, "choices": SIDE_COLOUR_NAMES, "colours": AMMO_COLOURS, "unlike": "color_propias"},
		{"key": "color_enemigas", "name": "Color de enemigos", "usual": "rojo", "choices": {"rojo": "Rojo", "naranja": "Naranja", "fucsia": "Fucsia", "granate": "Granate"}, "colours": ENEMY_COLOURS},
		{"key": "grosor", "name": "Grosor", "usual": "normal", "choices": {"fino": "Fino", "normal": "Normal", "grueso": "Grueso"}},
	]},
]
const _SETTINGS := preload("mod_settings.gd")
const _SECTION := "modulos"
const _ALL := "todo"
const _PROBLEMS := preload("problem_log.gd")
const _REPORT := preload("problem_report.gd")

var _base_dir: String
var _translate: Callable  # takes whether to translate; false when that needs a restart
var _translation_waits := false
var _running := {}
var _problems := _PROBLEMS.new()


func _init(base_dir: String, translate: Callable) -> void:
	_base_dir = base_dir
	_translate = translate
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
	return all_on() and chosen_on(id)


## The switch of the whole mod. Each module keeps its own choice while it is off.
static func all_on() -> bool:
	return _SETTINGS.value(_SECTION, _ALL, true)


static func put_all_on(on: bool) -> void:
	_SETTINGS.put(_SECTION, _ALL, on)


static func chosen_on(id: String) -> bool:
	return _SETTINGS.value(_SECTION, id, true)


static func put_on(id: String, on: bool) -> void:
	_SETTINGS.put(_SECTION, id, on)


## What the player chose for one of a module's own settings; the usual value when there is none or it makes no sense.
static func setting(id: String, key: String) -> Variant:
	for option: Dictionary in options_of(module(id)):
		if option.key == key:
			var chosen: Variant = _SETTINGS.value(id, key, option.usual)
			return chosen if not option.has("choices") or option.choices.has(chosen) else option.usual
	return null


static func module(id: String) -> Dictionary:
	for known: Dictionary in LIST:
		if known.id == id:
			return known
	return {}


static func options_of(described: Dictionary) -> Array:
	return described.get("settings", []) + described.get("look", [])


static func usual_settings(id: String) -> void:
	for option: Dictionary in options_of(module(id)):
		put_setting(id, option.key, option.usual)


## Icons drawn by the module itself with what is chosen now; none when it is not running.
func sample(id: String) -> Array:
	var node: Variant = _running.get(id)
	return node.call(&"sample") if is_instance_valid(node) and node.has_method(&"sample") else []


static func put_setting(id: String, key: String, chosen: Variant) -> void:
	_SETTINGS.put(id, key, chosen)


func switch(module: Dictionary, on: bool) -> void:
	put_on(module.id, on)
	_apply(module)


func switch_all(on: bool) -> void:
	put_all_on(on)
	for module: Dictionary in LIST:
		_apply(module)


## The game started without the translation, and the player wants it now.
func translation_waits() -> bool:
	return _translation_waits


func _apply(module: Dictionary) -> void:
	if module.id == TRANSLATION:
		_translation_waits = not _translate.call(is_on(TRANSLATION))
	elif is_on(module.id):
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
