extends Node
## Defilade_es: historial de partidas en el menú principal.
## Al volver de una partida muestra una tarjeta con el resultado; la página completa se abre desde ella o desde el pie del menú.
## Solo existe en la portada del menú: cuelga de él y se libera al entrar en una partida.

const _HISTORY := preload("match_history.gd")
const _CREDIT := preload("credit.gd")
const _W := 340.0  # como la tarjeta de versión nueva (update.gd)
const _EDGE := 28.0
const _GAP := 12.0
const _LOG_DELAY := 1.0  # el juego anota el final de la partida justo al construir el menú
const _MAX_ROWS := 200
const _GOOD := Color(0.55, 0.82, 0.55)
const _BAD := Color(0.90, 0.47, 0.42)
const _RESULT := {
	"won": "VICTORIA", "lost": "DERROTA", "surrendered": "RENDIDA", "left": "ABANDONADA", "cut": "CORTADA", "drawn": "EMPATE",
}
const _WHY := {
	"won": {"forfeit": "Se rindió el rival", "tickets": "El rival se quedó sin puntos", "broken": "Ejército rival derrotado"},
	"lost": {"forfeit": "Se rindió tu equipo", "tickets": "Te quedaste sin puntos", "broken": "Tu ejército fue derrotado"},
	"surrendered": {"forfeit": "Te rendiste"},
}

var _history: RefCounted = _HISTORY.new()
var _mark: Label
var _page: Control
var _host: Node
var _card: PanelContainer
var _sheet: Control


func _ready() -> void:
	name = "DefiladeEsMatchHistory"
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_watch)


func _watch(n: Node) -> void:
	if n is CanvasLayer and n.get_script() != null and (n.get_script() as Script).get_global_name() == &"TesterMenu":
		n.ready.connect(_on_menu.bind(n), CONNECT_ONE_SHOT)


func _on_menu(menu: Node) -> void:
	_mark = menu.get("_mark") as Label
	_page = menu.get("_main_page") as Control
	if _mark == null or _page == null:
		return
	_host = _mark.get_parent()
	_page.visibility_changed.connect(_sync)
	_add_footer_link()
	await get_tree().create_timer(_LOG_DELAY).timeout
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	var fresh: Array = _history.update()
	if not fresh.is_empty():
		_show_card(fresh.back())


func _add_footer_link() -> void:
	var credit := _mark.get_node_or_null(^"DefiladeZhCredit")
	if credit == null:
		return
	var open := _CREDIT.link("Historial de partidas")
	open.add_theme_font_override(&"font", _mark.get_theme_font(&"font"))
	open.add_theme_font_size_override(&"font_size", _mark.get_theme_font_size(&"font_size"))
	open.pressed.connect(_open_sheet)
	credit.add_child(open)


## Solo en la portada, como el resto de avisos del mod.
func _sync() -> void:
	if not is_instance_valid(_page):
		return
	if is_instance_valid(_card):
		_card.visible = _page.visible
	if is_instance_valid(_sheet) and not _page.visible:
		_sheet.queue_free()


# --- Tarjeta de la última partida ---

func _show_card(m: Dictionary) -> void:
	_card = PanelContainer.new()
	_card.name = "DefiladeEsLastMatch"
	_card.custom_minimum_size.x = _W
	_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_card.add_theme_stylebox_override(&"panel", _box(0.86, 16))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	_card.add_child(col)
	var mute := _mark.get_theme_color(&"font_color")

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("ÚLTIMA PARTIDA", mute, 12)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_link("Cerrar", _card.queue_free, mute))
	col.add_child(_label(_RESULT[m.result], _colour(m.result), 20))
	var details := [_kind(m), _clock(m.seconds), _why(m)].filter(func(t: String) -> bool: return t != "")
	col.add_child(_wrapped("  ·  ".join(details), mute))
	col.add_child(_wrapped(_summary(m.online), _CREDIT.INK))
	col.add_child(_link("Ver historial", _open_sheet))

	_host.add_child(_card)
	_host.child_order_changed.connect(_fit_card)
	_card.minimum_size_changed.connect(_fit_card)
	_fit_card()
	_sync()
	# El texto con ajuste de línea no tiene ancho en el primer fotograma: fundir cuando esté maquetado, como en update.gd.
	_card.modulate.a = 0.0
	_card.create_tween().tween_property(_card, ^"modulate:a", 1.0, 0.3).set_delay(0.1)


## Arriba a la derecha; si también está el aviso de versión nueva, debajo de él.
func _fit_card() -> void:
	if not is_instance_valid(_card) or not _card.is_inside_tree():
		return
	_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(_EDGE))
	var notice := _host.get_node_or_null(^"DefiladeEsUpdate") as Control
	if notice == null or notice.is_queued_for_deletion():
		return
	if not notice.resized.is_connected(_fit_card):
		notice.resized.connect(_fit_card)
	var height := _card.size.y
	_card.offset_top = notice.offset_top + notice.size.y + _GAP
	_card.offset_bottom = _card.offset_top + height


# --- Página del historial ---

func _open_sheet() -> void:
	if is_instance_valid(_sheet) or not is_instance_valid(_host):
		return
	_history.update()
	var mute := _mark.get_theme_color(&"font_color")
	_sheet = ColorRect.new()
	_sheet.name = "DefiladeEsHistorySheet"
	_sheet.color = Color(0, 0, 0, 0.6)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _box(0.97, 24))
	panel.anchor_left = 0.15
	panel.anchor_right = 0.85
	panel.anchor_top = 0.1
	panel.anchor_bottom = 0.9
	_sheet.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("HISTORIAL DE PARTIDAS", _CREDIT.INK, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_link("Cerrar", _close_sheet, mute))
	col.add_child(_wrapped("EN LÍNEA     " + _summary(true), _CREDIT.INK))
	col.add_child(_wrapped("CONTRA LA IA     " + _summary(false), _CREDIT.INK))
	col.add_child(_wrapped("Rendidas, abandonadas, cortadas y empates no cuentan en el porcentaje. Si se rinde otro de tu equipo, cuenta como derrota.", mute))
	col.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	if _history.matches.is_empty():
		scroll.add_child(_label("Todavía no hay partidas. Aquí aparecerán cuando termines la primera.", mute, 14))
	else:
		scroll.add_child(_table(mute))
	_host.add_child(_sheet)


func _table(mute: Color) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 8)
	for heading in ["FECHA", "RESULTADO", "PARTIDA", "MAPA", "DURACIÓN", "MOTIVO"]:
		grid.add_child(_label(heading, mute, 12))
	var latest: Array = _history.matches.slice(-_MAX_ROWS)
	latest.reverse()
	for m: Dictionary in latest:
		grid.add_child(_label(_date(m.date), mute, 14))
		grid.add_child(_label(_RESULT.get(m.result, ""), _colour(m.result), 14))
		grid.add_child(_label(_kind(m), _CREDIT.INK, 14))
		grid.add_child(_label(str(TranslationServer.translate(m.style)).capitalize(), mute, 14))
		grid.add_child(_label(_clock(m.seconds), mute, 14))
		var why := _label(_why(m), mute, 14)
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(why)
	return grid


func _close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()


## Escape cierra la página sin que el menú del juego lo reciba.
func _input(event: InputEvent) -> void:
	if is_instance_valid(_sheet) and event.is_action_pressed(&"ui_cancel"):
		_close_sheet()
		get_viewport().set_input_as_handled()


# --- Textos ---

func _summary(online: bool) -> String:
	var t: Dictionary = _history.totals(online)
	var bits := ["Ganadas %d" % t.won, "Perdidas %d" % t.lost]
	if t.percent >= 0:
		bits.append("%d %% de victorias" % t.percent)
	for extra in [["surrendered", "Rendidas"], ["left", "Abandonadas"], ["cut", "Cortadas"], ["drawn", "Empates"]]:
		if t[extra[0]] > 0:
			bits.append("%s %d" % [extra[1], t[extra[0]]])
	return "  ·  ".join(bits)


func _kind(m: Dictionary) -> String:
	var mode: String = {"RTS": "RTS", "CAMPAIGN": "Frentes"}.get(m.mode, str(TranslationServer.translate(m.mode)).capitalize())
	if m.rules.begins_with("CONQUEST"):
		mode = "Conquista" + m.rules.trim_prefix("CONQUEST")
	return "%s, %s" % [mode, "en línea" if m.online else "contra la IA"]


func _why(m: Dictionary) -> String:
	return _WHY.get(m.result, {}).get(m.why, "")


func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]


## "2026-12-26 21:30" → "26/12/2026 21:30"
func _date(stamp: String) -> String:
	return "%s/%s/%s %s" % [stamp.substr(8, 2), stamp.substr(5, 2), stamp.left(4), stamp.substr(11)]


func _colour(result: String) -> Color:
	return {"won": _GOOD, "lost": _BAD}.get(result, _CREDIT.LINK)


# --- Piezas con el estilo del menú ---

func _box(alpha: float, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.016, 0.02, 0.025, alpha)
	box.border_color = Color(_CREDIT.LINK, 0.45)
	box.set_border_width_all(1)
	box.corner_radius_top_right = 10
	box.corner_detail = 1
	box.set_content_margin_all(margin)
	return box


func _label(text: String, colour: Color, px: int) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # antes de asignar text: ya está en español
	l.text = text
	l.add_theme_color_override(&"font_color", colour)
	l.add_theme_font_override(&"font", _mark.get_theme_font(&"font"))
	l.add_theme_font_size_override(&"font_size", px)
	return l


func _wrapped(text: String, colour: Color) -> Label:
	var l := _label(text, colour, 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _link(text: String, action: Callable, colour: Color = _CREDIT.LINK) -> LinkButton:
	var b := _CREDIT.link(text, colour)
	b.add_theme_font_override(&"font", _mark.get_theme_font(&"font"))
	b.add_theme_font_size_override(&"font_size", 13)
	b.pressed.connect(action)
	return b
