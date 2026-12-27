extends Node
## A thin bar with the ammunition left under each of the player's own units: in the list at the top left and, if chosen, on the map.
## The amount is the game's own figure, the one its unit card shows. Nothing of the enemy or of an ally is read.

const _MODULES := preload("modules.gd")
const LIST := ^"Main/Command/UnitRoster"
const MARKS := ^"Main/Command/UnitMarks"
const REFRESH := 0.25
const NO_AMMO := -1.0  # a unit that carries none, such as a digger
const HALF := 0.5
const LITTLE := 0.2
const PLATE := Vector2(44, 30)  # the game's unit plate
const BAR := &"DefiladeEsAmmo"
const IN_LIST := Vector2(0, 32)  # from the plate's corner
const ON_MAP := Vector2(-22, 2)  # from the middle of the plate's lower edge

var _wait := 0.0


class Bar extends Node2D:
	const HEIGHT := 3.0
	const INSET := 5.0
	const BACK := Color(0, 0, 0, 0.65)
	const PLENTY := Color(0.90, 0.80, 0.52)
	const LOW := Color(0.96, 0.58, 0.20)
	const EMPTY := Color(0.92, 0.28, 0.22)
	var share := NO_AMMO:
		set(value):
			if value != share:
				share = value
				queue_redraw()

	func _draw() -> void:
		var room := Rect2(INSET, 0, PLATE.x - INSET * 2.0, HEIGHT)
		draw_rect(room.grow(1.0), BACK)
		if share <= 0.0:
			draw_rect(room, EMPTY, false, 1.0)
		else:
			draw_rect(Rect2(room.position, Vector2(maxf(room.size.x * share, 1.0), HEIGHT)), EMPTY if share <= LITTLE else LOW if share <= HALF else PLENTY)


func _ready() -> void:
	name = "DefiladeEsUnitAmmo"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	var on_map: String = _MODULES.setting(_MODULES.AMMO, "en_el_mapa")
	for plate: Node in _plates_in_list():
		_put(plate, lowest(_entries(plate)), IN_LIST)
	for plate: Node in _plates_on_map():
		var share := lowest(_entries(plate))
		_put(plate, share if on_map == "siempre" or (on_map == "poca" and share <= HALF) else NO_AMMO, ON_MAP)


## Switching the module off takes every bar away.
func _exit_tree() -> void:
	for plate: Node in _plates_in_list() + _plates_on_map():
		_put(plate, NO_AMMO, Vector2.ZERO)


## 0 to 1, or NO_AMMO for a unit that is not the player's, carries none or whose figure cannot be read.
static func share_of(entry: Dictionary) -> float:
	if not entry.get("mine", false):
		return NO_AMMO
	var squad: Variant = entry.get("sq")
	if is_instance_valid(squad) and squad.has_method("ammo_state"):
		return _share(squad.ammo_state())
	var hull: Variant = entry.get("hull")
	if is_instance_valid(hull):
		var store: Variant = hull.get("hull_ammo")
		if is_instance_valid(store) and store.has_method("main_frac"):
			return _share(store.main_frac())
	return NO_AMMO


static func _share(amount: Variant) -> float:
	return clampf(amount, 0.0, 1.0) if amount is float or amount is int else NO_AMMO


## A plate that stands for several units shows the one that needs ammunition most.
static func lowest(entries: Array) -> float:
	var least := NO_AMMO
	for entry: Variant in entries:
		var share := share_of(entry) if entry is Dictionary else NO_AMMO
		if share != NO_AMMO and (least == NO_AMMO or share < least):
			least = share
	return least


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


func _put(plate: Node, share: float, place: Vector2) -> void:
	var bar := plate.get_node_or_null(NodePath(BAR)) as Bar
	if share == NO_AMMO:
		if bar != null:
			bar.queue_free()
		return
	if bar == null:
		bar = Bar.new()
		bar.name = BAR
		bar.position = place
		plate.add_child(bar)
	bar.share = share
