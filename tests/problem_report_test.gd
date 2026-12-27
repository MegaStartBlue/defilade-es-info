extends SceneTree
## The mod's own errors reach the report, the game's do not, and nothing private goes with them.

const Problems := preload("res://defilade_zh/problem_log.gd")
const Report := preload("res://defilade_zh/problem_report.gd")

var _failed := 0


func _init() -> void:
	var log := Problems.new()
	OS.add_logger(log)
	push_warning("an error of the game")
	_equal("the game's errors are left alone", log.found(), [])
	push_warning("[Historial] No se ha podido guardar")
	push_warning("[Historial] No se ha podido guardar")
	OS.remove_logger(log)
	_equal("the mod's are counted", log.found(), ["[Historial] No se ha podido guardar (2 veces)"])
	log._log_error("_draw", "C:/Games/Defilade/defilade_zh/unit_ammo.gd", 33, "Invalid access", "", false, 2, [])
	_equal("with the place", log.found()[1], "unit_ammo.gd:33 _draw - Invalid access")
	for i in 30:
		log._log_error("f", "C:/defilade_zh/a.gd", i, "x", "", false, 2, [])
	_equal("up to a limit", log.found().size(), Problems.MOST)

	_equal("no folders", Report.without_private("No abre C:\\Users\\Pepe Luis\\AppData\\x.cfg", "Pepe Luis"), "No abre x.cfg")
	_equal("no folders with spaces", Report.without_private("Falta D:/Program Files (x86)/Steam/a.gd", ""), "Falta a.gd")
	_equal("no user name", Report.without_private("Hola pepe", "Pepe"), "Hola …")
	var clean := Report.text("0.1", "v1", ["Cámara"], [])
	_equal("nothing found", clean, "Defilade Español + Info v1\nDefilade 0.1\nMódulos activos: Cámara\nFallos del mod en esta sesión: ninguno detectado")
	var many: Array[String] = []
	for i in Problems.MOST:
		many.append("ñ".repeat(1000))
	var address := Report.issue_address(Report.text("0.1", "v1", [], many))
	_equal("an address GitHub takes", address.length() <= Report.LONGEST_ADDRESS and address.length() > 5000 and address.begins_with(Report.ISSUES + "?title="), true)
	print("problem report: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
