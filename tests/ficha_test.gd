extends SceneTree
## F2 names every plate of the unit list, and nothing about a unit that is not the player's.

const Ficha := preload("res://defilade_zh/ficha.gd")

## As the game names its vehicles in a battle: side, label and a running number glued to it.
const VEHICLES := {
	"BLUE_2A7V0": "2A7V", "BLUE_TANK2": "TANK", "BLUE_T-9013": "T-90", "BLUE_T-90M30": "T-90M", "BLUE_T-7228": "T-72",
	"BLUE_M1A231": "M1A2", "BLUE_M2A310": "M2A3", "RED_BMP-39": "BMP-3", "BLUE_M113020": "M1130", "BLUE_BTR-8021": "BTR-80",
	"BLUE_4X424": "4X4", "BLUE_AH-6416": "AH-64", "BLUE_KA-5232": "KA-52", "BLUE_UH-6017": "UH-60", "BLUE_TOS-1A19": "TOS-1A",
	"BLUE_GRAD4": "GRAD", "BLUE_M119 HOWITZER6": "M119 HOWITZER", "BLUE_UTILITY VEHICLE3": "UTILITY VEHICLE", "BLUE_TRUCK2": "SUPPLY LORRY",
}
const SQUADS := ["rifles", "mg", "at", "recon", "sappers", "manpads", "mortar", "snipers", "atgm", "support"]

var _failed := 0


func _init() -> void:
	var units: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://defilade_zh/fichas_es.json"))
	for vehicle: String in VEHICLES:
		var hull := Node.new()
		hull.name = vehicle
		_equal(vehicle, Ficha.unit_on_plate({"mine": true, "hull": hull, "fig": &"artillery"}, units), VEHICLES[vehicle])
		_equal("not the player's " + vehicle, Ficha.unit_on_plate({"mine": false, "hull": hull}, units), "")
		hull.free()
	for squad: String in SQUADS:
		var found := Ficha.unit_on_plate({"mine": true, "hull": null, "fig": StringName(squad)}, units)
		_equal("a sheet for the squad " + squad, units.has(found), true)
	_equal("an unknown vehicle", _named("BLUE_HOVERCRAFT3", units), "")
	_equal("a longer name is another unit", _named("BLUE_TANKER3", units), "")
	_equal("an empty plate", Ficha.unit_on_plate({}, units), "")
	print("ficha: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _named(node_name: String, units: Dictionary) -> String:
	var hull := Node.new()
	hull.name = node_name
	var found := Ficha.unit_on_plate({"mine": true, "hull": hull}, units)
	hull.free()
	return found


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		printerr("%s: got %s, expected %s" % [what, got, expected])
