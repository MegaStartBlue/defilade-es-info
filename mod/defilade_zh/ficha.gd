extends CanvasLayer
## Unit info panel. Its key, F2 unless the player changes it, turns it on or off; while on, it describes the production card under the mouse.

const _KEYS := preload("mod_keys.gd")
const BATTLE_INTERFACE := ^"Main/Command"
const PANEL_WIDTH := 250.0
const MARGIN := 14.0
const MAX_PARENTS := 5
const RESCAN_SECONDS := 0.25
const GAME_FONT := "res://Assets/UI/fonts/Inter.woff2"
const WEIGHT_AXIS := 2003265652
const INK := Color(0.93, 0.92, 0.89)
const SOFT := Color(0.72, 0.71, 0.68)
const ALERT := Color(0.93, 0.6, 0.42)

## Who rides in a squad, by the game's own class ids: one, several.
const CLASS_NAMES := {
	"RIFLEMAN": ["fusilero", "fusileros"], "ROCKET": ["lanzacohetes", "lanzacohetes"], "MEDIC": ["médico", "médicos"],
	"LMG": ["ametrallador", "ametralladores"], "GUNNER": ["ametrallador", "ametralladores"],
	"SUPPORT": ["ayudante con munición", "ayudantes con munición"], "MARKSMAN": ["tirador", "tiradores"],
	"DRONE": ["operador de dron", "operadores de dron"], "ENGINEER": ["ingeniero", "ingenieros"],
	"MANPADS": ["tirador antiaéreo", "tiradores antiaéreos"], "MORTAR": ["artillero de mortero", "artilleros de mortero"],
	"MORTAR_AMMO": ["cargador", "cargadores"], "SNIPER": ["francotirador", "francotiradores"],
	"SPOTTER": ["observador", "observadores"], "ATGM": ["tirador de misiles", "tiradores de misiles"], "ATGM_AMMO": ["cargador", "cargadores"],
}
## Full bar of each figure: the best unit seen of its kind.
const BEST_SIGHT := 1100.0
const BEST_AMMO_SECONDS := 900.0
const BEST_FOOT_SPEED := 1.4
const BEST_VEHICLE_SPEED := 6.2
const BEST_DIG := 8.0
const RIFLE_DIG := 1.0
## The unit list draws an icon per unit without its name: these are the squads by icon and the vehicle the game calls otherwise.
const SQUAD_OF_ICON := {
	"rifles": "RIFLE SQUAD", "mg": "MG TEAM", "at": "AT TEAM", "recon": "RECON TEAM", "sappers": "ENGINEERS",
	"manpads": "MANPADS TEAM", "mortar": "MORTAR SECTION", "snipers": "SNIPER PAIR", "atgm": "ATGM TEAM", "support": "SUPPORT SQUAD",
}
const OTHER_VEHICLE_NAMES := {"TRUCK": "SUPPLY LORRY"}
const SAID_BY_THE_CARD := ["Equipo", "Pasajeros"]
## The panel's own log: the game writes its log only now and then, this file at once. Rewritten at every game start.
const LOG_PATH := "user://defilade_zh/ficha_registro.txt"
const LOG_MAX_LINES := 3000

var _units: Dictionary = {}
var _accent_font: FontFile
var _cards: Array[Control] = []
var _enabled := false
var _shown_label := ""
var _logged: Dictionary = {}
var _card: Control = null
var _scanned: Control = null
var _scanned_label := ""
var _scanned_card: Control = null
var _scan_age := 0.0
var _panel: PanelContainer
var _title: Label
var _price: Label
var _stats: GridContainer
var _purpose: Label
var _advice: Label
var _warning: Label
var _log: FileAccess
var _log_lines := 0
var _logged_place := ""
var _noted_blocks := {}


func setup(base_dir: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(base_dir.path_join("fichas_es.json")))
	if parsed is Dictionary:
		_units = parsed
	var font_bytes := FileAccess.get_file_as_bytes(base_dir.path_join("fonts/Inter[opsz,wght].ttf"))
	if not font_bytes.is_empty():
		_accent_font = FontFile.new()
		_accent_font.data = font_bytes
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_panel()
	get_tree().node_added.connect(_remember_card)
	for node in get_tree().root.find_children("*", "Control", true, false):  # switched on in the middle of a battle
		_remember_card(node)
	set_process(false)
	print("[Ficha F2] Lista, ", _units.size(), " nombres")
	_log = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	_write_log("lista, %d nombres" % _units.size())


func _input(event: InputEvent) -> void:
	if not _KEYS.pressed(event, _KEYS.UNIT_INFO, get_tree()):
		return
	if not _enabled and not _in_battle():
		_write_log("F2 ignorado: fuera de la partida")
		return
	_set_enabled(not _enabled)


func _set_enabled(on: bool) -> void:
	_enabled = on
	_write_log("F2 %s" % ("activado" if _enabled else "desactivado"))
	_shown_label = ""
	_scanned = null
	_card = null
	_panel.visible = _enabled
	set_process(_enabled)
	if _enabled:
		_show_hint()
		_place_panel()


## The menus have neither the battle interface nor a single unit card; every battle has at least one of them.
func _in_battle() -> bool:
	return not _cards.is_empty() or get_tree().root.has_node(BATTLE_INTERFACE)


func _process(delta: float) -> void:
	if not _in_battle():
		_set_enabled(false)
		return
	_scan_age += delta
	var label := ""
	_card = _card_under_mouse()
	if _card != null:
		label = str(_card.get("label"))
	else:
		label = _find_hovered_unit()
	if label != _shown_label:
		_shown_label = label
		if label == "":
			_show_hint()
		else:
			_show_unit(label)
	_show_only_what_the_game_lacks()
	_place_panel()


func _remember_card(node: Node) -> void:
	if node is Control and "label" in node and "_face" in node:
		_cards.append(node as Control)
		node.tree_exiting.connect(_forget_card.bind(node), CONNECT_ONE_SHOT)


func _forget_card(node: Node) -> void:
	_cards.erase(node)


func _card_under_mouse() -> Control:
	var hovered := get_viewport().gui_get_hovered_control()
	for card in _cards:
		if not card.is_visible_in_tree() or not Rect2(Vector2.ZERO, card.size).has_point(card.get_local_mouse_position()):
			continue
		if hovered != null and hovered != card and not card.is_ancestor_of(hovered) and not hovered.is_ancestor_of(card):
			continue
		if _clipped_away(card) or not _card_sized(card):
			continue
		return card
	return null


## The army list has an invisible block the size of the whole list that carries a unit name too. Real cards are at most about 90 x 75.
const MAX_CARD_SIZE := Vector2(160.0, 140.0)

func _card_sized(card: Control) -> bool:
	var size := card.get_global_transform_with_canvas().get_scale() * card.size
	return size.x <= MAX_CARD_SIZE.x and size.y <= MAX_CARD_SIZE.y


## Wider and taller than any card: a list or a panel, never one unit. A row of a list can be wide, but it is not tall too.
func _bigger_than_a_card(node: Control) -> bool:
	var size := node.get_global_transform_with_canvas().get_scale() * node.size
	return size.x > MAX_CARD_SIZE.x and size.y > MAX_CARD_SIZE.y


func _note_block(node: Control) -> void:
	var path := str(node.get_path())
	if _noted_blocks.has(path):
		return
	_noted_blocks[path] = true
	_write_log("bloque ignorado: %s (%s) %s" % [path.right(120), node.get_class(), Vector2i(node.size)])


## A card scrolled out of its list is still "visible" to Godot; the mouse must also be inside every clipping parent.
func _clipped_away(card: Control) -> bool:
	var node: Node = card.get_parent()
	while node != null:
		var box := node as Control
		if box != null and box.clip_contents and not Rect2(Vector2.ZERO, box.size).has_point(box.get_local_mouse_position()):
			return true
		node = node.get_parent()
	return false


## Other panels use cards of another kind: look for the one unit named by the control under the mouse.
func _find_hovered_unit() -> String:
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered == null:
		_scanned = null
		return ""
	if hovered == _scanned and _scan_age < RESCAN_SECONDS:
		if is_instance_valid(_scanned_card):
			_card = _scanned_card
		return _scanned_label
	_scanned = hovered
	_scan_age = 0.0
	_scanned_label = ""
	_scanned_card = null
	var node: Node = hovered
	for _step in MAX_PARENTS:
		if not node is Control or _holds_cards(node):
			break
		if _bigger_than_a_card(node as Control):
			_note_block(node as Control)
			break
		_scanned_label = _only_unit_in(node)
		if _scanned_label != "":
			_scanned_card = node as Control
			_card = _scanned_card
			return _scanned_label
		node = node.get_parent()
	_log_unknown(hovered)
	return ""


## A block that holds cards is a list, even when its title names one unit (the army group "2 APC"); empty space in it shows nothing.
func _holds_cards(node: Node) -> bool:
	for card in _cards:
		if node == card or node.is_ancestor_of(card):
			return node != card
	return false


## A container names many units at once, so a control counts only when it names exactly one.
func _only_unit_in(node: Node) -> String:
	var definition := _definition_of(node)
	if not definition.is_empty():
		for field: String in ["name", "unit_name", "id"]:
			var exact_name := str(definition.get(field, "")).to_upper().replace("_", " ")
			if _units.has(exact_name):
				return exact_name
		return str(definition.get("name", "")).to_upper()
	var plate: Variant = node.get("e")
	var listed := unit_on_plate(plate, _units) if plate is Dictionary else ""
	if listed != "":
		return listed
	var found := ""
	for text in _texts_of(node):
		var unit_key := text.to_upper().replace("_", " ").strip_edges()
		if not _units.has(unit_key):
			continue
		if found != "" and _units[found]["name"] != _units[unit_key]["name"]:
			return ""
		found = unit_key
	return found


## The unit behind an icon of the player's own unit list; empty for any other, so nothing is told about the enemy.
static func unit_on_plate(plate: Dictionary, units: Dictionary) -> String:
	if plate.get("mine") != true:
		return ""
	var hull: Variant = plate.get("hull")
	if is_instance_valid(hull) and hull is Node:
		return _vehicle_named(str(hull.name), units)
	return SQUAD_OF_ICON.get(str(plate.get("fig", "")), "")


## The game names a vehicle by side, label and a running number stuck to it ("BLUE_BMP-39" is a BMP-3): the longest label that leaves only digits.
static func _vehicle_named(node_name: String, units: Dictionary) -> String:
	var label := node_name.substr(node_name.find("_") + 1).to_upper()
	for length in range(label.length() - 1, 0, -1):
		if not label.substr(length).is_valid_int():
			break
		var candidate := label.left(length)
		candidate = OTHER_VEHICLE_NAMES.get(candidate, candidate)
		if units.has(candidate):
			return candidate
	return ""


func _definition_of(node: Node) -> Dictionary:
	if node != null and "d" in node and "drawer" in node:
		var definition: Variant = node.get("d")
		if definition is Dictionary:
			return definition
	return {}


func _texts_of(node: Node) -> PackedStringArray:
	var texts := PackedStringArray()
	for property in node.get_property_list():
		var is_script_field := (int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0
		if is_script_field or property["name"] == "text" or property["name"] == "tooltip_text":
			_collect(node.get(property["name"]), texts, 0)
	for meta_name in node.get_meta_list():
		_collect(node.get_meta(meta_name), texts, 0)
	for signal_name in ["draw", "gui_input", "pressed", "mouse_entered"]:
		if not node.has_signal(signal_name):
			continue
		for link in node.get_signal_connection_list(signal_name):
			_collect((link["callable"] as Callable).get_bound_arguments(), texts, 0)
	for child in node.get_children():
		if child is Label or child is Button:
			texts.append(str(child.get("text")))
	return texts


func _collect(value: Variant, texts: PackedStringArray, depth: int) -> void:
	if value is String or value is StringName:
		texts.append(str(value))
	elif depth < 2 and value is Array:
		for item in value:
			_collect(item, texts, depth + 1)
	elif depth < 2 and value is Dictionary:
		for item in (value as Dictionary).values():
			_collect(item, texts, depth + 1)


## Written once per kind of control, so the next version can learn to read it.
func _log_unknown(hovered: Control) -> void:
	var node: Node = hovered
	for _step in MAX_PARENTS:
		if not node is Control:
			return
		var parent := node.get_parent()
		var kind := "%s < %s" % [node.get_class(), str(parent.name) if parent != null else ""]
		if not _logged.has(kind):
			_logged[kind] = true
			var fields := PackedStringArray()
			for property in node.get_property_list():
				if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
					fields.append("%s=%s" % [property["name"], str(node.get(property["name"])).left(160)])
			var links := PackedStringArray()
			for signal_name in ["draw", "gui_input", "pressed", "mouse_entered"]:
				if node.has_signal(signal_name):
					for link in node.get_signal_connection_list(signal_name):
						var target: Callable = link["callable"]
						links.append("%s:%s%s" % [signal_name, target.get_method(), str(target.get_bound_arguments()).left(160)])
			print("[Ficha F2] Sin reconocer: ", kind, " | ", node.name, " | metas ", node.get_meta_list(), " | ", ", ".join(links), " | ", ", ".join(fields).left(4000))
		node = parent


## With nothing pointed at, the panel is a short reminder of what beats what. Taken from the unit sheets in fichas_es.json.
const BEATS := [
	["Blindados", "ATGM, anticarro, tanque, dron kamikaze"],
	["Aviación", "MANPADS, antiaéreo"],
	["Atrincherados", "morteros, napalm, TOS-1A"],
	["Infantería", "ametralladora, artillería"],
	["Drones", "red de camuflaje, ametralladoras"],
]

func _show_hint() -> void:
	_title.text = "QUÉ GANA A QUÉ"
	_purpose.text = "Pon el ratón sobre una ficha para ver más."
	_advice.text = "%s para cerrar." % _KEYS.label(_KEYS.UNIT_INFO)
	_fill_beats()
	_purpose.visible = true
	_advice.visible = true
	_price.text = ""
	_price.visible = false
	_warning.visible = false


func _fill_beats() -> void:
	for cell in _stats.get_children():
		_stats.remove_child(cell)
		cell.queue_free()
	for row: Array in BEATS:
		_add_stat(row[0], row[1])
	_stats.visible = true



func _show_unit(label: String) -> void:
	var unit: Variant = _units.get(label.to_upper())
	if unit is Dictionary:
		_title.text = str(unit.get("name", label)).to_upper()
		_purpose.text = str(unit.get("use", ""))
		_advice.text = str(unit.get("how", ""))
		_warning.text = str(unit.get("avoid", ""))
	else:
		_title.text = label
		_purpose.text = "Todavía no tengo información de esta ficha."
		_advice.text = ""
		_warning.text = ""
		print("[Ficha F2] Sin datos: ", label)
	_advice.visible = _advice.text != ""
	_warning.visible = _warning.text != ""
	_price.text = _price_of(_card)
	_price.visible = _price.text != ""
	_fill_stats(unit if unit is Dictionary else {}, _definition_of(_card))


func _fill_stats(unit: Dictionary, definition: Dictionary) -> void:
	for cell in _stats.get_children():
		_stats.remove_child(cell)
		cell.queue_free()
	_add_live_stats(definition)
	var rows: Variant = unit.get("stats", [])
	if rows is Array:
		for row: Variant in rows:
			if definition.is_empty() or not SAID_BY_THE_CARD.has(str(row[0])):
				_add_stat(str(row[0]), str(row[1]))
	_stats.visible = _stats.get_child_count() > 0


## Read from the card itself, so they follow the faction and the game version.
func _add_live_stats(definition: Dictionary) -> void:
	if definition.is_empty():
		return
	var crew := _crew_text(definition.get("men", []))
	if crew != "":
		_add_stat("Equipo", crew)
	if _number(definition, "seats") > 0.0:
		_add_stat("Plazas", "%d" % int(_number(definition, "seats")))
	if definition.get("thermal", false) is bool and definition.get("thermal", false):
		_add_stat("V. térmica", "Sí")
	_add_bar("Visión", _number(definition, "sight") / BEST_SIGHT)
	var group := str(definition.get("group", ""))
	if group == "FOOT":
		_add_bar("Velocidad", _number(definition, "speed") / BEST_FOOT_SPEED)
	else:
		_add_bar("Velocidad", _number(definition, "speed") / BEST_VEHICLE_SPEED)
	_add_bar("Munición", _number(definition, "ammo_seconds") / BEST_AMMO_SECONDS)
	if _number(definition, "dig") > RIFLE_DIG:
		_add_bar("Cavar", _number(definition, "dig") / BEST_DIG)


func _number(definition: Dictionary, field: String) -> float:
	var value: Variant = definition.get(field, 0.0)
	return float(value) if value is float or value is int else 0.0


func _crew_text(men: Variant) -> String:
	if not men is Array:
		return ""
	var counts := {}
	for man: Variant in men:
		counts[str(man)] = int(counts.get(str(man), 0)) + 1
	var parts := PackedStringArray()
	for role: String in counts:
		if not CLASS_NAMES.has(role):
			continue
		var amount: int = counts[role]
		parts.append("%d %s" % [amount, CLASS_NAMES[role][0 if amount == 1 else 1]])
	return ", ".join(parts)


func _add_bar(stat_name: String, share: float) -> void:
	if share <= 0.0:
		return
	var name_cell := _make_label(10, 450, 0, SOFT)
	name_cell.custom_minimum_size = Vector2(76.0, 0.0)
	name_cell.text = stat_name
	var full_width := PANEL_WIDTH - 84.0
	var track := ColorRect.new()
	track.color = Color(1.0, 1.0, 1.0, 0.14)
	track.custom_minimum_size = Vector2(full_width, 5.0)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = INK
	fill.size = Vector2(full_width * clampf(share, 0.0, 1.0), 5.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	_stats.add_child(name_cell)
	_stats.add_child(track)


func _add_stat(stat_name: String, value: String) -> void:
	var name_cell := _make_label(10, 450, 0, SOFT)
	name_cell.custom_minimum_size = Vector2(76.0, 0.0)
	name_cell.text = stat_name
	var value_cell := _make_label(10, 600, 0, INK)
	value_cell.custom_minimum_size = Vector2(PANEL_WIDTH - 84.0, 0.0)
	value_cell.text = value
	_stats.add_child(name_cell)
	_stats.add_child(value_cell)


func _price_of(card: Control) -> String:
	if card == null or not "cost" in card or not "men" in card:
		return ""
	var parts := PackedStringArray()
	var cost: Variant = card.get("cost")
	var men: Variant = card.get("men")
	if (cost is int or cost is float) and cost > 0:
		parts.append("Coste %d" % int(cost))
	if (men is int or men is float) and men > 0:
		parts.append("%d hombres" % int(men))
	return "  ·  ".join(parts)


## Beside the game's tooltip and never over it or the card list; the hint waits at the left edge, clear of the game's top bar.
func _place_panel() -> void:
	_panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	if _card == null or not is_instance_valid(_card) or _beside_game_tip():
		_panel.position = Vector2(MARGIN, (screen.y - _panel.size.y) * 0.4)
		if _card != null and is_instance_valid(_card):
			_log_place(_card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _card.size))
		return
	var card_area := _card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _card.size)
	var list_left := _list_left(card_area, screen)
	var spot := Vector2(list_left - MARGIN * 2.0 - _panel.size.x, card_area.position.y)
	if spot.x < 0.0:
		spot.x = card_area.end.x + MARGIN
	spot.x = clampf(spot.x, 0.0, maxf(0.0, screen.x - _panel.size.x))
	spot.y = clampf(spot.y, 0.0, maxf(0.0, screen.y - _panel.size.y))
	_panel.position = spot
	_log_place(card_area)


func _write_log(line: String) -> void:
	if _log == null or _log_lines >= LOG_MAX_LINES:
		return
	_log_lines += 1
	_log.store_line("%s  %s" % [Time.get_time_string_from_system(), line])
	_log.flush()


## One line each time the panel shows another card: which card, how, and where, to check the layout without a screenshot.
func _log_place(card_area: Rect2) -> void:
	var mode := "corto" if not _title.visible else "completo"
	if not _panel.visible:
		mode = "oculto"
	var line := "%s | %s | lista %s | tarjeta %s | panel %s | pantalla %s" % [_shown_label, mode, "construccion" if _game_paints_tooltip(_card) else "ejercito", Rect2i(card_area), Rect2i(_panel.get_rect()), Vector2i(get_viewport().get_visible_rect().size)]
	# The game swaps a card's label between English and Spanish, so the card itself and its place decide whether this is news.
	var place := "%d %s %s %s" % [_card.get_instance_id(), mode, Rect2i(card_area), Rect2i(_panel.get_rect())]
	if place != _logged_place:
		_logged_place = place
		_write_log(line)


## Left edge of the column that holds the card: the leftmost ancestor that surrounds the card and is still a side column. Ancestors that span the whole screen, or have no size, do not count.
func _list_left(card_area: Rect2, screen: Vector2) -> float:
	var left := card_area.position.x
	var node: Node = _card.get_parent()
	for _step in MAX_PARENTS:
		var box := node as Control
		if box == null:
			break
		var area := box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size)
		var surrounds_card := area.position.x <= card_area.position.x and area.end.x >= card_area.end.x
		if surrounds_card and area.size.x < screen.x * 0.5:
			left = minf(left, area.position.x)
		node = box.get_parent()
	return left


## The game's build-menu tooltip already gives the cost and purpose: there the panel keeps only the figures and the advice,
## in a fixed place at the left of the screen, away from the tooltip the game moves around.
func _show_only_what_the_game_lacks() -> void:
	var in_game_tip := _beside_game_tip()
	var adds_something := _stats.visible or _advice.text != "" or _warning.text != ""
	# Over a menu or the HUD with nothing to say (the pause menu, say), the panel gets out of the way.
	var over_other_ui := _shown_label == "" and get_viewport().gui_get_hovered_control() != null
	_panel.visible = not over_other_ui and (not in_game_tip or adds_something)
	_purpose.visible = not in_game_tip and _purpose.text != ""
	_price.visible = not in_game_tip and _price.text != ""


func _beside_game_tip() -> bool:
	return _shown_label != "" and _card != null and is_instance_valid(_card) and _game_paints_tooltip(_card)


## Since game version 0.1.249 the build menu (ProductionCards) has the game's own tooltip. It is painted and the game moves and rebuilds it, so the panel
## stays hidden there: neither beside it nor inside it could be made reliable. FRONTLINES and DEFEND army cards (CampaignBasePanel) have none.
const TIP_LIST_PREFIX := "Production"

func _game_paints_tooltip(card: Control) -> bool:
	var node: Node = card.get_parent()
	for _step in MAX_PARENTS:
		if node == null:
			return false
		if String(node.name).begins_with(TIP_LIST_PREFIX):
			return true
		node = node.get_parent()
	return false


func _build_panel() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.11, 0.11, 0.9)
	style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(12.0)
	_panel = PanelContainer.new()
	_panel.name = "FichaUnidad"
	_panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", style)
	_panel.visible = false
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	_title = _make_label(12, 600, 1, INK)
	_price = _make_label(10, 500, 0, SOFT)
	_purpose = _make_label(11, 550, 0, INK)
	_advice = _make_label(11, 420, 0, SOFT)
	_warning = _make_label(11, 420, 0, ALERT)
	var rule := ColorRect.new()
	rule.color = Color(1.0, 1.0, 1.0, 0.16)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats = GridContainer.new()
	_stats.columns = 2
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_theme_constant_override("h_separation", 8)
	_stats.add_theme_constant_override("v_separation", 2)
	for line: Control in [_title, _price, rule, _stats, _purpose, _advice, _warning]:
		column.add_child(line)
	_panel.add_child(column)
	add_child(_panel)


func _make_label(font_size: int, weight: int, letter_gap: int, color: Color) -> Label:
	var line := Label.new()
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	line.add_theme_font_override("font", _interface_font(weight, letter_gap))
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_color", color)
	return line


## The game's own typeface; its file lacks accented letters, so the bundled copy fills those in.
func _interface_font(weight: int, letter_gap: int) -> Font:
	var base: Font = null
	if ResourceLoader.exists(GAME_FONT):
		base = load(GAME_FONT) as Font
	if base == null:
		base = _accent_font if _accent_font != null else ThemeDB.fallback_font
	var face := FontVariation.new()
	face.base_font = base
	face.variation_opentype = {WEIGHT_AXIS: weight}
	face.spacing_glyph = letter_gap
	if _accent_font != null:
		var accents := FontVariation.new()
		accents.base_font = _accent_font
		accents.variation_opentype = {WEIGHT_AXIS: weight}
		accents.spacing_glyph = letter_gap
		var spare: Array[Font] = [accents]
		face.fallbacks = spare
	return face
