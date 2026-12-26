extends RefCounted
## The player's choices for this mod, in one file. The game's own settings are never written.

const PATH := "user://defilade_zh/ajustes.cfg"

static var _file: ConfigFile


static func value(section: String, key: String, usual: Variant) -> Variant:
	var found: Variant = _settings().get_value(section, key, usual)
	return found if typeof(found) == typeof(usual) else usual


static func put(section: String, key: String, chosen: Variant) -> void:
	_settings().set_value(section, key, chosen)
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	if _settings().save(PATH) != OK:
		push_warning("[Ajustes] No se han podido guardar")


static func _settings() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH)  # sin archivo todavía, todo queda como viene de fábrica
	return _file
