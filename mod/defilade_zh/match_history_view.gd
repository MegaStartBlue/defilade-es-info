extends Node
## Defilade_es: historial de partidas en el menú principal.
## Al volver de una partida muestra una tarjeta con el resultado; la página completa se abre desde ella o desde el pie del menú.
## Solo existe en la portada del menú: cuelga de él y se libera al entrar en una partida.

const _HISTORY := preload("match_history.gd")
const _CREDIT := preload("credit.gd")
const _STYLE := preload("mod_style.gd")
const _W := 340.0  # como la tarjeta de versión nueva (update.gd)
const _EDGE := 28.0
const _GAP := 12.0
const _LOG_DELAY := 1.0  # el juego anota el final de la partida justo al construir el menú
const _SEEN_AFTER := 3.0  # segundos en pantalla para darla por vista
const _MAX_ROWS := 200
const _COLUMNS := {  # ancho mínimo de cada columna
	"FECHA": 128, "RESULTADO": 112, "PARTIDA": 160, "BANDOS": 170, "MAPA": 70, "DURACIÓN": 72, "BAJAS  /  K/D": 134, "MOTIVO": 0,
}
const _SIDES := {"BLUE": "Azul", "RED": "Rojo", "REBELS": "Rebeldes"}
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
var _notes: Control  # panel de notas del parche del juego: ocupa el mismo sitio que la tarjeta
var _notes_open := false
var _host: Node
var _footer: LinkButton
var _card: PanelContainer
var _sheet: Control
var _body: VBoxContainer
var _online := true  # pestaña abierta en la página


func _ready() -> void:
	name = "DefiladeEsMatchHistory"
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)  # solo mientras hay tarjeta
	get_tree().node_added.connect(_watch)
	var menu := get_tree().root.find_child("TesterMenu", true, false)
	if menu != null and menu.is_node_ready():  # el módulo se ha activado desde el propio menú
		_on_menu(menu)


## Al desactivar el módulo no queda nada suyo en el menú.
func _exit_tree() -> void:
	for piece: Variant in [_card, _sheet, _footer]:
		if is_instance_valid(piece):
			piece.queue_free()


func _watch(n: Node) -> void:
	if n is CanvasLayer and n.get_script() != null and (n.get_script() as Script).get_global_name() == &"TesterMenu":
		n.ready.connect(_on_menu.bind(n), CONNECT_ONE_SHOT)


func _on_menu(menu: Node) -> void:
	_mark = menu.get("_mark") as Label
	_page = menu.get("_main_page") as Control
	if _mark == null or _page == null:
		return
	_notes = menu.find_child("PatchNotes", true, false) as Control
	_host = _mark.get_parent()
	_page.visibility_changed.connect(_sync)
	_add_footer_link()
	await get_tree().create_timer(_LOG_DELAY).timeout
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	_history.update()
	var last: Dictionary = _history.unseen()
	if last.is_empty():
		return
	_show_card(last)
	# Quien cierra el juego nada más volver al menú no llega a verla: hasta entonces sigue siendo nueva.
	await get_tree().create_timer(_SEEN_AFTER).timeout
	if is_instance_valid(_card) and _card.is_visible_in_tree():
		_history.mark_seen()


func _add_footer_link() -> void:
	var credit := _mark.get_node_or_null(^"DefiladeZhCredit")
	if credit == null:
		return
	_footer = _STYLE.link("Historial de partidas", _mark.get_theme_font(&"font"), _open_sheet)
	_footer.add_theme_font_size_override(&"font_size", _mark.get_theme_font_size(&"font_size"))
	credit.add_child(_footer)


## Solo en la portada, como el resto de avisos del mod.
func _sync() -> void:
	if not is_instance_valid(_page):
		return
	if is_instance_valid(_card):
		_card.visible = _page.visible and not _notes_open and not is_instance_valid(_sheet)
	if is_instance_valid(_sheet) and not _page.visible:
		_sheet.queue_free()


## El juego no avisa cuando abre las notas del parche, solo cuando las cierra.
func _process(_delta: float) -> void:
	if not is_instance_valid(_card):
		set_process(false)
		return
	var open: bool = is_instance_valid(_notes) and _notes.has_method(&"is_open") and _notes.call(&"is_open")
	if open != _notes_open:
		_notes_open = open
		_sync()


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
	head.add_child(_link("Cerrar", _close_card, mute))
	col.add_child(_label(_RESULT[m.result], _colour(m.result), 22))
	var why := "" if m.result == _HISTORY.SURRENDERED else _why(m)  # el título ya dice que se rindió
	var details := [_kind(m), _clock(m.seconds), why].filter(func(t: String) -> bool: return t != "")
	col.add_child(_wrapped("  ·  ".join(details), mute))
	if m.kills != _HISTORY.NO_DATA:
		col.add_child(_wrapped("Bajas causadas %d  ·  Bajas propias %d" % [m.kills, m.deaths], mute))
	col.add_child(_rule())
	var t: Dictionary = _HISTORY.stats(_history.played(m.online))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override(&"separation", 28)
	tiles.add_child(_tile("V/D", _ratio(t.win_ratio, t.counted), _ratio_colour(t.win_ratio, t.counted)))
	tiles.add_child(_tile("K/D", _ratio(t.kill_ratio, t.kills + t.deaths), _ratio_colour(t.kill_ratio, t.kills + t.deaths)))
	tiles.add_child(_tile("VICTORIAS", _percent(t.win_percent, t.counted), _CREDIT.INK))
	col.add_child(tiles)
	if t.streak != 0:
		col.add_child(_label(_streak_text(t.streak), _streak_colour(t.streak), 13))
	col.add_child(_link("Ver historial", _open_sheet))

	_host.add_child(_card)
	_host.child_order_changed.connect(_fit_card)
	_card.minimum_size_changed.connect(_fit_card)
	_fit_card()
	_sync()
	set_process(true)
	# El texto con ajuste de línea no tiene ancho en el primer fotograma: fundir cuando esté maquetado, como en update.gd.
	_card.modulate.a = 0.0
	_card.create_tween().tween_property(_card, ^"modulate:a", 1.0, 0.3).set_delay(0.1)


func _close_card() -> void:
	_history.mark_seen()
	_card.queue_free()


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
	_sheet = ColorRect.new()
	_sheet.name = "DefiladeEsHistorySheet"
	_sheet.color = Color(0, 0, 0, 0.6)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _box(0.97, 28))
	panel.anchor_left = 0.1
	panel.anchor_right = 0.9
	panel.anchor_top = 0.07
	panel.anchor_bottom = 0.93
	_sheet.add_child(panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 16)
	panel.add_child(_body)
	_fill_sheet()
	_host.add_child(_sheet)
	_sheet.tree_exited.connect(_sync.call_deferred)
	_sync()


func _show_tab(online: bool) -> void:
	_online = online
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_fill_sheet()


func _fill_sheet() -> void:
	var mute := _mark.get_theme_color(&"font_color")
	var list: Array = _history.played(_online)
	var t: Dictionary = _HISTORY.stats(list)

	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 28)
	head.add_child(_label("HISTORIAL DE PARTIDAS", _CREDIT.INK, 22))
	head.add_child(_tab("PvP", true))
	head.add_child(_tab("PvE", false))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	var close := _link("Cerrar", _close_sheet, mute)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(close)
	_body.add_child(head)
	_body.add_child(_rule())

	if list.is_empty():
		_body.add_child(_label("Todavía no hay partidas aquí. Aparecerán cuando termines la primera.", mute, 14))
		return

	_body.add_child(_tiles(t))
	_body.add_child(_label(_uncounted(t), mute, 12))
	_body.add_child(_rule())
	var groups := HBoxContainer.new()
	groups.add_theme_constant_override(&"separation", 48)
	for g in [["TU BANDO", "side"], ["CONTRA", "enemy"], ["TAMAÑO", "teams"], ["MAPA", "style"]]:
		var rows: Array = _HISTORY.stats_by(list, g[1])
		if not rows.is_empty():
			groups.add_child(_breakdown(g[0], rows))
	if groups.get_child_count() > 0:
		_body.add_child(groups)
		_body.add_child(_rule())
	else:
		groups.free()

	var heading := _table_head(mute)
	_body.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var table := _table(list, mute)
	table.sort_children.connect(_align_heading.bind(heading, table))
	scroll.add_child(table)
	_body.add_child(scroll)


func _tiles(t: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	for tile in [
		_tile("RATIO V/D", _ratio(t.win_ratio, t.counted), _ratio_colour(t.win_ratio, t.counted), 34),
		_tile("RATIO K/D", _ratio(t.kill_ratio, t.kills + t.deaths), _ratio_colour(t.kill_ratio, t.kills + t.deaths), 34),
		_tile("VICTORIAS  %d" % t.won, _percent(t.win_percent, t.counted), _CREDIT.INK, 34),
		_tile("DERROTAS  %d" % t.defeats, _percent(100 - t.win_percent, t.counted), _CREDIT.INK, 34),
		_tile(_streak_caption(t.streak), _streak(t.streak), _streak_colour(t.streak), 34),
		_tile("MEJOR RACHA", _streak(t.best_streak), _CREDIT.INK, 34),
		_tile("DURACIÓN MEDIA", _clock(t.seconds / t.counted) if t.counted > 0 else "-", _CREDIT.INK, 34),
	]:
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
	return row


func _uncounted(t: Dictionary) -> String:
	var bits := []
	for extra in [["cut", "cortada", "cortadas"], ["drawn", "empate", "empates"]]:
		if t[extra[0]] > 0:
			bits.append("%d %s" % [t[extra[0]], extra[1] if t[extra[0]] == 1 else extra[2]])
	var kd := "K/D: bajas de todo tu bando, solo en partidas creadas en tu PC."
	return kd if bits.is_empty() else "No cuentan: %s.   %s" % [",  ".join(bits), kd]


func _breakdown(title: String, rows: Array) -> GridContainer:
	var mute := _mark.get_theme_color(&"font_color")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 4)
	for heading in [title, "V-D", "V/D", "K/D"]:
		grid.add_child(_label(heading, mute, 11))
	for r: Dictionary in rows:
		grid.add_child(_label(_name_of(r.value), _CREDIT.INK, 14))
		grid.add_child(_label("%d-%d" % [r.won, r.defeats], mute, 14))
		grid.add_child(_label(_ratio(r.win_ratio, r.counted), _ratio_colour(r.win_ratio, r.counted), 14))
		grid.add_child(_label(_ratio(r.kill_ratio, r.kills + r.deaths), _ratio_colour(r.kill_ratio, r.kills + r.deaths), 14))
	return grid


func _table(list: Array, mute: Color) -> GridContainer:
	var grid := _columns_grid()
	var latest := list.slice(-_MAX_ROWS)
	latest.reverse()
	for m: Dictionary in latest:
		_add_row(grid, [
			_label(_date(m.date), mute, 14),
			_label(_RESULT.get(m.result, ""), _colour(m.result), 14),
			_label(_mode(m), _CREDIT.INK, 14),
			_label("%s vs. %s" % [_name_of(m.side), _name_of(m.enemy)], mute, 14),
			_label(_name_of(m.style), mute, 14),
			_label(_clock(m.seconds), mute, 14),
			_label(_casualties(m), mute if m.kills == _HISTORY.NO_DATA else _CREDIT.INK, 14),
			_label(_why(m), mute, 14),
		])
	return grid


func _table_head(mute: Color) -> GridContainer:
	var grid := _columns_grid()
	_add_row(grid, _COLUMNS.keys().map(func(heading: String) -> Label: return _label(heading, mute, 11)))
	return grid


## La cabecera queda fija encima de la lista: toma de ella el ancho de cada columna, que depende de la letra y los textos.
func _align_heading(heading: GridContainer, table: GridContainer) -> void:
	for i in _COLUMNS.size() - 1:
		(heading.get_child(i) as Control).custom_minimum_size.x = (table.get_child(i) as Control).size.x


func _columns_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = _COLUMNS.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 8)
	return grid


func _add_row(grid: GridContainer, cells: Array) -> void:
	for i in cells.size():
		var cell: Label = cells[i]
		cell.custom_minimum_size.x = _COLUMNS.values()[i]
		if i == cells.size() - 1:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)


func _close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()


## Escape cierra la página sin que el menú del juego lo reciba.
func _input(event: InputEvent) -> void:
	if is_instance_valid(_sheet) and event.is_action_pressed(&"ui_cancel"):
		_close_sheet()
		get_viewport().set_input_as_handled()


# --- Textos ---

func _kind(m: Dictionary) -> String:
	return "%s · %s" % [_mode(m), "PvP" if m.online else "PvE"]


## "Conquista 400 · 2v2"
func _mode(m: Dictionary) -> String:
	var mode := "Frentes" if m.mode == "CAMPAIGN" else _name_of(m.mode)
	if m.rules.begins_with("CONQUEST"):
		mode = "Conquista" + m.rules.trim_prefix("CONQUEST")
	return mode if m.teams == "" else "%s · %s" % [mode, m.teams]


func _casualties(m: Dictionary) -> String:
	if m.kills == _HISTORY.NO_DATA:
		return "-"
	var score := "%d - %d" % [m.kills, m.deaths]
	return score if m.kills + m.deaths == 0 else "%s   %.2f" % [score, _HISTORY.ratio(m.kills, m.deaths)]


func _name_of(value: String) -> String:
	if _SIDES.has(value) or value == "" or value == "RTS" or value[0].is_valid_int():
		return _SIDES.get(value, value)
	return str(TranslationServer.translate(value)).to_lower().capitalize()


func _ratio(value: float, matches: int) -> String:
	return "%.2f" % value if matches > 0 else "-"


func _percent(value: int, matches: int) -> String:
	return "%d %%" % value if matches > 0 else "-"


func _streak(value: int) -> String:
	return "-" if value == 0 else str(absi(value))


func _streak_caption(value: int) -> String:
	return "RACHA" if value == 0 else "RACHA DE VICTORIAS" if value > 0 else "RACHA DE DERROTAS"


## "Racha: 3 victorias seguidas"
func _streak_text(value: int) -> String:
	var what := "victoria" if value > 0 else "derrota"
	return "Racha: 1 %s" % what if absi(value) == 1 else "Racha: %d %ss seguidas" % [absi(value), what]


func _ratio_colour(value: float, matches: int) -> Color:
	return _mark.get_theme_color(&"font_color") if matches == 0 else _GOOD if value >= 1.0 else _BAD


func _streak_colour(value: int) -> Color:
	return _GOOD if value > 0 else _BAD if value < 0 else _CREDIT.INK


func _why(m: Dictionary) -> String:
	return _WHY.get(m.result, {}).get(m.why, "")


func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]


## "2026-12-26 21:30" → "26/12/26 21:30"
func _date(stamp: String) -> String:
	return "%s/%s/%s %s" % [stamp.substr(8, 2), stamp.substr(5, 2), stamp.substr(2, 2), stamp.substr(11)]


func _colour(result: String) -> Color:
	return _GOOD if result == _HISTORY.WON else _BAD if _HISTORY.DEFEATS.has(result) else _CREDIT.LINK


# --- Piezas con el estilo del menú ---

func _tile(caption: String, value: String, colour: Color, px := 22) -> VBoxContainer:
	var tile := VBoxContainer.new()
	tile.add_theme_constant_override(&"separation", 0)
	tile.add_child(_label(value, colour, px))
	tile.add_child(_label(caption, _mark.get_theme_color(&"font_color"), 11))
	return tile


func _tab(text: String, online: bool) -> LinkButton:
	var b := _link(text, _show_tab.bind(online), _CREDIT.LINK if online == _online else _mark.get_theme_color(&"font_color"))
	b.underline = LinkButton.UNDERLINE_MODE_ALWAYS if online == _online else LinkButton.UNDERLINE_MODE_NEVER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _rule() -> ColorRect:
	return _STYLE.rule()


func _box(alpha: float, margin: float) -> StyleBoxFlat:
	return _STYLE.box(alpha, margin)


func _label(text: String, colour: Color, px: int) -> Label:
	return _STYLE.label(text, _mark.get_theme_font(&"font"), colour, px)


func _wrapped(text: String, colour: Color) -> Label:
	var l := _label(text, colour, 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _link(text: String, action: Callable, colour: Color = _CREDIT.LINK) -> LinkButton:
	return _STYLE.link(text, _mark.get_theme_font(&"font"), action, colour)
