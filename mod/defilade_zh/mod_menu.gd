extends CanvasLayer
## The mod's own menu: the modules with their switches on one side, the chosen one on the other. Opens from the main menu's footer or with its key.

const _MODULES := preload("modules.gd")
const _KEYS := preload("mod_keys.gd")
const _STYLE := preload("mod_style.gd")
const _CONTROLS := preload("mod_controls.gd")
const _REPORT := preload("problem_report.gd")
const _CREDIT := preload("credit.gd")
const _LARGEST := Vector2(1120, 760)
const _MARGIN := Vector2(48, 40)
const _LIST_WIDTH := 330.0
const _ROW_HEIGHT := 36.0
const _MAP := Color(0.31, 0.34, 0.28)
## Pages that are not a module.
const _GENERAL := "general"
const _REPORT_PAGE := "informe"
const _ALL := "todo"
const _KEY_ROWS := [
	{"key": _KEYS.MENU, "name": "Abrir este menú", "module": ""},
	{"key": _KEYS.UNIT_INFO, "name": "Ficha de la unidad", "module": "ficha"},
	{"key": _KEYS.CAMERA_MODE, "name": "Cámara libre o normal", "module": _MODULES.CAMERA},
	{"key": _KEYS.CAMERA_RESET, "name": "Volver a la cámara original", "module": _MODULES.CAMERA},
]

var _modules: Node
var _font: Font
var _strong: Font
var _face: ColorRect
var _panel: PanelContainer
var _count: Label
var _restart: PanelContainer
var _list: VBoxContainer
var _page_head: VBoxContainer  # stays in sight while the settings scroll
var _page_body: VBoxContainer
var _scroll: ScrollContainer
var _foot: HBoxContainer
var _page := _MODULES.LIST[0].id as String
var _waiting := ""  # the key being chosen
var _message := ""
var _good_news := false
var _moved := ""  # the switch just pressed, the only one that slides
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
	var logo := _STYLE.logo(20.0)
	credit.add_child(logo)
	credit.move_child(logo, 0)
	credit.add_child(_footer)
	_name_footer()


func _name_footer() -> void:
	if is_instance_valid(_footer):
		_footer.text = "Menú del mod (%s)" % _KEYS.label(_KEYS.MENU)
		for words: Control in _footer.get_parent().get_children():
			words.visible = words == _footer or _MODULES.all_on()  # off, only the way back stays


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
	_font = _STYLE.font(480, 0)
	_strong = _STYLE.font(640, 0)
	_forget()
	_face = ColorRect.new()
	_face.color = Color(0, 0, 0, 0.6)
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(centre)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", _STYLE.box(0.97, 1))
	centre.add_child(_panel)
	_build()
	add_child(_face)
	_face.resized.connect(_fit)
	_fit()
	_fill()


func close() -> void:
	if is_instance_valid(_face):
		_face.queue_free()
		_face = null
		reparent.call_deferred(_modules)


func panel_rect() -> Rect2:
	return _panel.get_global_rect()


func settings_answer() -> bool:
	return _page_body.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED


func _fit() -> void:
	_panel.custom_minimum_size = (get_viewport().get_visible_rect().size - _MARGIN).min(_LARGEST)


## The frame stays while the menu is open, so a click never loses the place in a list.
func _build() -> void:
	var rows := _box(VBoxContainer.new(), 0)
	_panel.add_child(rows)
	var head := _box(HBoxContainer.new(), 20)
	head.add_child(_STYLE.logo(30.0))
	var title := _STYLE.label("Atalaya · Menú del mod", _strong, _CREDIT.INK, 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count = _STYLE.label("", _font, _STYLE.MUTE, 12)
	head.add_child(_count)
	var shut := _STYLE.link("Cerrar", _font, close, _STYLE.MUTE)
	shut.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(shut)
	rows.add_child(_inset(head, 26, 14))
	rows.add_child(_STYLE.rule())
	_restart = _restart_notice()
	rows.add_child(_restart)
	var middle := _box(HBoxContainer.new(), 0)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(middle)
	_list = _box(VBoxContainer.new(), 0)
	var list_scroll := _scrolling(_inset(_list, 0, 8))
	list_scroll.custom_minimum_size.x = _LIST_WIDTH
	middle.add_child(list_scroll)
	var edge := _STYLE.rule()
	edge.custom_minimum_size = Vector2(1, 0)
	middle.add_child(edge)
	var page := _box(VBoxContainer.new(), 12)
	_page_head = _box(VBoxContainer.new(), 12)
	page.add_child(_page_head)
	_page_body = _box(VBoxContainer.new(), 4)
	var body := _inset(_page_body, 0, 0)
	body.add_theme_constant_override(&"margin_right", 14)
	_scroll = _scrolling(body)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_scroll)
	var page_place := _inset(page, 28, 20)
	page_place.add_theme_constant_override(&"margin_right", 14)
	page_place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(page_place)
	rows.add_child(_STYLE.rule())
	_foot = _box(HBoxContainer.new(), 20)
	rows.add_child(_inset(_foot, 26, 11))


func _restart_notice() -> PanelContainer:
	var notice := PanelContainer.new()
	notice.name = "restart_notice"
	var look := StyleBoxFlat.new()
	look.bg_color = Color(_CONTROLS.WARN, 0.16)
	look.border_color = _CONTROLS.WARN
	look.border_width_left = 4
	look.content_margin_left = 26
	look.content_margin_right = 26
	look.content_margin_top = 12
	look.content_margin_bottom = 12
	notice.add_theme_stylebox_override(&"panel", look)
	var words := _box(VBoxContainer.new(), 2)
	words.add_child(_STYLE.label("Reinicia el juego", _strong, _CONTROLS.WARN, 16))
	words.add_child(_wrapped("Lo abriste sin la traducción. Volverá al español la próxima vez que lo abras.", _CREDIT.INK, 13))
	notice.add_child(words)
	return notice


func _fill() -> void:
	for box: Node in [_list, _page_head, _page_body, _foot]:
		for old in box.get_children():
			box.remove_child(old)
			old.queue_free()
	_restart.visible = _modules.translation_waits()
	_fill_list()
	_page_body.modulate.a = 1.0
	_page_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	match _page:
		_GENERAL: _fill_general()
		_REPORT_PAGE: _fill_report()
		_: _fill_module(_MODULES.module(_page))
	_fill_foot()
	_moved = ""


func _fill_list() -> void:
	var on := _MODULES.LIST.filter(func(module: Dictionary) -> bool: return _MODULES.is_on(module.id)).size()
	_count.text = "%d de %d módulos encendidos" % [on, _MODULES.LIST.size()]
	var all := _box(HBoxContainer.new(), 14)
	all.custom_minimum_size.y = _ROW_HEIGHT
	var name_of_all := _STYLE.label("Todo el mod", _strong, _CREDIT.INK, 15)
	name_of_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_child(name_of_all)
	all.add_child(_switch(_ALL, _MODULES.all_on(), _switch_all))
	var all_place := _inset(all, 26, 4)
	all_place.add_theme_constant_override(&"margin_right", 20)
	_list.add_child(all_place)
	_list.add_child(_STYLE.rule())
	for group: String in _MODULES.GROUPS:
		_group_title(group)
		for module: Dictionary in _MODULES.LIST:
			if module.group == group:
				var button := _switch(module.id, _MODULES.is_on(module.id), _switch_module.bind(module))
				button.disabled = not _MODULES.all_on()
				_list_row(module.id, module.name).add_child(button)
	_group_title("General")
	_list_row(_GENERAL, "Menú y teclas")


func _group_title(text: String) -> void:
	var place := _inset(_STYLE.label(text, _font, _STYLE.MUTE, 12), 26, 2)
	place.add_theme_constant_override(&"margin_top", 12)
	_list.add_child(place)


func _list_row(page: String, text: String) -> HBoxContainer:
	var chosen := page == _page
	var back := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(1, 1, 1, 0.07 if chosen else 0.0)
	look.border_color = _CREDIT.LINK if chosen else Color.TRANSPARENT
	look.border_width_left = 3
	look.content_margin_right = 20
	back.add_theme_stylebox_override(&"panel", look)
	var row := _box(HBoxContainer.new(), 14)
	back.add_child(row)
	var button := _CONTROLS.text_button(text, _strong if chosen else _font, _show_page.bind(page), _CREDIT.INK if chosen else Color(_CREDIT.INK, 0.82))
	button.name = "page_" + page
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override(&"font_size", 14)
	button.custom_minimum_size.y = _ROW_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var plain := StyleBoxEmpty.new()
		plain.content_margin_left = 23
		button.add_theme_stylebox_override(state, plain)
	row.add_child(button)
	_list.add_child(back)
	return row


## Every choice is seen at once in the sample, drawn by the module itself.
func _fill_module(module: Dictionary) -> void:
	var button := _switch(module.id, _MODULES.is_on(module.id), _switch_module.bind(module))
	button.name = "title_switch"
	button.disabled = not _MODULES.all_on()
	_page_title(module.name, module.say, button)
	var samples: Array = _modules.sample(module.id)
	if not samples.is_empty():
		_page_head.add_child(_sample_strip(samples))
	for option: Dictionary in module.get("settings", []):
		_option_row(module.id, option)
	if module.has("look"):
		_section(module.look_name)
		for option: Dictionary in module.look:
			_option_row(module.id, option)
	var has_keys := _KEY_ROWS.any(func(row: Dictionary) -> bool: return row.module == module.id)
	if has_keys:
		_section("Teclas")
		_key_rows(module.id)
	if not _MODULES.options_of(module).is_empty():
		var reset := _STYLE.link("Restablecer este módulo", _font, _reset.bind(module.id), _STYLE.MUTE)
		reset.name = "reset"
		reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_page_body.add_child(_inset(reset, 0, 12))
	elif not has_keys:
		_page_body.add_child(_STYLE.label("Este módulo no tiene más ajustes.", _font, _STYLE.MUTE, 13))
	if not _MODULES.is_on(module.id):
		_page_body.modulate.a = 0.4
		_page_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


func _fill_general() -> void:
	_page_title("Menú y teclas", "Todas las teclas del mod. Pulsa una para cambiarla.")
	for module: String in ["", "ficha", _MODULES.CAMERA]:
		_key_rows(module)
	var usual := _STYLE.link("Volver a las teclas de siempre", _font, _usual_keys, _STYLE.MUTE)
	usual.name = "usual_keys"
	usual.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_page_body.add_child(_inset(usual, 0, 12))


## The player reads the report before deciding what to do with it.
func _fill_report() -> void:
	var report: String = _modules.report()
	_page_title("Informar de un fallo", "Esto es lo que contiene el informe. No se envía nada por sí solo.")
	_page_body.add_child(_wrapped(report, _CREDIT.INK, 13))
	_page_body.add_child(_STYLE.rule())
	_row("Para pegarlo en Discord. Añade qué estabas haciendo.", _CONTROLS.text_button("Copiar informe", _font, _copy_report.bind(report), _CREDIT.LINK))
	_row("Se abre tu navegador con el aviso escrito. Hace falta una cuenta y es público.", _CONTROLS.text_button("Abrir en GitHub", _font, _open_issue.bind(report), _CREDIT.LINK))


func _fill_foot() -> void:
	var failed: bool = _modules.has_problems()
	var text := "Aquí solo está lo que añade el mod. Los ajustes y las teclas del juego siguen en sus Opciones."
	var colour := _STYLE.MUTE
	if _message != "":
		text = _message
		colour = _CONTROLS.GOOD if _good_news else _CONTROLS.WARN
	elif failed:
		text = "El mod ha detectado un fallo en esta sesión. Puedes informar de él aquí."
		colour = _CONTROLS.WARN
	_foot.add_child(_wrapped(text, colour, 12))
	var tell := _STYLE.link("Informar de un fallo", _font, _show_page.bind(_REPORT_PAGE), _CONTROLS.WARN if failed else _STYLE.MUTE)
	tell.name = "page_" + _REPORT_PAGE
	tell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(tell)


func _show_page(page: String) -> void:
	_page = page
	_forget()
	_scroll.scroll_vertical = 0
	_fill()


func _forget() -> void:
	_waiting = ""
	_message = ""
	_good_news = false


func _copy_report(report: String) -> void:
	DisplayServer.clipboard_set(report)
	_message = "Informe copiado."
	_good_news = true
	_fill()


func _open_issue(report: String) -> void:
	OS.shell_open(_REPORT.issue_address(report))


func _page_title(title: String, say: String, control: Control = null) -> void:
	var words := _box(VBoxContainer.new(), 2)
	words.add_child(_STYLE.label(title, _strong, _CREDIT.INK, 19))
	words.add_child(_wrapped(say, _STYLE.MUTE, 12))
	var row := _box(HBoxContainer.new(), 20)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	if control != null:
		row.add_child(control)
	var place := _inset(row, 0, 0)
	place.add_theme_constant_override(&"margin_right", 14)
	_page_head.add_child(place)


func _sample_strip(samples: Array) -> PanelContainer:
	var strip := PanelContainer.new()
	var ground := StyleBoxFlat.new()
	ground.bg_color = _MAP
	ground.set_corner_radius_all(2)
	ground.set_content_margin_all(8)
	strip.add_theme_stylebox_override(&"panel", ground)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 5)
	strip.add_child(row)
	for sample: Array in samples:
		var words := VBoxContainer.new()
		words.add_child(sample[0])
		words.add_child(_STYLE.label(sample[1], _font, _CREDIT.INK, 12))
		row.add_child(words)
	return strip


func _section(title: String) -> void:
	var place := _inset(_STYLE.label(title, _strong, _CREDIT.LINK, 13), 0, 2)
	place.add_theme_constant_override(&"margin_top", 14)
	_page_body.add_child(place)


func _option_row(id: String, option: Dictionary) -> void:
	var chosen: Variant = _MODULES.setting(id, option.key)
	var take := func(choice: Variant) -> void: _set_option(id, option.key, choice)
	if option.has("colours"):
		var row := _row("%s: %s" % [option.name, option.choices[chosen].to_lower()], null)
		if option.has("automatic"):
			row.add_child(_CONTROLS.choices(option.key, {option.automatic: "Automático"}, chosen, _font, take))
		var unavailable: Variant = _MODULES.setting(id, option.unlike) if option.has("unlike") else null
		row.add_child(_CONTROLS.colours(option.key, option.colours, option.choices, chosen, unavailable, take))
	elif option.has("choices"):
		_row(option.name, _CONTROLS.choices(option.key, option.choices, chosen, _font, take))
	else:
		var button := _CONTROLS.switch(chosen, _strong, take.bind(not chosen), _moved == option.key)
		button.name = "%s_%s" % [option.key, chosen]
		_row(option.name, button)


func _key_rows(module: String) -> void:
	for row: Dictionary in _KEY_ROWS:
		if row.module != module:
			continue
		var clash: String = _KEYS.game_command(_KEYS.code(row.key))
		var text: String = row.name if clash == "" else "%s. El juego también la usa para: %s" % [row.name, clash]
		var waiting: bool = _waiting == row.key
		var button := _CONTROLS.key("Pulsa una tecla" if waiting else _KEYS.label(row.key), _font, _wait_for.bind(row.key), waiting)
		button.name = "key_" + row.key
		_row(text, button, _CREDIT.INK if clash == "" else _CONTROLS.WARN)
	if module == _MODULES.CAMERA:  # not chosen here: Q and E are the game's own, the drag is always the same
		_row("Girar la cámara libre", _STYLE.label(_KEYS.camera_turn_keys(), _font, _STYLE.MUTE, 13), _STYLE.MUTE)
		_row("Girar e inclinar la cámara libre", _STYLE.label(_KEYS.CAMERA_DRAG, _font, _STYLE.MUTE, 13), _STYLE.MUTE)


func _set_option(id: String, key: String, chosen: Variant) -> void:
	_moved = key
	_MODULES.put_setting(id, key, chosen)
	_fill()


func _reset(id: String) -> void:
	_MODULES.usual_settings(id)
	_message = "Este módulo vuelve a estar como venía."
	_good_news = true
	_fill()


func _row(text: String, control: Control, colour: Color = _CREDIT.INK) -> HBoxContainer:
	var row := _box(HBoxContainer.new(), 14)
	row.custom_minimum_size.y = _ROW_HEIGHT + 2.0
	row.add_child(_wrapped(text, colour, 14))
	if control != null:
		row.add_child(control)
	_page_body.add_child(row)
	return row


func _wrapped(text: String, colour: Color, px: int) -> Label:
	var line := _STYLE.label(text, _font, colour, px)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


func _scrolling(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 8
	for part: StringName in [&"scroll", &"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var look := StyleBoxFlat.new()
		look.bg_color = Color(1, 1, 1, 0.04 if part == &"scroll" else 0.28 if part == &"grabber" else 0.45)
		look.set_corner_radius_all(4)
		look.content_margin_left = 4
		look.content_margin_right = 4
		bar.add_theme_stylebox_override(part, look)
	return scroll


func _box(box: BoxContainer, separation: int) -> BoxContainer:
	box.add_theme_constant_override(&"separation", separation)
	return box


func _inset(content: Control, sides: int, ends: int) -> MarginContainer:
	var place := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right"]:
		place.add_theme_constant_override(side, sides)
	for end: StringName in [&"margin_top", &"margin_bottom"]:
		place.add_theme_constant_override(end, ends)
	place.add_child(content)
	return place


func _switch(id: String, on: bool, action: Callable) -> Button:
	var button := _CONTROLS.switch(on, _strong, action.bind(not on), _moved == id)
	button.name = "switch_" + id
	return button


## The new state comes first: bound arguments go after it.
func _switch_module(on: bool, module: Dictionary) -> void:
	_forget()
	_moved = module.id
	_modules.switch(module, on)
	_fill()


func _switch_all(on: bool) -> void:
	_forget()
	_moved = _ALL
	_modules.switch_all(on)
	_name_footer()
	_message = "Todo como lo tenías." if on else "Todo apagado: el juego está como sin el mod. Tus ajustes se guardan."
	_good_news = true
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
	for row: Dictionary in _KEY_ROWS:
		if row.key != _waiting and _KEYS.code(row.key) == key:
			return row.name
	return _KEYS.game_command(key)


func _usual_keys() -> void:
	for row: Dictionary in _KEY_ROWS:
		_KEYS.assign(row.key, _KEYS.USUAL[row.key])
	_waiting = ""
	_message = ""
	_name_footer()
	_fill()
