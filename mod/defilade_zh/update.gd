extends HTTPRequest
## Defilade_es: aviso de versión nueva, adaptado de update.gd de Defilade_zh v0.4.1 (MIT, Minidoracat).
## La primera vez que se abre el menú principal, 2 segundos después, hace una única petición GET a la página
## /releases/latest del repositorio en GitHub. No envía datos del juego ni del jugador, no sigue la redirección
## y no lee el cuerpo: solo saca la etiqueta (vX.Y.Z) de la cabecera Location.
## Si es más nueva que la instalada y el jugador no la ha descartado, aparece un aviso arriba a la derecha del menú
## con un botón que abre la página de descarga. No descarga ni instala nada por su cuenta.
## Sin conexión, con la petición bloqueada o con una respuesta rara no muestra nada.
## Se desactiva con check_update = false en config.cfg.

const URL := "https://github.com/MegaStartBlue/defilade-es-info/releases/latest"
const _CREDIT := preload("credit.gd")
const _SKIP := "user://defilade_zh/update_skip"  # etiqueta de la versión que el jugador pidió no volver a avisar
const _TEXT := {
	"title": "Nueva versión del mod: %s",
	"how": "Tienes la %s. Descarga el ZIP, cierra el juego y ejecuta INSTALAR.bat.",
	"open": "Ir a la descarga",
	"opened": "Enlace copiado",
	"skip": "No avisar de esta versión",
	"close": "Cerrar",
}
const _W := 340.0  # coordenadas lógicas de 1600×900; la esquina superior derecha no tapa el menú
const _EDGE := 28

var latest := ""  # etiqueta más nueva que la instalada; "" = sin respuesta o sin novedades
var _ver: String
var _asked := false
var _closed := false  # se pulsó Cerrar: no volver a mostrarlo en esta sesión
var _mark: Label
var _page: Control
var _card: Control


func _init(_lang: String, ver: String) -> void:
	_ver = ver
	name = "DefiladeEsUpdateCheck"
	process_mode = PROCESS_MODE_ALWAYS  # recibir la respuesta aunque el juego esté en pausa
	timeout = 10.0
	max_redirects = 0
	body_size_limit = 65536
	request_completed.connect(_done)


## credit.gd lo llama cada vez que se construye el menú principal: muestra el aviso si ya se sabe de una versión nueva
## y, la primera vez, lanza la consulta.
func on_menu(mark: Label, page: Control) -> void:
	_mark = mark
	_page = page
	page.visibility_changed.connect(_sync)
	_show()
	if _asked:
		return
	_asked = true
	if DisplayServer.get_name() == "headless" or nums(_ver, true).is_empty():
		return
	# No al instante: el temporizador de HTTPRequest cuenta los primeros fotogramas lentos del arranque y daría tiempo agotado.
	await get_tree().create_timer(2.0).timeout
	request(URL, ["User-Agent: Defilade-es-info"])


func _done(_result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	var tag := parse(headers)
	if newer(tag, _ver) and tag != FileAccess.get_file_as_string(_SKIP).strip_edges():
		latest = tag
		_show()


## La redirección de /releases/latest termina en la etiqueta más nueva; "" si no está.
static func parse(headers: PackedStringArray) -> String:
	for h in headers:
		if h.to_lower().begins_with("location:") and h.contains("/releases/tag/"):
			return h.get_slice("/releases/tag/", 1).strip_edges()
	return ""


## v1.2.3 → [1, 2, 3]; [] si no tiene ese formato. whole: no admite nada detrás (-dev, rutas, espacios).
static func nums(v: String, whole: bool) -> Array:
	var m := RegEx.create_from_string("^v([0-9]{1,4})\\.([0-9]{1,4})\\.([0-9]{1,4})" + ("$" if whole else "")).search(v)
	return [int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3))] if m != null else []


static func newer(tag: String, cur: String) -> bool:
	var a := nums(tag, true)
	var b := nums(cur, false)
	return a.size() == 3 and b.size() == 3 and a > b


func _show() -> void:
	if latest == "" or _closed or not is_instance_valid(_mark) or is_instance_valid(_card):
		return
	_card = _make_card()
	_mark.get_parent().add_child(_card)  # cuelga del menú: se libera con él al entrar en una partida
	_card.minimum_size_changed.connect(_fit)
	_fit()
	_sync()
	# El texto con ajuste de línea no tiene ancho en el primer fotograma: aparecer transparente y fundir cuando esté maquetado.
	_card.modulate.a = 0.0
	_card.create_tween().tween_property(_card, ^"modulate:a", 1.0, 0.3).set_delay(0.1)


func _fit() -> void:
	_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, _EDGE)


## Solo en la portada del menú principal.
func _sync() -> void:
	if is_instance_valid(_card) and is_instance_valid(_page):
		_card.visible = _page.visible


func _dismiss(skip: bool) -> void:
	_closed = true
	if skip:
		DirAccess.make_dir_recursive_absolute(_SKIP.get_base_dir())
		var f := FileAccess.open(_SKIP, FileAccess.WRITE)
		if f != null:
			f.store_string(latest)
	_card.queue_free()


func _make_card() -> PanelContainer:
	var font := _mark.get_theme_font(&"font")
	var mute := _mark.get_theme_color(&"font_color")
	var card := PanelContainer.new()
	card.name = "DefiladeEsUpdate"
	card.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # ya está en español
	card.custom_minimum_size.x = _W
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # si no, el borde derecho se sale de la pantalla
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.016, 0.02, 0.025, 0.86)
	box.border_color = Color(_CREDIT.LINK, 0.45)
	box.set_border_width_all(1)
	box.corner_radius_top_right = 10
	box.corner_detail = 1
	box.set_content_margin_all(16)
	card.add_theme_stylebox_override(&"panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	card.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label(_TEXT.title % latest, _CREDIT.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := _CREDIT.link(_TEXT.close, mute)
	close.pressed.connect(_dismiss.bind(false))
	head.add_child(close)
	var how := _label(_TEXT.how % _ver, mute)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(how)

	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	col.add_child(row)
	var go := _CREDIT.link(_TEXT.open)
	_CREDIT.wire(go, URL, _TEXT.opened)
	row.add_child(go)
	var skip := _CREDIT.link(_TEXT.skip, mute)
	skip.pressed.connect(_dismiss.bind(true))
	row.add_child(skip)

	for c: Control in card.find_children("*", "Control", true, false):
		c.add_theme_font_override(&"font", font)
		c.add_theme_font_size_override(&"font_size", 14 if c == title else 12)
	return card


func _label(text: String, colour: Color) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # antes de asignar text, como en credit.gd link()
	l.text = text
	l.add_theme_color_override(&"font_color", colour)
	return l
