extends Node
## A line with the ammunition left inside the icon of each of the player's own units: in the list at the top left and on the map.
## The amount is the game's own figure, the one its unit card shows. Nothing of the enemy or of an ally is read.

const _MODULES := preload("modules.gd")
const LIST := ^"Main/Command/UnitRoster"
const MARKS := ^"Main/Command/UnitMarks"
const REFRESH := 0.125  # the list and the map take turns, so that a big army never costs both at once
const NONE: Array[float] = []
## What a soldier may serve: where the game keeps it, what is left and its full load.
const TEAM_WEAPONS := [["mortar_team", "rounds", "ROUNDS"], ["atgm_team", "missiles", "MISSILES"], ["drone_op", "drones_left", "DRONES"]]
const HALF := 0.5
const LITTLE := 0.2
const PLATE := Vector2(44, 30)  # the game's unit plate
## The warnings are measured to be told apart; the second pair, by colour-blind players too.
const WARNINGS := {"naranja_rojo": [Color(0.96, 0.58, 0.20), Color(0.92, 0.28, 0.22)], "daltonicos": [Color(0.80, 0.45, 0.05), Color(0.60, 0.25, 0.90)]}
const EXTRA := {"fina": -1.0, "normal": 0.0, "gruesa": 1.0}  # steps of a whole pixel, so that each one is seen at any zoom
const BAR := &"DefiladeEsAmmo"
const IN_LIST := Vector2.ZERO  # its corner is the plate's
const ON_MAP := Vector2(-22, -30)  # from the middle of the plate's lower edge

var _wait := 0.0
var _map_next := false


## A line along the foot of the plate, under the strength line and the figures of the game, equally long in every icon.
## A unit with several kinds of ammunition has the line in as many parts, the main weapon first.
## The crates it carries for others come last and in their own colour.
class Bar extends Node2D:
	const INSET := 5.0
	const FOOT := 28.25  # the frame of a selected unit starts at 29
	const THICKNESS := 1.75
	const GAP := 2.0
	const REST := Color(1.0, 1.0, 1.0, 0.2)  # the part that has been spent, as in the strength line
	const HOLLOW := 0.3  # nothing left: a dark hollow, never to be taken for a full line
	const TIP := 2.0
	var loads: Array[float] = []:
		set(value):
			if value != loads:
				loads = value
				queue_redraw()
	var look := {}:
		set(value):
			if value != look:
				look = value
				queue_redraw()
	var zoom := 1.0:  # that of the plate: the line is measured again when it changes
		set(value):
			if not is_equal_approx(value, zoom):
				zoom = value
				queue_redraw()
	var cargo_parts := 0:  # how many of the last parts are for others
		set(value):
			if value != cargo_parts:
				cargo_parts = value
				queue_redraw()

	## The last rounds are still seen, but never as more than a third of the part.
	static func filled(length: float, left: float) -> float:
		return maxf(length * left, minf(TIP, length / 3.0))

	static func tint_of(left: float, for_others: bool, chosen: Dictionary) -> Color:
		if for_others:
			return chosen.cargo
		return chosen.empty if left <= LITTLE else chosen.low if left <= HALF else chosen.own

	## Where the line starts and how thick it is: it grows upwards, its foot stays clear of the frame.
	## In whole pixels of the screen, or it would gain and lose one while the map zooms. "top" is where the plate starts there.
	static func space(extra: float, top: float, zoom: float) -> Vector2:
		var foot := roundf(top + FOOT * zoom)
		var height := maxf(ceilf(THICKNESS * zoom - 0.25) + extra * maxf(1.0, roundf(zoom / 2.0)), 1.0)
		return Vector2((foot - height - top) / zoom, height / zoom)

	func _draw() -> void:
		if loads.is_empty() or look.is_empty():
			return
		var on_screen := get_viewport().get_final_transform() * get_global_transform_with_canvas()
		var line := space(look.extra, on_screen.origin.y, on_screen.get_scale().y)
		var length := (PLATE.x - 2.0 * INSET - GAP * (loads.size() - 1)) / loads.size()
		for i in loads.size():
			var room := Rect2(INSET + i * (length + GAP), line.x, length, line.y)
			draw_rect(room, REST if loads[i] > 0.0 else Color(look.empty, HOLLOW))
			if loads[i] > 0.0:
				draw_rect(Rect2(room.position, Vector2(filled(length, loads[i]), line.y)), tint_of(loads[i], i >= loads.size() - cargo_parts, look))


func _ready() -> void:
	name = "DefiladeEsUnitAmmo"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	if _map_next:
		_show(_plates_on_map().filter(func(plate: Node) -> bool: return plate.is_visible_in_tree()), "en_el_mapa", ON_MAP)
	else:
		_show(_plates_in_list(), "en_la_lista", IN_LIST)
	_map_next = not _map_next


func _show(plates: Array, setting: String, place: Vector2) -> void:
	var when: String = _MODULES.setting(_MODULES.AMMO, setting)
	var look := chosen_look()
	for plate: Node in plates:
		var entry := neediest(_entries(plate)) if when != "nunca" else {}
		var loads := loads_of(entry)
		var shown: bool = when == "siempre" or (when == "poca" and not loads.is_empty() and loads.min() <= HALF)
		_put(plate, loads if shown else NONE, place, cargo_of(entry).size(), look)


static func chosen_look() -> Dictionary:
	var warnings: Array = WARNINGS[_MODULES.setting(_MODULES.AMMO, "color_avisos")]
	return {
		"own": _MODULES.AMMO_COLOURS[_MODULES.setting(_MODULES.AMMO, "color_municion")], "low": warnings[0], "empty": warnings[1],
		"cargo": _MODULES.AMMO_COLOURS[_MODULES.setting(_MODULES.AMMO, "color_cajas")], "extra": EXTRA[_MODULES.setting(_MODULES.AMMO, "grosor")],
	}


## Icons as the player will see them, each with what it stands for, for the page where the look is chosen.
func sample() -> Array:
	const LIFE := Color(0.34, 0.65, 0.98)
	const ZOOM := 2.5
	var shown := []
	for example: Array in [["Llena", [1.0], 0], ["Poca", [0.45], 0], ["Casi nada", [0.15], 0], ["Agotada", [0.0], 0], ["Propia y cajas", [0.8, 0.6], 1]]:
		var icon := Control.new()
		icon.custom_minimum_size = PLATE * ZOOM
		var plate := ColorRect.new()
		plate.color = Color(0.09, 0.09, 0.09)
		plate.size = PLATE
		plate.scale = Vector2.ONE * ZOOM
		icon.add_child(plate)
		var life := ColorRect.new()
		life.color = LIFE
		life.position = Vector2(Bar.INSET, 23.25)
		life.size = Vector2(PLATE.x - 2.0 * Bar.INSET, 2.0)
		plate.add_child(life)
		var bar := Bar.new()
		bar.look = chosen_look()
		bar.cargo_parts = example[2]
		bar.loads.assign(example[1])
		plate.add_child(bar)
		shown.append([icon, example[0]])
	return shown


## Switching the module off takes every bar away.
func _exit_tree() -> void:
	for plate: Node in _plates_in_list() + _plates_on_map():
		_put(plate, NONE, Vector2.ZERO)


## What is left of each kind of ammunition, from 0 to 1, the main weapon first, then missiles, and the crates for others last.
## The machine gun of a tank is left out: it hardly ever runs dry and would halve the line of the gun.
## Empty for a unit that is not the player's, carries none or whose figures cannot be read.
static func loads_of(entry: Dictionary) -> Array[float]:
	var loads: Array[float] = []
	if not entry.get("mine", false):
		return loads
	var squad: Variant = entry.get("sq")
	var hull: Variant = entry.get("hull")
	if is_instance_valid(squad) and squad.has_method("ammo_state"):
		_add_squad(loads, squad, entry.get("men", []))
	elif is_instance_valid(hull):
		var store: Variant = hull.get("hull_ammo")
		if is_instance_valid(store) and store.has_method("main_frac"):
			_add(loads, store.main_frac(), 1.0)
			if store.get("tows_max") is int and store.get("tows_max") > 0:  # the BMP-3 has a big gun besides its cannon
				_add(loads, store.get("shells"), store.get("shells_max"))
			_add(loads, store.get("tows"), store.get("tows_max"))
		else:
			_add_weapons(loads, hull)
	loads.append_array(cargo_of(entry))
	return loads


## The game's figure for a squad is that of its rifles: team weapons, drones and shoulder rockets are counted apart.
## As in that figure, what a wounded soldier carries does not count: nobody can fire it.
static func _add_squad(loads: Array[float], squad: Node, men: Array) -> void:
	var alive := men.filter(func(man: Variant) -> bool: return is_instance_valid(man) and not man.get("dead"))
	for kind: Array in TEAM_WEAPONS:
		var weapons := {}  # all the crew of a weapon point to the same one
		for man: Node in alive:
			var weapon: Variant = man.get(kind[0])
			if is_instance_valid(weapon):
				weapons[weapon] = weapons.get(weapon, false) or _can_fight(man)
		_add_sum(loads, weapons.keys().map(func(weapon: Object) -> Array: return [weapon.get(kind[1]), weapon.get(kind[2]), weapons[weapon]]))
	_add(loads, squad.ammo_state(), 1.0)
	_add_sum(loads, alive.map(func(man: Node) -> Array: return [man.get("rockets"), man.cls.get("rockets") if man.get("cls") is Object else null, _can_fight(man)]))


static func _can_fight(man: Node) -> bool:
	return man.get("downed") != true


## Several of the same kind, each with what is left, its full load and whether anybody can fire it, are one part of the line.
## When nobody can, that part is empty.
static func _add_sum(loads: Array[float], counts: Array) -> void:
	var left := 0
	var full := 0
	var out_of_action := 0
	for count: Array in counts:
		if not (count[0] is int and count[1] is int):
			continue
		if count[2]:
			left += count[0]
			full += count[1]
		else:
			out_of_action += count[1]
	_add(loads, left, full if full > 0 else out_of_action)


## Helicopters, launchers, artillery and air defence keep the count in the weapon they carry.
static func _add_weapons(loads: Array[float], hull: Node) -> void:
	for weapon: Node in hull.get_children():
		_add(loads, weapon.get("rockets"), weapon.get("rockets_max"))
		_add(loads, weapon.get("hellfires"), weapon.get("hellfires_max"))
		_add(loads, weapon.get("rounds"), _full_load(weapon))


## The crates a vehicle hands out to others: those of the ammunition truck, and those that carriers and utility vehicles take along.
static func cargo_of(entry: Dictionary) -> Array[float]:
	var loads: Array[float] = []
	var hull: Variant = entry.get("hull")
	if not entry.get("mine", false) or not is_instance_valid(hull):
		return loads
	var truck: Variant = hull.get("ammo")
	if is_instance_valid(truck) and truck.has_method("stock_max"):
		_add(loads, truck.get("stock"), truck.call("stock_max"))
	var crates: Variant = hull.get("crates")
	if is_instance_valid(crates):
		_add(loads, crates.get("stock"), crates.get("cap"))
	return loads


static func _add(loads: Array[float], left: Variant, full: Variant) -> void:
	if (left is int or left is float) and (full is int or full is float) and full > 0:
		loads.append(clampf(float(left) / full, 0.0, 1.0))


static func _full_load(weapon: Node) -> Variant:
	if weapon.has_method("full_rounds"):
		return weapon.call("full_rounds")
	var most: Variant = weapon.get("max_rounds")
	var rails: Variant = weapon.get("_rails")
	return rails.size() if most == null and rails is Array else most


## A plate that stands for several units shows the one that needs ammunition most. Empty when none carries any.
static func neediest(entries: Array) -> Dictionary:
	var most := {}
	var least := INF
	for entry: Variant in entries:
		var loads := loads_of(entry) if entry is Dictionary else NONE
		if not loads.is_empty() and loads.min() < least:
			most = entry
			least = loads.min()
	return most


static func _entries(plate: Object) -> Array:
	var found := [plate.get("e")]
	for group: String in ["units", "crowd"]:
		if plate.get(group) is Array:
			found.append_array(plate.get(group).map(func(other: Variant) -> Variant: return other.get("e") if is_instance_valid(other) else other))  # on the map they are plates
	return found


func _plates_in_list() -> Array:
	var list := get_tree().root.get_node_or_null(LIST)
	var items: Variant = list.get("_items") if list != null else null
	return items.filter(is_instance_valid) if items is Array else []


func _plates_on_map() -> Array:
	var marks := get_tree().root.get_node_or_null(MARKS)
	var nodes: Variant = marks.get("_nodes") if marks != null else null
	return nodes.values().filter(is_instance_valid) if nodes is Dictionary else []


func _put(plate: Node, loads: Array[float], place: Vector2, cargo_parts := 0, look := {}) -> void:
	var bar := plate.get_node_or_null(NodePath(BAR)) as Bar
	if loads.is_empty():
		if bar != null:
			bar.queue_free()
		return
	if bar == null:
		bar = Bar.new()
		bar.name = BAR
		bar.position = place
		plate.add_child(bar)
	bar.zoom = bar.get_global_transform_with_canvas().get_scale().y
	bar.look = look
	bar.cargo_parts = cargo_parts
	bar.loads = loads
