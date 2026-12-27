extends SceneTree
## Ammunition bars: whose units get one, how much it shows and where.

const Ammo := preload("res://defilade_zh/unit_ammo.gd")
const Settings := preload("res://defilade_zh/mod_settings.gd")
const Modules := preload("res://defilade_zh/modules.gd")

var _failed := 0


class Squad extends Node:
	var left := 1.0
	func ammo_state() -> float:
		return left


class Kit extends RefCounted:
	var rockets := 2


class Mortar extends Node:
	const ROUNDS := 18
	var rounds := 9


class Drones extends Node:
	const DRONES := 4
	var drones_left := 1


class Man extends Node:
	var drone_op: Node = null
	var dead := false
	var downed := false
	var rockets := 0
	var cls := Kit.new()
	var mortar_team: Node = null


class Store extends RefCounted:
	var shells := 0
	var shells_max := 0

	var left := 1.0
	var tows := 0
	var tows_max := 0
	func main_frac() -> float:
		return left


class Hull extends Node:
	var hull_ammo: Variant = null
	var ammo: Node = null
	var crates: Node = null


class Truck extends Node:
	var stock := 3.0
	func stock_max() -> float:
		return 12.0


class Crates extends Node:
	var stock := 2
	var cap := 8


class Flight extends Node:
	var rockets := 19
	var rockets_max := 38
	var hellfires := 8
	var hellfires_max := 8


class Launcher extends Node:
	var rounds := 6
	func full_rounds() -> int:
		return 24


class Guns extends Node:
	var rounds := 320
	var max_rounds := 640
	var _rails := []  # the game's gun has the missile launcher's list, empty


class Missiles extends Node:
	var rounds := 0
	var _rails := [1, 2, 3]


class Plate extends Node2D:
	var e := {}
	var units := []


class Merged extends RefCounted:
	var e := {"id": 1}
	var crowd := []


class Marks extends CanvasLayer:
	var _nodes := {}


class Roster extends CanvasLayer:
	var _items := []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_whose_and_how_much()
	_how_it_looks()
	await _where_it_shows()
	print("unit ammo: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _whose_and_how_much() -> void:
	var squad := Squad.new()
	squad.left = 0.4
	var tank := Hull.new()
	tank.hull_ammo = Store.new()
	tank.hull_ammo.left = 0.25
	var digger := Hull.new()
	var beside := Plate.new()
	beside.e = {"id": 2}
	var merged := Merged.new()
	merged.crowd = [beside]
	_equal("an icon merged on the map counts all its units", Ammo._entries(merged), [{"id": 1}, {"id": 2}])
	beside.free()
	_equal("a full short part does not stick out", Ammo.Bar.filled(1.8, 1.0), 1.8)
	_equal("the last rounds in a long part", Ammo.Bar.filled(23.5, 0.01), 2.0)
	_equal("the last rounds in a short part", Ammo.Bar.filled(1.8, 0.01), 1.8 / 3.0)
	_equal("squad", _loads({"mine": true, "sq": squad, "hull": null}), [0.4])
	var gunner := Man.new()
	gunner.rockets = 1
	var lost := Man.new()
	lost.dead = true
	var plain := Man.new()
	plain.cls.rockets = 0
	_equal("squad without rockets", _loads({"mine": true, "sq": squad, "men": [plain]}), [0.4])
	_equal("squad with rockets, the dead do not count", _loads({"mine": true, "sq": squad, "men": [plain, gunner, lost]}), [0.4, 0.5])
	var wounded := Man.new()
	wounded.rockets = 2
	wounded.downed = true
	_equal("the rockets of a wounded soldier do not count", _loads({"mine": true, "sq": squad, "men": [plain, gunner, wounded]}), [0.4, 0.5])
	_equal("with only the wounded left there are none", _loads({"mine": true, "sq": squad, "men": [plain, wounded]}), [0.4, 0.0])
	wounded.mortar_team = Mortar.new()
	_equal("nor the mortar of a wounded crew", _loads({"mine": true, "sq": squad, "men": [wounded]}), [0.0, 0.4, 0.0])
	gunner.mortar_team = wounded.mortar_team
	_equal("one of the crew is enough", _loads({"mine": true, "sq": squad, "men": [gunner, wounded]}), [0.5, 0.4, 0.5])
	wounded.mortar_team.free()
	gunner.mortar_team = null
	wounded.free()
	plain.mortar_team = Mortar.new()
	gunner.rockets = 0
	gunner.cls.rockets = 0
	gunner.mortar_team = plain.mortar_team
	_equal("mortar team, one mortar for its two men", _loads({"mine": true, "sq": squad, "men": [plain, gunner]}), [0.5, 0.4])
	gunner.mortar_team = null
	gunner.drone_op = Drones.new()
	_equal("drone operator", _loads({"mine": true, "sq": squad, "men": [gunner]}), [0.25, 0.4])
	plain.drone_op = Drones.new()
	plain.drone_op.drones_left = 4
	var operators := _loads({"mine": true, "sq": squad, "men": [gunner, plain]})
	_equal("two drone operators are one part", operators, [0.5, 0.625, 0.4])
	plain.drone_op.free()
	gunner.drone_op.free()
	plain.mortar_team.free()
	for man: Man in [gunner, lost, plain]:
		man.free()
	_equal("vehicle", _loads({"mine": true, "sq": null, "hull": tank}), [0.25])
	_equal("carries none", _loads({"mine": true, "sq": null, "hull": digger}), [])
	_equal("not the player's", _loads({"mine": false, "sq": squad}), [])
	_equal("a group shows its worst", _loads(Ammo.neediest([{"mine": true, "sq": squad}, {"mine": true, "hull": tank}, {"mine": true, "hull": digger}])), [0.25])
	_equal("a group without ammunition", Ammo.neediest([{"mine": true, "hull": digger}]), {})
	var unarmed := Flight.new()
	unarmed.rockets_max = 0
	unarmed.hellfires_max = 0
	for case: Array in [["helicopter, rockets and missiles", Flight.new(), [0.5, 1.0]], ["transport helicopter", unarmed, []], ["launcher", Launcher.new(), [0.25]], ["guns", Guns.new(), [0.5]], ["missiles all fired", Missiles.new(), [0.0]], ["crew only", Node.new(), []]]:
		var carrier := Hull.new()
		carrier.add_child(case[1])
		_equal(case[0], _loads({"mine": true, "sq": null, "hull": carrier}), case[2])
		carrier.free()
	var truck := Hull.new()
	truck.ammo = Truck.new()
	truck.add_child(truck.ammo)
	_equal("ammunition truck, its crates", _loads({"mine": true, "sq": null, "hull": truck}), [0.25])
	truck.ammo.stock = 0.0
	_equal("ammunition truck with nothing left to hand out", _loads({"mine": true, "sq": null, "hull": truck}), [0.0])
	truck.free()
	var utility := Hull.new()
	utility.crates = Crates.new()
	utility.add_child(utility.crates)
	_equal("utility vehicle, its crates", _loads({"mine": true, "sq": null, "hull": utility}), [0.25])
	utility.hull_ammo = Store.new()
	utility.hull_ammo.left = 0.5
	_equal("armoured truck, its gun and then its crates", _loads({"mine": true, "sq": null, "hull": utility}), [0.5, 0.25])
	_equal("only the crates are for others", Ammo.cargo_of({"mine": true, "sq": null, "hull": utility}), [0.25])
	_equal("what is for others has its own colour", Ammo.Bar.tint_of(0.25, true, Ammo.chosen_look()), Modules.AMMO_COLOURS.verde)
	_equal("what the unit fires warns when it runs low", Ammo.Bar.tint_of(0.25, false, Ammo.chosen_look()), Ammo.WARNINGS.naranja_rojo[0])
	utility.free()
	var gone := {"mine": true, "sq": squad, "hull": null}
	squad.free()
	_equal("squad just lost", _loads(gone), [])
	tank.hull_ammo.tows_max = 4
	_equal("vehicle out of missiles", _loads({"mine": true, "sq": null, "hull": tank}), [0.25, 0.0])
	tank.hull_ammo.shells = 6
	tank.hull_ammo.shells_max = 12
	_equal("cannon, big gun and missiles", _loads({"mine": true, "sq": null, "hull": tank}), [0.25, 0.5, 0.0])
	tank.free()
	digger.free()


func _how_it_looks() -> void:
	var usual := Ammo.chosen_look()
	_equal("as it comes: sand, orange, red and green", [usual.own, usual.low, usual.empty, usual.cargo, usual.extra], [Color(0.90, 0.80, 0.52), Color(0.96, 0.58, 0.20), Color(0.92, 0.28, 0.22), Color(0.36, 0.84, 0.74), 0.0])
	var tables := {"color_municion": Modules.AMMO_COLOURS, "color_avisos": Ammo.WARNINGS, "color_cajas": Modules.AMMO_COLOURS, "grosor": Ammo.EXTRA}
	for option: Dictionary in Modules.module(Modules.AMMO).look:
		_equal("every choice of %s can be drawn" % option.key, option.choices.keys(), tables[option.key].keys())
	Modules.put_setting(Modules.AMMO, "color_municion", "amarillo")
	Modules.put_setting(Modules.AMMO, "color_cajas", "rosa")
	Modules.put_setting(Modules.AMMO, "grosor", "gruesa")
	Modules.put_setting(Modules.AMMO, "en_el_mapa", "poca")
	var chosen := Ammo.chosen_look()
	_equal("what the player chooses", [chosen.own, chosen.cargo, chosen.extra], [Modules.AMMO_COLOURS.amarillo, Modules.AMMO_COLOURS.rosa, Ammo.EXTRA.gruesa])
	for extra: float in Ammo.EXTRA.values():
		for zoom: float in [1.0, 1.2, 1.312, 1.472, 1.6, 2.4]:  # full HD to 4K, near and far
			var room := Ammo.Bar.space(extra, 100.0 - Ammo.PLATE.y * zoom, zoom)
			var foot := 100.0 + (room.x + room.y - Ammo.PLATE.y) * zoom
			_equal("step %s at %s: whole pixels" % [extra, zoom], [is_equal_approx(room.y * zoom, roundf(room.y * zoom)), is_equal_approx(foot, roundf(foot))], [true, true])
			_equal("step %s at %s: clear of the frame of a selected unit" % [extra, zoom], foot <= 100.0 - zoom, true)
			_equal("step %s at %s: never over the strength line" % [extra, zoom], room.x >= 25.0 - 0.5 / zoom, true)
	for zoom: float in [1.312, 1.472, 1.6]:
		_equal("as thick at %s as at any other zoom" % zoom, Ammo.EXTRA.values().map(func(extra: float) -> float: return roundf(Ammo.Bar.space(extra, 0.0, zoom).y * zoom)), [2.0, 3.0, 4.0])
	Settings.put(Modules.AMMO, "color_municion", "no such colour")
	_equal("a colour that does not exist is the usual one", Ammo.chosen_look().own, Modules.AMMO_COLOURS.arena)
	Modules.usual_look(Modules.AMMO)
	_equal("back to how it came", Ammo.chosen_look(), usual)
	_equal("where it shows is left as chosen", Modules.setting(Modules.AMMO, "en_el_mapa"), "poca")
	Modules.put_setting(Modules.AMMO, "en_el_mapa", "siempre")


func _loads(entry: Dictionary) -> Array:
	return Ammo.loads_of(entry)


func _where_it_shows() -> void:
	var squad := Squad.new()
	root.add_child(squad)
	var command := Node.new()
	command.name = "Command"
	var game := Node.new()
	game.name = "Main"
	game.add_child(command)
	var roster := Roster.new()
	roster.name = "UnitRoster"
	var marks := Marks.new()
	marks.name = "UnitMarks"
	command.add_child(roster)
	command.add_child(marks)
	root.add_child(game)
	for place: Node in [roster, marks]:
		var plate := Plate.new()
		plate.e = {"mine": true, "sq": squad, "hull": null}
		place.add_child(plate)
	roster._items = roster.get_children()
	marks._nodes = {1: marks.get_child(0)}
	var ammo := Ammo.new()
	root.add_child(ammo)
	# what is chosen for the list and for the map, the ammunition left, and where it shows
	for case: Array in [
		["", "", 1.0, [true, true]],
		["siempre", "nunca", 1.0, [true, false]],
		["nunca", "siempre", 1.0, [false, true]],
		["poca", "poca", 1.0, [false, false]],
		["poca", "poca", 0.3, [true, true]],
		["nunca", "nunca", 0.1, [false, false]],
		["siempre", "siempre", 0.0, [true, true]],
	]:
		if case[0] != "":
			Settings.put("municion", "en_la_lista", case[0])
			Settings.put("municion", "en_el_mapa", case[1])
		squad.left = case[2]
		for turn in 2:  # one for the list and one for the map
			ammo._process(1.0)
		await process_frame
		_equal("list %s, map %s, %s left" % case.slice(0, 3), _bars(roster, marks), case[3])
	ammo.queue_free()
	await process_frame
	await process_frame
	_equal("switched off", _bars(roster, marks), [false, false])


func _bars(roster: Node, marks: Node) -> Array:
	return [roster.get_child(0).has_node("DefiladeEsAmmo"), marks.get_child(0).has_node("DefiladeEsAmmo")]


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
