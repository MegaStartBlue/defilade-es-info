extends CanvasLayer
## The mod's own menu: a switch for every module, and its keys. Opens from the main menu's footer or with its key.

const _MODULES := preload("modules.gd")
const _KEYS := preload("mod_keys.gd")
const _STYLE := preload("mod_style.gd")
const _REPORT := preload("problem_report.gd")
const _CREDIT := preload("credit.gd")
const _WARN := Color(0.93, 0.6, 0.42)
const _GOOD := Color(0.55, 0.82, 0.55)
const _COLUMN := 500.0
const _REPORT_WIDTH := 640.0
const _KEY_ROWS := [
	[_KEYS.MENU, "Abrir este menú"], [_KEYS.UNIT_INFO, "Ficha de la unidad"],
	[_KEYS.CAMERA_MODE, "Cámara libre o normal"], [_KEYS.CAMERA_RESET, "Volver a la cámara original"],
]

var _modules: Node
var _font: Font
var _face: ColorRect
var _body: VBoxContainer
var _column: VBoxContainer  # where the next rows go
var _waiting := ""  # the key being chosen
var _message := ""
var _reporting := false
var _look_of := ""  # the module whose look is being chosen
var _footer: LinkButton


func _init(modules: Node) -> void:
	_modules = modules
	name = "DefiladeEsModMenu"
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	get_tree().node_added.connect(_watch)


func _watch(n: Node) -> void:
	if n is CanvasLayer and n.get_script() != null and (n.get_script() as Script).get_global_name() == &"TesterMenu":
		n.ready.connect(_add_footer_link.bind(n), CONNECT_ONE_SHOT)


func _add_footer_link(menu: Node) -> void:
	var mark := menu.get("_mark") as Label
	var credit := mark.get_node_or_null(^"DefiladeZhCredit") if mark != null else null
	if credit == null:
		return
	_footer = _STYLE.link("", mark.get_theme_font(&"font"), open)
	_footer.add_theme_font_size_override(&"font_size", mark.get_theme_font_size(&"font_size"))
	credit.add_child(_footer)
	_name_footer()


func _name_footer() -> void:
	if is_instance_valid(_footer):
		_footer.text = "Menú del mod (%s)" % _KEYS.label(_KEYS.MENU)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if not is_instance_valid(_face):
		if _KEYS.pressed(event, _KEYS.MENU, get_tree()):
			open()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()  # nothing typed here is an order for the battle behind
	if key.echo:
		return
	if _waiting != "":
		_choose(key.keycode)
	elif key.keycode == KEY_ESCAPE or key.keycode == _KEYS.code(_KEYS.MENU):
		close()


func open() -> void:
	if is_instance_valid(_face):
		return
	# Nodes later in the tree hear the keyboard first: from here Escape would reach the game before this menu.
	reparent(get_tree().root)
	_font = _STYLE.font()
	_waiting = ""
	_message = ""
	_reporting = false
	_look_of = ""
	_face = ColorRect.new()
	_face.color = Color(0, 0, 0, 0.6)
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _STYLE.box(0.97, 28))
	centre.add_child(panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 12)
	panel.add_child(_body)
	add_child(_face)
	_fill()


func close() -> void:
	if is_instance_valid(_face):
		_face.queue_free()
		_face = null
		reparent.call_deferred(_modules)


func _fill() -> void:
	for old in _body.get_children():
		_body.remove_child(old)
		old.queue_free()
	_column = _body
	if _reporting:
		_fill_report()
		return
	if _look_of != "":
		_fill_look(_MODULES.module(_look_of))
		return
	var head := _row(_STYLE.label("MENÚ DEL MOD", _font, _CREDIT.INK, 22))
	head.add_child(_STYLE.link("Cerrar", _font, close, _STYLE.MUTE))
	_body.add_child(_STYLE.rule())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 48)
	_body.add_child(columns)
	_start_column(columns, "MÓDULOS")
	for module: Dictionary in _MODULES.LIST:
		var on: bool = _MODULES.is_on(module.id)
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", 0)
		words.add_child(_STYLE.label(module.name, _font, _CREDIT.INK, 15))
		words.add_child(_STYLE.label(module.say, _font, _STYLE.MUTE, 12))
		_row(words).add_child(_button("ACTIVADO" if on else "DESACTIVADO", _switch.bind(module, not on), _GOOD if on else _WARN))
		if on:
			for option: Dictionary in module.get("settings", []):
				_setting_row(module.id, option)
			if module.has("look"):
				_inset_row(module.look_name).add_child(_button("PERSONALIZAR", _show_look.bind(module.id), _CREDIT.LINK))
	_start_column(columns, "TECLAS")
	for key_row: Array in _KEY_ROWS:
		var id: String = key_row[0]
		var clash: String = _KEYS.game_command(_KEYS.code(id))
		var text: String = key_row[1] if clash == "" else "%s  ·  también es: %s" % [key_row[1], clash]
		var shown: String = "Pulsa una tecla" if _waiting == id else _KEYS.label(id)
		_row(_STYLE.label(text, _font, _CREDIT.INK if clash == "" else _WARN, 14)).add_child(_button(shown, _wait_for.bind(id), _CREDIT.LINK))
	_fixed_row("Cámara libre: girar", _KEYS.camera_turn_keys())
	_fixed_row("Cámara libre: girar e inclinar", _KEYS.CAMERA_DRAG)
	_row(_STYLE.label(_message, _font, _WARN, 12)).add_child(_STYLE.link("Teclas de fábrica", _font, _usual_keys, _STYLE.MUTE))
	_body.add_child(_STYLE.rule())
	_body.add_child(_STYLE.label("Aquí solo está lo que añade el mod. Los ajustes y las teclas del juego siguen en sus Opciones.", _font, _STYLE.MUTE, 12))
	_column = _body
	var failed: bool = _modules.has_problems()
	var note := "El mod ha detectado un fallo en esta sesión." if failed else "¿Algo del mod no funciona bien?"
	_row(_STYLE.label(note, _font, _WARN if failed else _STYLE.MUTE, 12)).add_child(_button("INFORMAR DE UN FALLO", _show_report.bind(true), _WARN if failed else _CREDIT.LINK))


## Every choice is seen at once in the sample, drawn by the module itself.
func _fill_look(module: Dictionary) -> void:
	_row(_STYLE.label("%s: %s" % [module.name, module.look_name.to_lower()], _font, _CREDIT.INK, 22)).add_child(_STYLE.link("Volver", _font, _show_look.bind(""), _STYLE.MUTE))
	_body.add_child(_STYLE.rule())
	var samples := HBoxContainer.new()
	samples.add_theme_constant_override(&"separation", 18)
	for sample: Array in _modules.sample(module.id):
		var words := VBoxContainer.new()
		words.add_child(sample[0])
		words.add_child(_STYLE.label(sample[1], _font, _STYLE.MUTE, 12))
		samples.add_child(words)
	_body.add_child(samples)
	for option: Dictionary in module.look:
		if option.has("colours"):
			_colour_row(module.id, option)
		else:
			_setting_row(module.id, option)
	_body.add_child(_STYLE.rule())
	_row(_STYLE.label("Vuelve al diseño y a los colores de siempre.", _font, _STYLE.MUTE, 12)).add_child(_button("POR DEFECTO", _usual_look.bind(module.id), _CREDIT.LINK))


func _show_look(id: String) -> void:
	_look_of = id
	_waiting = ""
	_message = ""
	_fill()


func _usual_look(id: String) -> void:
	_MODULES.usual_look(id)
	_fill()


## The player reads the report before deciding what to do with it.
func _fill_report() -> void:
	var report: String = _modules.report()
	_row(_STYLE.label("INFORMAR DE UN FALLO", _font, _CREDIT.INK, 22)).add_child(_STYLE.link("Volver", _font, _show_report.bind(false), _STYLE.MUTE))
	_body.add_child(_STYLE.rule())
	_body.add_child(_STYLE.label("Esto es lo que contiene el informe. No se envía nada por sí solo.", _font, _STYLE.MUTE, 12))
	var words := _STYLE.label(report, _font, _CREDIT.INK, 13)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = _REPORT_WIDTH
	_body.add_child(words)
	_body.add_child(_STYLE.rule())
	_row(_STYLE.label("Para pegarlo en Discord. Añade qué estabas haciendo.", _font, _STYLE.MUTE, 12)).add_child(_button("COPIAR INFORME", _copy_report.bind(report), _CREDIT.LINK))
	_row(_STYLE.label("Se abre tu navegador con el aviso escrito. Hace falta una cuenta y es público.", _font, _STYLE.MUTE, 12)).add_child(_button("ABRIR EN GITHUB", _open_issue.bind(report), _CREDIT.LINK))
	_body.add_child(_STYLE.label(_message, _font, _GOOD, 12))


func _show_report(shown: bool) -> void:
	_reporting = shown
	_waiting = ""
	_message = ""
	_fill()


func _copy_report(report: String) -> void:
	DisplayServer.clipboard_set(report)
	_message = "Copiado."
	_fill()


func _open_issue(report: String) -> void:
	OS.shell_open(_REPORT.issue_address(report))


func _start_column(columns: HBoxContainer, title: String) -> void:
	_column = VBoxContainer.new()
	_column.custom_minimum_size.x = _COLUMN
	_column.add_theme_constant_override(&"separation", 12)
	_column.add_child(_STYLE.label(title, _font, _STYLE.MUTE, 11))
	columns.add_child(_column)


## One of a module's own settings, under it: a click goes to the next choice.
func _setting_row(id: String, option: Dictionary) -> void:
	var choices: Dictionary = option.get("choices", {true: "SÍ", false: "NO"})
	var chosen: Variant = _MODULES.setting(id, option.key)
	var values := choices.keys()
	var next: Variant = values[(values.find(chosen) + 1) % values.size()]
	_inset_row(option.name).add_child(_button(choices[chosen], _set_option.bind(id, option.key, next), _CREDIT.LINK))


func _inset_row(text: String) -> HBoxContainer:
	var inset := MarginContainer.new()
	inset.add_theme_constant_override(&"margin_left", 20)
	inset.add_child(_STYLE.label(text, _font, _CREDIT.INK, 14))
	return _row(inset)


## All the colours at once, a click on one takes it. The one its neighbour uses is dimmed: two lines alike would say nothing.
func _colour_row(id: String, option: Dictionary) -> void:
	var chosen: Variant = _MODULES.setting(id, option.key)
	var taken: Variant = _MODULES.setting(id, option.unlike) if option.has("unlike") else null
	var row := _inset_row("%s: %s" % [option.name, option.choices[chosen].to_lower()])
	row.add_theme_constant_override(&"separation", 6)
	if option.has("automatic"):
		row.add_child(_button("AUTOMÁTICO", _set_option.bind(id, option.key, option.automatic), _GOOD if chosen == option.automatic else _CREDIT.LINK))
	for colour: String in option.colours:
		var swatch := _button("", _set_option.bind(id, option.key, colour), option.colours[colour])
		swatch.name = "%s_%s" % [option.key, colour]
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.disabled = colour == taken
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var look := StyleBoxFlat.new()
			look.bg_color = Color(option.colours[colour], 0.2 if colour == taken else 1.0)
			look.set_corner_radius_all(2)
			look.border_color = _CREDIT.INK if colour == chosen else Color(0.016, 0.02, 0.025)
			look.set_border_width_all(3 if colour == chosen or state != &"hover" else 0)
			if colour == chosen:
				look.set_expand_margin_all(2)
			swatch.add_theme_stylebox_override(state, look)
		row.add_child(swatch)


func _set_option(id: String, key: String, chosen: Variant) -> void:
	_MODULES.put_setting(id, key, chosen)
	_fill()


func _row(first: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(first)
	_column.add_child(row)
	return row


## A control that is not chosen here: Q and E are the game's own, the drag is always the same.
func _fixed_row(text: String, control: String) -> void:
	_row(_STYLE.label(text, _font, _STYLE.MUTE, 14)).add_child(_STYLE.label(control, _font, _STYLE.MUTE, 13))


func _button(text: String, action: Callable, colour: Color) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.x = 150.0 if text.length() < 16 else 200.0
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override(&"font", _font)
	button.add_theme_font_size_override(&"font_size", 13)
	for state: StringName in [&"font_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, colour)
	button.add_theme_color_override(&"font_hover_color", _CREDIT.INK)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var look := _STYLE.box(0.0 if state == &"normal" else 0.5, 6)
		look.set_corner_radius_all(2)  # rounded edges are smoothed; square ones lose whole sides in a small window
		look.border_color = Color(colour, 0.45)
		button.add_theme_stylebox_override(state, look)
	button.pressed.connect(action)
	return button


func _switch(module: Dictionary, on: bool) -> void:
	_modules.switch(module, on)
	_waiting = ""
	_message = "Reinicia el juego para aplicar el cambio de la traducción." if module.id == _MODULES.TRANSLATION else ""
	_fill()


func _wait_for(id: String) -> void:
	_waiting = id
	_message = "Escape para cancelar."
	_fill()


func _choose(key: Key) -> void:
	if key in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_NONE]:
		return
	_message = ""
	if key != KEY_ESCAPE:
		var user := _user_of(key)
		if user == "":
			_KEYS.assign(_waiting, key)
			_name_footer()
		else:
			_message = "%s ya se usa para: %s." % [_KEYS.key_name(key), user]
			_fill()
			return
	_waiting = ""
	_fill()


func _user_of(key: Key) -> String:
	for key_row: Array in _KEY_ROWS:
		if key_row[0] != _waiting and _KEYS.code(key_row[0]) == key:
			return key_row[1]
	return _KEYS.game_command(key)


func _usual_keys() -> void:
	for key_row: Array in _KEY_ROWS:
		_KEYS.assign(key_row[0], _KEYS.USUAL[key_row[0]])
	_waiting = ""
	_message = ""
	_name_footer()
	_fill()
