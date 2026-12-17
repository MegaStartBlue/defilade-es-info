extends CanvasLayer
## Unit info panel. F2 turns it on or off; while on, it describes the production card under the mouse.

const TOGGLE_KEY := KEY_F2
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
const SAID_BY_THE_CARD := ["Equipo", "Pasajeros"]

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
var _rule: ColorRect
var _game_tip: Control = null
var _tip_age := 0.0
var _hover_age := 0.0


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
	set_process(false)
	print("[Ficha F2] Lista, ", _units.size(), " nombres")


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != TOGGLE_KEY:
		return
	_enabled = not _enabled
	_shown_label = ""
	_scanned = null
	_card = null
	_panel.visible = _enabled
	set_process(_enabled)
	if _enabled:
		_show_hint()
		_place_panel()


func _process(delta: float) -> void:
	_scan_age += delta
	var label := ""
	_card = _card_under_mouse()
	if _card != null:
		label = str(_card.get("label"))
	else:
		label = _find_hovered_unit()
	if label != _shown_label:
		_shown_label = label
		_tip_age = RESCAN_SECONDS
		_hover_age = 0.0
		if label == "":
			_show_hint()
		else:
			_show_unit(label)
	_tip_age += delta
	_hover_age += delta
	if _tip_age >= RESCAN_SECONDS:
		_tip_age = 0.0
		_game_tip = _find_game_tip()
	_show_only_what_the_game_lacks()
	_place_panel()


func _remember_card(node: Node) -> void:
	if node is Control and "label" in node and "_face" in node:
		_cards.append(node as Control)
		node.tree_exiting.connect(_forget_card.bind(node), CONNECT_ONE_SHOT)


func _forget_card(node: Node) -> void:
	_cards.erase(node)


func _card_under_mouse() -> Control:
	for card in _cards:
		if card.is_visible_in_tree() and Rect2(Vector2.ZERO, card.size).has_point(card.get_local_mouse_position()):
			return card
	return null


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
		if not node is Control:
			break
		_scanned_label = _only_unit_in(node)
		if _scanned_label != "":
			_scanned_card = node as Control
			_card = _scanned_card
			return _scanned_label
		node = node.get_parent()
	_log_unknown(hovered)
	return ""


## A container names many units at once, so a control counts only when it names exactly one.
func _only_unit_in(node: Node) -> String:
	var definition := _definition_of(node)
	if not definition.is_empty():
		for field: String in ["name", "unit_name", "id"]:
			var exact_name := str(definition.get(field, "")).to_upper().replace("_", " ")
			if _units.has(exact_name):
				return exact_name
		return str(definition.get("name", "")).to_upper()
	var found := ""
	for text in _texts_of(node):
		var unit_key := text.to_upper().replace("_", " ").strip_edges()
		if not _units.has(unit_key):
			continue
		if found != "" and _units[found]["name"] != _units[unit_key]["name"]:
			return ""
		found = unit_key
	return found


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


func _show_hint() -> void:
	_title.text = "INFORMACIÓN DE UNIDADES"
	_purpose.text = "Pon el ratón encima de una ficha."
	_advice.text = "F2 para cerrar."
	_advice.visible = true
	_price.visible = false
	_stats.visible = false
	_warning.visible = false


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


## Beside the card list and never over it or the game's tooltip; the hint waits at the top of the screen.
func _place_panel() -> void:
	_panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	if _card == null or not is_instance_valid(_card):
		_panel.position = Vector2((screen.x - _panel.size.x) * 0.5, MARGIN)
		return
	var card_area := _card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _card.size)
	var list := _card.get_parent() as Control
	var list_left := card_area.position.x
	if list != null:
		list_left = minf(list_left, (list.get_global_transform_with_canvas() * Vector2.ZERO).x)
	var spot := Vector2(list_left - MARGIN * 2.0 - _panel.size.x, card_area.position.y)
	if spot.x < 0.0:
		spot.x = card_area.end.x + MARGIN
	if _game_tip != null and is_instance_valid(_game_tip) and _game_tip.is_visible_in_tree():
		spot = _spot_beside(_area_of(_game_tip), screen)
	spot.x = clampf(spot.x, 0.0, maxf(0.0, screen.x - _panel.size.x))
	spot.y = clampf(spot.y, 0.0, maxf(0.0, screen.y - _panel.size.y))
	_panel.position = spot


## While the game's own tooltip shows the name, cost and purpose, keep only the figures and advice it does not give.
func _show_only_what_the_game_lacks() -> void:
	var beside_tip := _shown_label != "" and _game_tip != null and is_instance_valid(_game_tip) and _game_tip.is_visible_in_tree()
	_title.visible = not beside_tip
	_price.visible = not beside_tip and _price.text != ""
	_rule.visible = not beside_tip
	_purpose.visible = not beside_tip and _purpose.text != ""
	var has_own_info := _stats.visible or _advice.visible or _warning.visible
	_panel.visible = not beside_tip or has_own_info


## Since game version 0.1.249 the game shows its own tooltip beside the card list; stack this panel above it, or below or left when there is no room.
func _spot_beside(tip: Rect2, screen: Vector2) -> Vector2:
	var above := tip.position.y - MARGIN - _panel.size.y
	if above >= 0.0:
		return Vector2(tip.position.x, above)
	var below := tip.end.y + MARGIN
	if below + _panel.size.y <= screen.y:
		return Vector2(tip.position.x, below)
	return Vector2(tip.position.x - MARGIN - _panel.size.x, tip.position.y)


## The game's tooltip: the largest visible box with text left of the card list, near the card. null when there is none.
func _find_game_tip() -> Control:
	if _card == null or not is_instance_valid(_card):
		return null
	var card_area := _card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _card.size)
	var popup := _tooltip_window()
	if popup != null:
		return popup
	var best: Control = null
	var best_area := 0.0
	var pending: Array[Node] = [get_tree().root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node == _panel or node is Node3D or (node is Window and node != get_tree().root):
			continue
		var box := node as Control
		if box != null:
			if not box.is_visible_in_tree():
				continue
			var area := box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size)
			var tip_sized := area.size.x >= 150.0 and area.size.x <= 700.0 and area.size.y >= 40.0 and area.size.y <= 600.0
			var beside := area.end.x <= card_area.position.x + 4.0 and area.end.x >= card_area.position.x - 400.0
			var level := area.position.y <= card_area.end.y + 40.0 and area.end.y >= card_area.position.y - 40.0
			if tip_sized and beside and level and area.get_area() > best_area and _has_text(box):
				best = box
				best_area = area.get_area()
		for child in node.get_children():
			pending.append(child)
	if best == null and _hover_age > 1.5:
		_describe_surroundings(card_area)
	return best


## A visible popup of the root window, internal ones included: Godot shows tooltips in one.
func _tooltip_window() -> Control:
	for window in get_tree().root.get_children(true):
		var popup := window as Popup
		if popup == null or not popup.visible or popup.get_child_count(true) == 0:
			continue
		var content := popup.get_child(0, true) as Control
		if content != null:
			_note_tip(popup, content)
			return content
	return null


## Where the tip lies in this panel's coordinates.
func _area_of(tip: Control) -> Rect2:
	var popup := tip.get_parent() as Window
	if popup != null:
		return get_viewport().get_final_transform().affine_inverse() * Rect2(Vector2(popup.position), Vector2(popup.size))
	return tip.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, tip.size)


var _noted: Dictionary = {}

## Saved at once to the mod's own file, because the game writes its log only now and then.
func _note(line: String) -> void:
	if _noted.has(line) or _noted.size() > 60:
		return
	_noted[line] = true
	var path := "user://defilade_zh/ficha_registro.txt"
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()


func _note_tip(popup: Window, content: Control) -> void:
	_note("ventana %s %s pos %s tam %s escala %s contenido %s" % [popup.get_class(), popup.name, popup.position, popup.size, get_viewport().get_final_transform(), content.get_class()])


func _has_text(node: Node) -> bool:
	for child in node.get_children():
		var box := child as Control
		if box != null and box.is_visible_in_tree() and _text_of(box) != "":
			return true
		if _has_text(child):
			return true
	return false


func _text_of(box: Control) -> String:
	if box is Label:
		return (box as Label).text.strip_edges()
	if box is RichTextLabel:
		return (box as RichTextLabel).get_parsed_text().strip_edges()
	if box is Button:
		return (box as Button).text.strip_edges()
	return ""


var _described_once := false

## Writes once to the log what lies left of the hovered card, so the tooltip can be told apart if it is not found.
func _describe_surroundings(card_area: Rect2) -> void:
	if _described_once:
		return
	_described_once = true
	_note("sin ayuda junto a %s %s" % [_shown_label, card_area])
	var pending: Array[Node] = [get_tree().root]
	var listed := 0
	while not pending.is_empty() and listed < 40:
		var node: Node = pending.pop_back()
		if node == _panel or node is Node3D:
			continue
		var box := node as Control
		if box != null:
			if not box.is_visible_in_tree():
				continue
			var area := box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size)
			if area.end.x <= card_area.position.x + 4.0 and area.end.x >= card_area.position.x - 600.0 and area.size.x >= 100.0 and area.size.y >= 30.0:
				var script: Variant = box.get_script()
				_note("cerca %s %s < %s | %s | %s | texto %s" % [box.get_class(), box.name, box.get_parent().name, area, script.resource_path if script != null else "", _has_text(box)])
				listed += 1
		for child in node.get_children():
			pending.append(child)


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
	_rule = rule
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
