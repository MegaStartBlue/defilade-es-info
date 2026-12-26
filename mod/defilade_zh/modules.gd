extends Node
## The mod's features, each one loaded apart so the player can switch it off and one failing never takes the rest down.

const TRANSLATION := "traduccion"
const LIST := [
	{"id": TRANSLATION, "name": "Traducción al español", "say": "El cambio se aplica al reiniciar el juego.", "script": ""},
	{"id": "ficha", "name": "Ficha de la unidad", "say": "Panel con los datos de la unidad que señalas.", "script": "ficha.gd"},
	{"id": "historial", "name": "Historial de partidas", "say": "Tarjeta de la última partida y página con tus estadísticas.", "script": "match_history_view.gd"},
	{"id": "camara", "name": "Cámara libre", "say": "Giro suave e inclinación. Apagada, solo queda la cámara del juego.", "script": "free_camera.gd"},
]
const _SETTINGS := preload("mod_settings.gd")
const _SECTION := "modulos"

var _base_dir: String
var _running := {}


func _init(base_dir: String) -> void:
	_base_dir = base_dir
	name = "DefiladeEsModules"


func _ready() -> void:
	for module: Dictionary in LIST:
		if is_on(module.id):
			_start(module)
	var menu := _load("mod_menu.gd")
	if menu != null:
		add_child(menu.new(self))


static func is_on(id: String) -> bool:
	return _SETTINGS.value(_SECTION, id, true)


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


func _load(file: String) -> GDScript:
	var path := _base_dir.path_join(file)
	var script := load(path) as GDScript if FileAccess.file_exists(path) else null
	if script == null or not script.can_instantiate():
		push_warning("[Módulos] No se ha podido cargar " + file)
		return null
	return script
