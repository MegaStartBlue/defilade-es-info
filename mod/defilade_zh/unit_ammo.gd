extends Node
## A line with the ammunition left inside the icon of each of the player's own units: in the list at the top left and on the map.
## The amount is the game's own figure, the one its unit card shows. Nothing of the enemy or of an ally is read.

const _MODULES := preload("modules.gd")
const LIST := ^"Main/Command/UnitRoster"
const MARKS := ^"Main/Command/UnitMarks"
const REFRESH := 0.25
const NONE: Array[float] = []
## What a soldier may serve: where the game keeps it, what is left and its full load.
const TEAM_WEAPONS := [["mortar_team", "rounds", "ROUNDS"], ["atgm_team", "missiles", "MISSILES"], ["drone_op", "drones_left", "DRONES"]]
const HALF := 0.5
const LITTLE := 0.2
const PLATE := Vector2(44, 30)  # the game's unit plate
const BAR := &"DefiladeEsAmmo"
const IN_LIST := Vector2.ZERO  # its corner is the plate's
const IN_LIST_THICKNESS := 2.25
const ON_MAP := Vector2(-22, -30)  # from the middle of the plate's lower edge
const ON_MAP_THICKNESS := 2.0  # less than this is a single pixel when the view is far

var _wait := 0.0


## A line inside the plate, right under the game's strength line and as long as it. It empties like that one.
## A unit with several kinds of ammunition has the line in as many parts, the main weapon first.
class Bar extends Node2D:
	const INSET := 5.0
	const TOP := 26.75
	const DIGIT := 6.5  # the head count of a squad stands to the left of both lines
	const AFTER_COUNT := 4.0
	const GAP := 2.0
	const REST := Color(1.0, 1.0, 1.0, 0.2)  # the part that has been spent, as in the strength line
	const ALL_SPENT := Color(0.92, 0.28, 0.22, 0.3)  # nothing left: a dark hollow, never to be taken for a full line
	const TIP := 2.0
	const PLENTY := Color(0.90, 0.80, 0.52)
	const LOW := Color(0.96, 0.58, 0.20)
	const EMPTY := Color(0.92, 0.28, 0.22)
	var thickness := 1.0
	var loads: Array[float] = []:
		set(value):
			if value != loads:
				loads = value
				queue_redraw()
	var digits := 0:
		set(value):
			if value != digits:
				digits = value
				queue_redraw()

	## Where the strength line of the game starts.
	static func start(count_digits: int) -> float:
		return INSET + (count_digits * DIGIT + AFTER_COUNT if count_digits > 0 else 0.0)

	## The last rounds are still seen, but never as more than a third of the part.
	static func filled(length: float, left: float) -> float:
		return maxf(length * left, minf(TIP, length / 3.0))

	func _draw() -> void:
		var from := start(digits)
		var length := (PLATE.x - INSET - from - GAP * (loads.size() - 1)) / loads.size()
		for i in loads.size():
			var room := Rect2(from + i * (length + GAP), TOP, length, thickness)
			var tint := EMPTY if loads[i] <= LITTLE else LOW if loads[i] <= HALF else PLENTY
			draw_rect(room, REST if loads[i] > 0.0 else ALL_SPENT)
			if loads[i] > 0.0:
				draw_rect(Rect2(room.position, Vector2(filled(length, loads[i]), thickness)), tint)


func _ready() -> void:
	name = "DefiladeEsUnitAmmo"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	_show(_plates_in_list(), "en_la_lista", IN_LIST, IN_LIST_THICKNESS)
	_show(_plates_on_map(), "en_el_mapa", ON_MAP, ON_MAP_THICKNESS)


func _show(plates: Array, setting: String, place: Vector2, thickness: float) -> void:
	var when: String = _MODULES.setting(_MODULES.AMMO, setting)
	for plate: Node in plates:
		var loads := neediest(_entries(plate))
		var shown: bool = when == "siempre" or (when == "poca" and not loads.is_empty() and loads.min() <= HALF)
		_put(plate, loads if shown else NONE, place, thickness)


## Switching the module off takes every bar away.
func _exit_tree() -> void:
	for plate: Node in _plates_in_list() + _plates_on_map():
		_put(plate, NONE, Vector2.ZERO, 0.0)


## What is left of each kind of ammunition, from 0 to 1, the main weapon first and missiles last.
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
	return loads


## The game's figure for a squad is that of its rifles: team weapons, drones and shoulder rockets are counted apart.
static func _add_squad(loads: Array[float], squad: Node, men: Array) -> void:
	var alive := men.filter(func(man: Variant) -> bool: return is_instance_valid(man) and not man.get("dead"))
	for kind: Array in TEAM_WEAPONS:
		var weapons := {}  # all the crew of a weapon point to the same one
		for man: Node in alive:
			if is_instance_valid(man.get(kind[0])):
				weapons[man.get(kind[0])] = true
		_add_sum(loads, weapons.keys().map(func(weapon: Object) -> Array: return [weapon.get(kind[1]), weapon.get(kind[2])]))
	_add(loads, squad.ammo_state(), 1.0)
	_add_sum(loads, alive.map(func(man: Node) -> Array: return [man.get("rockets"), man.cls.get("rockets") if man.get("cls") is Object else null]))


## Several of the same kind, each with what is left and its full load, are one part of the line.
static func _add_sum(loads: Array[float], counts: Array) -> void:
	var left := 0
	var full := 0
	for count: Array in counts:
		if count[0] is int and count[1] is int:
			left += count[0]
			full += count[1]
	_add(loads, left, full)


## Helicopters, launchers, artillery and air defence keep the count in the weapon they carry.
static func _add_weapons(loads: Array[float], hull: Node) -> void:
	for weapon: Node in hull.get_children():
		_add(loads, weapon.get("rockets"), weapon.get("rockets_max"))
		_add(loads, weapon.get("hellfires"), weapon.get("hellfires_max"))
		_add(loads, weapon.get("rounds"), _full_load(weapon))


static func _add(loads: Array[float], left: Variant, full: Variant) -> void:
	if (left is int or left is float) and (full is int or full is float) and full > 0:
		loads.append(clampf(float(left) / full, 0.0, 1.0))


static func _full_load(weapon: Node) -> Variant:
	if weapon.has_method("full_rounds"):
		return weapon.call("full_rounds")
	var most: Variant = weapon.get("max_rounds")
	var rails: Variant = weapon.get("_rails")
	return rails.size() if most == null and rails is Array else most


## A plate that stands for several units shows the one that needs ammunition most.
static func neediest(entries: Array) -> Array[float]:
	var most: Array[float] = []
	for entry: Variant in entries:
		var loads := loads_of(entry) if entry is Dictionary else NONE
		if not loads.is_empty() and (most.is_empty() or loads.min() < most.min()):
			most = loads
	return most


func _entries(plate: Node) -> Array:
	var found := [plate.get("e")]
	for group: String in ["units", "crowd"]:
		if plate.get(group) is Array:
			found.append_array(plate.get(group))
	return found


func _plates_in_list() -> Array:
	var list := get_tree().root.get_node_or_null(LIST)
	var items: Variant = list.get("_items") if list != null else null
	return items.filter(is_instance_valid) if items is Array else []


func _plates_on_map() -> Array:
	var marks := get_tree().root.get_node_or_null(MARKS)
	var nodes: Variant = marks.get("_nodes") if marks != null else null
	return nodes.values().filter(is_instance_valid) if nodes is Dictionary else []


static func _digits(entry: Dictionary) -> int:
	return str(entry.get("count", 0)).length() if entry.get("sq") != null else 0


func _put(plate: Node, loads: Array[float], place: Vector2, thickness: float) -> void:
	var bar := plate.get_node_or_null(NodePath(BAR)) as Bar
	if loads.is_empty():
		if bar != null:
			bar.queue_free()
		return
	if bar == null:
		bar = Bar.new()
		bar.name = BAR
		bar.position = place
		bar.thickness = thickness
		plate.add_child(bar)
	bar.loads = loads
	bar.digits = _digits(plate.get("e"))
