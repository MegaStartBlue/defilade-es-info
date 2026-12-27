extends SceneTree
## Ammunition bars: whose units get one, how much it shows and where.

const Ammo := preload("res://defilade_zh/unit_ammo.gd")
const Settings := preload("res://defilade_zh/mod_settings.gd")

var _failed := 0


class Squad extends Node:
	var left := 1.0
	func ammo_state() -> float:
		return left


class Store extends RefCounted:
	var left := 1.0
	func main_frac() -> float:
		return left


class Hull extends Node:
	var hull_ammo: Variant = null


class Plate extends Node2D:
	var e := {}
	var units := []


class Marks extends CanvasLayer:
	var _nodes := {}


class Roster extends CanvasLayer:
	var _items := []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_whose_and_how_much()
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
	_equal("squad", Ammo.share_of({"mine": true, "sq": squad, "hull": null}), 0.4)
	_equal("vehicle", Ammo.share_of({"mine": true, "sq": null, "hull": tank}), 0.25)
	_equal("carries none", Ammo.share_of({"mine": true, "sq": null, "hull": digger}), Ammo.NO_AMMO)
	_equal("not the player's", Ammo.share_of({"mine": false, "sq": squad}), Ammo.NO_AMMO)
	_equal("a group shows its worst", Ammo.lowest([{"mine": true, "sq": squad}, {"mine": true, "hull": tank}, {"mine": true, "hull": digger}]), 0.25)
	var gone := {"mine": true, "sq": squad, "hull": null}
	squad.free()
	_equal("squad just lost", Ammo.share_of(gone), Ammo.NO_AMMO)
	tank.free()
	digger.free()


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
	for case: Array in [["usual", null, 0.1, [true, false]], ["always", "siempre", 1.0, [true, true]], ["low only, full", "poca", 1.0, [true, false]], ["low only, low", "poca", 0.3, [true, true]], ["never", "nunca", 0.1, [true, false]]]:
		if case[1] != null:
			Settings.put("municion", "en_el_mapa", case[1])
		squad.left = case[2]
		ammo._process(1.0)
		await process_frame
		_equal(case[0], _bars(roster, marks), case[3])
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
