extends RefCounted
## The mod's own keys. They live in the mod's settings; the game's key catalogue is only read.

const MENU := "menu"
const UNIT_INFO := "ficha"
const CAMERA_MODE := "camara_modo"
const CAMERA_RESET := "camara_original"
const USUAL := {MENU: KEY_INSERT, UNIT_INFO: KEY_F2, CAMERA_MODE: KEY_END, CAMERA_RESET: KEY_F5}

const CAMERA_DRAG := "Mayús + botón central"

const _SETTINGS := preload("mod_settings.gd")
const _SECTION := "teclas"
const _GAME_KEYS := "res://scripts/core/hotkeys.gd"
const _GAME_KEYS_SCREEN := ^"HotkeysPage"


static func code(id: String) -> int:
	return _SETTINGS.value(_SECTION, id, int(USUAL[id]))


static func assign(id: String, key: int) -> void:
	_SETTINGS.put(_SECTION, id, key)


static func label(id: String) -> String:
	return key_name(code(id))


static func key_name(key: int) -> String:
	var names := {KEY_HOME: "Inicio", KEY_END: "Fin", KEY_INSERT: "Insert", KEY_DELETE: "Supr", KEY_PAGEUP: "Re Pág",
		KEY_PAGEDOWN: "Av Pág", KEY_SPACE: "Espacio", KEY_BACKSPACE: "Retroceso", KEY_ENTER: "Intro", KEY_TAB: "Tabulador"}
	return names.get(key, OS.get_keycode_string(key))


## Never while the player types or is choosing keys in the game's own screen.
static func pressed(event: InputEvent, id: String, tree: SceneTree) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != code(id):
		return false
	var focus := tree.root.gui_get_focus_owner()
	return not (focus is LineEdit or focus is TextEdit or tree.root.has_node(_GAME_KEYS_SCREEN))


## Whether the player holds the key of one of the game's own commands, wherever they have put it.
static func game_key_held(command: StringName, usual: Key) -> bool:
	var keys := _game_keys()
	return any_held(keys.call("slots", command) if keys != null else [usual])


## The key the player has in the game for one of its commands.
static func game_label(command: StringName, usual: Key) -> String:
	var keys := _game_keys()
	return str(TranslationServer.translate(str(keys.call("label", command)))) if keys != null else key_name(usual)


static func camera_turn_keys() -> String:
	return "%s y %s" % [game_label(&"turn_left", KEY_Q), game_label(&"turn_right", KEY_E)]


static func any_held(chosen: Array) -> bool:
	return chosen.any(func(key: int) -> bool: return key != KEY_NONE and Input.is_key_pressed(key & KEY_CODE_MASK))


## What the game itself does with that key, in the player's language; empty when it is free.
static func game_command(key: int) -> String:
	var keys := _game_keys()
	var owners: Variant = keys.get("_owner") if keys != null else null
	if owners is Dictionary:
		for screen: StringName in owners:
			if owners[screen].has(key):
				return str(TranslationServer.translate(str(keys.call("row", owners[screen][key]).get("name", ""))))
	return ""


static func _game_keys() -> GDScript:
	return load(_GAME_KEYS) as GDScript if ResourceLoader.exists(_GAME_KEYS) else null
