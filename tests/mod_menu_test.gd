extends SceneTree
## The mod's menu: one module at a time, switches that keep what the player chose, and everything inside its panel.

const Menu := preload("res://defilade_zh/mod_menu.gd")
const Modules := preload("res://defilade_zh/modules.gd")
const Keys := preload("res://defilade_zh/mod_keys.gd")
const Style := preload("res://defilade_zh/mod_style.gd")

var _failed := 0
var _menu: Menu
var _modules: FakeModules


## Keeps the choice like the real one, without starting the modules: they need the game.
class FakeModules extends Node:
	var running: Array[String] = []
	var started_without_translation := false

	func apply() -> void:
		running.clear()
		for module: Dictionary in Modules.LIST:
			if Modules.is_on(module.id):
				running.append(module.id)

	func switch(module: Dictionary, on: bool) -> void:
		Modules.put_on(module.id, on)
		apply()

	func switch_all(on: bool) -> void:
		Modules.put_all_on(on)
		apply()

	func translation_waits() -> bool:
		return started_without_translation and Modules.is_on(Modules.TRANSLATION)

	func sample(_id: String) -> Array:
		return []

	func has_problems() -> bool:
		return false

	func report() -> String:
		return "Informe de prueba"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_modules = FakeModules.new()
	root.add_child(_modules)
	_menu = Menu.new(_modules)
	_modules.add_child(_menu)
	_modules.apply()
	_menu.open()
	await _every_module_is_listed()
	await _only_the_chosen_one_is_shown()
	await _switches()
	await _one_switch_for_all()
	await _restart_only_when_needed()
	await _choices()
	await _keys()
	await _nothing_is_cut()
	_logo_is_drawn()
	await _footer_is_lined_up()
	await _closing()
	print("mod menu: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _logo_is_drawn() -> void:
	var logo := _menu.find_children("*", "TextureRect", true, false).front() as TextureRect
	_equal("the logo is read from the mod's folder", logo != null and logo.texture != null, true)


func _footer_is_lined_up() -> void:
	var row := HBoxContainer.new()
	var logo := Style.logo(20.0)
	var link := Style.link("Atalaya", ThemeDB.fallback_font, func() -> void: pass)
	row.add_child(logo)
	row.add_child(link)
	root.add_child(row)
	await process_frame
	_equal("the link is not stretched, or its text would sit above the logo's middle", link.size.y, link.get_minimum_size().y)
	_equal("the link is centred beside the logo", absf(link.position.y + link.size.y / 2.0 - logo.position.y - logo.size.y / 2.0) <= 1.0, true)
	row.queue_free()


func _every_module_is_listed() -> void:
	await process_frame
	for module: Dictionary in Modules.LIST:
		_equal("%s belongs to a group" % module.id, Modules.GROUPS.has(module.group), true)
		_equal("%s is listed with its switch" % module.id, [_has("page_" + module.id), _has("switch_" + module.id)], [true, true])


func _only_the_chosen_one_is_shown() -> void:
	await _press("page_camara")
	_equal("the camera's settings", [_has("zoom_al_raton_true"), _has("en_la_lista_siempre")], [true, false])
	await _press("page_municion")
	_equal("the ammunition's settings", [_has("zoom_al_raton_true"), _has("en_la_lista_siempre")], [false, true])


func _switches() -> void:
	await _press("switch_municion")
	_equal("switched off", [Modules.is_on("municion"), _modules.running.has("municion")], [false, false])
	_equal("its settings do not answer while it is off", _menu.settings_answer(), false)
	await _press("switch_municion")
	_equal("switched on", [Modules.is_on("municion"), _menu.settings_answer()], [true, true])
	await _press("title_switch")
	_equal("the switch beside the title does the same", _modules.running.has("municion"), false)
	await _press("title_switch")


func _one_switch_for_all() -> void:
	await _press("switch_historial")
	await _press("switch_todo")
	_equal("all off at once", _modules.running, [] as Array[String])
	_equal("a single one cannot be switched on meanwhile", _button("switch_camara").disabled, true)
	await _press("switch_todo")
	_equal("each one comes back as it was", [_modules.running.has("historial"), _modules.running.size()], [false, Modules.LIST.size() - 1])
	await _press("switch_historial")


func _restart_only_when_needed() -> void:
	var notice := _menu.find_child("restart_notice", true, false) as Control
	await _press("switch_traduccion")
	_equal("switching the translation off needs no restart", notice.visible, false)
	_modules.started_without_translation = true
	await _press("switch_traduccion")
	_equal("the menu asks for a restart when the game opened without it", notice.visible, true)
	await _press("switch_todo")
	_equal("not while everything is off", notice.visible, false)
	await _press("switch_todo")
	_modules.started_without_translation = false


func _choices() -> void:
	await _press("page_municion")
	await _press("en_la_lista_nunca")
	_equal("one click takes the choice", Modules.setting("municion", "en_la_lista"), "nunca")
	await _press("color_municion_azul")
	_equal("and the colour", Modules.setting("municion", "color_municion"), "azul")
	_equal("the other line cannot take the same colour", _button("color_cajas_azul").disabled, true)
	await _press("page_camara")
	await _press("zoom_al_raton_true")
	_equal("a setting with a switch", Modules.setting("camara", "zoom_al_raton"), false)
	await _press("page_municion")
	await _press("reset")
	_equal("the module goes back to how it came", [Modules.setting("municion", "en_la_lista"), Modules.setting("municion", "color_municion")], ["siempre", "arena"])
	_equal("the others keep theirs", Modules.setting("camara", "zoom_al_raton"), false)


func _keys() -> void:
	await _press("page_camara")
	_equal("each module has its own keys", [_has("key_camara_modo"), _has("key_ficha")], [true, false])
	await _press("page_general")
	_equal("all of them together", [_has("key_camara_modo"), _has("key_ficha"), _has("key_menu")], [true, true, true])
	await _press("key_ficha")
	await _type(KEY_END)
	_equal("a key in use is refused", Keys.code(Keys.UNIT_INFO), KEY_F2)
	await _type(KEY_F8)
	_equal("a free one is taken", Keys.code(Keys.UNIT_INFO), KEY_F8)
	await _press("usual_keys")
	_equal("the usual ones", Keys.code(Keys.UNIT_INFO), KEY_F2)


func _nothing_is_cut() -> void:
	for view: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768)]:
		root.size = view
		var pages := ["general", "informe"]
		for module: Dictionary in Modules.LIST:
			pages.append(module.id)
		for page: String in pages:
			await _press("page_" + page)
			await process_frame
			var panel: Rect2 = _menu.panel_rect()
			_equal("%s: the panel is inside the screen at %s" % [page, view], Rect2(Vector2.ZERO, view).encloses(panel), true)
			for button: Node in _menu.find_children("*", "BaseButton", true, false):
				var place: Rect2 = button.get_global_rect()
				if place.position.x < panel.position.x or place.end.x > panel.end.x:
					_equal("%s: %s is inside the panel at %s" % [page, button.name, view], place, panel)


func _closing() -> void:
	await _press("page_general")
	await _press("key_menu")
	await _type(KEY_ESCAPE)
	_equal("Escape only stops waiting for a key", _has("page_camara"), true)
	await _type(KEY_ESCAPE)
	await process_frame
	_equal("Escape closes", _has("page_camara"), false)
	await _type(KEY_INSERT)
	_equal("its key opens it", _has("page_camara"), true)


func _button(id: String) -> BaseButton:
	return _menu.find_child(id, true, false) as BaseButton


func _has(id: String) -> bool:
	return _button(id) != null


func _press(id: String) -> void:
	var button := _button(id)
	if button == null or button.disabled:
		_equal("%s can be pressed" % id, false, true)
		return
	button.pressed.emit()
	await process_frame
	await process_frame


func _type(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
