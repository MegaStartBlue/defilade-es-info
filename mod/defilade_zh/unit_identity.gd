extends Node
## Tells at a glance whose each unit on the map is: the player's own, an ally's or an enemy's.
## The shape round the icon says the side; the colour is still that of the player who leads the unit.
## Only icons that the game already shows are framed, so nothing about the enemy is given away.

const _MODULES := preload("modules.gd")
const MARKS := ^"Main/Command/UnitMarks"
const REFRESH := 0.1
const PLATE := Vector2(44, 30)  # the game's unit plate
const CUT := 8.0  # its missing corner, at the top right
const ON_MAP := Vector2(-22, -30)  # from the middle of the plate's lower edge
const FRAME := &"DefiladeEsIdentity"
const TINT := &"DefiladeEsIdentityTint"
const THICKNESS := {"fino": 0.7, "normal": 1.0, "grueso": 1.4}
const SWITCHES := {Side.OWN: "marcar_propias", Side.ALLY: "marcar_aliadas", Side.ENEMY: "marcar_enemigas"}
## How much of the unit's colour fills the plate.
const SELECTED_FILL := {"esquinas": 0.3, "halo": 0.3, "fondo": 0.45, "fondo_vivo": 0.75}
const ENEMY_FILL := {"fondo": 0.28, "barras": 0.38}

const APART := 0.45  # least distance between the colours of the enemy and of the player's side
const BRIGHTEST_FILL := 0.35  # a lighter plate would hide its white icon

enum Side { OWN, ALLY, ENEMY }

var _wait := 0.0


## The shape round the plate. It leaves room for what the game puts on two of its corners: the control group and the warning dot.
class Frame extends Node2D:
	const LEAST := 1.5  # pixels on the screen: thinner than this a line flickers while the map moves
	const HALO_STEPS := 6
	const NUMBER_END := 8.0  # the group number covers the corner up to here
	const DOT_START := 35.0
	const DOT_END := 9.5
	const CLEAR_OF_DOT := 4.0  # from here outwards a corner fits round the dot
	var mark := {}:
		set(value):
			if value != mark:
				mark = value
				queue_redraw()
	var look := {}:
		set(value):
			if value != look:
				look = value
				queue_redraw()
	var zoom := 1.0:
		set(value):
			if not is_equal_approx(value, zoom):
				zoom = value
				queue_redraw()

	## The outline of the plate, "away" from its edge. It starts in the middle of a side: a line that starts in a corner leaves it cut.
	static func outline(away: float) -> PackedVector2Array:
		var slant := away * tan(PI / 8.0)
		var middle := Vector2(-away, PLATE.y / 2.0)
		return PackedVector2Array([
			middle, Vector2(-away, -away), Vector2(PLATE.x - CUT + slant, -away), Vector2(PLATE.x + away, CUT - slant),
			PLATE + Vector2(away, away), Vector2(-away, PLATE.y + away), middle,
		])

	## The outline in as many strokes as the corners in use leave.
	static func strokes(away: float, numbered: bool, warned: bool) -> Array[PackedVector2Array]:
		var edge := outline(away)
		var after_number := Vector2(NUMBER_END, -away)
		var before_number := Vector2(-away, NUMBER_END)
		var before_dot := Vector2(DOT_START, -away)
		var after_dot := Vector2(PLATE.x + away, DOT_END)
		if numbered and warned:
			return [PackedVector2Array([after_number, before_dot]), PackedVector2Array([after_dot, edge[4], edge[5], before_number])]
		if numbered:
			return [PackedVector2Array([after_number, edge[2], edge[3], edge[4], edge[5], before_number])]
		if warned:
			return [PackedVector2Array([after_dot, edge[4], edge[5], edge[1], before_dot])]
		return [edge]

	## Cut like the plate, or square when the warning dot is in the cut.
	static func top_right(away: float, warned: bool) -> PackedVector2Array:
		var from := Vector2(30, -away)
		var to := Vector2(PLATE.x + away, 13)
		if warned:
			return PackedVector2Array([from, Vector2(to.x, from.y), to])
		var edge := outline(away)
		return PackedVector2Array([from, edge[2], edge[3], to])

	static func thickness(wanted: float, step: float, shown_at: float) -> float:
		return maxf(wanted * step, LEAST / maxf(shown_at, 0.01))

	func _draw() -> void:
		if mark.is_empty() or look.is_empty():
			return
		match mark.side:
			Side.OWN:
				_draw_own(mark.colour.lerp(Color.WHITE, 0.25), mark.colour.lerp(Color.WHITE, 0.4))
			Side.ALLY:
				_draw_ally(mark.colour)
			Side.ENEMY:
				_draw_enemy(look.enemy)

	func _draw_own(colour: Color, bright: Color) -> void:
		if not mark.selected:
			if look.own_shape == "esquinas":
				_corners(0.6, 2.6, colour)
			else:
				_all_round(0.6, 2.4, colour)
			return
		match look.selected_shape:
			"halo":
				for step in HALO_STEPS:
					_all_round(3.0 + step * 0.9, 1.4, Color(colour, 0.5 - step * 0.08))
				_all_round(1.2, 3.6, bright)
			"fondo", "fondo_vivo":
				_all_round(1.0, 3.2, bright)
			_:
				_all_round(0.6, 2.4, colour)
				_corners(4.0, 2.4, Color.WHITE)

	func _draw_ally(colour: Color) -> void:
		var width := thickness(3.5, look.step, zoom)
		if look.ally_shape == "barra_abajo":
			draw_rect(Rect2(0, PLATE.y - 0.5, PLATE.x, width + 0.5), colour, true, -1.0, true)
			return
		if look.ally_shape == "barra_borde":
			_all_round(0.2, 1.3, Color(colour, 0.7))
		draw_rect(Rect2(-width, 0, width + 0.5, PLATE.y), colour, true, -1.0, true)

	func _draw_enemy(colour: Color) -> void:
		match look.enemy_shape:
			"esquinas":
				_corners(0.8, 3.2, colour)
			"barras":
				var width := thickness(3.0, look.step, zoom)
				draw_rect(Rect2(-width, 0, width + 0.5, PLATE.y), colour, true, -1.0, true)
				draw_rect(Rect2(PLATE.x - 0.5, CUT, width + 0.5, PLATE.y - CUT), colour, true, -1.0, true)
			"recortado":
				_line([Vector2(-0.6, 15), Vector2(-0.6, 5), Vector2(5, -0.6), Vector2(36, -0.6), Vector2(44.6, 8), Vector2(44.6, 25), Vector2(39, 30.6), Vector2(5, 30.6), Vector2(-0.6, 25), Vector2(-0.6, 15)], 3.0, colour)
			_:
				_all_round(0.6, 2.4, colour)
				if look.enemy_shape == "puntas":
					_triangle(Vector2(-1.5, 10), Vector2(-4.5, 15), Vector2(-1.5, 20), colour)
					_triangle(Vector2(45.5, 12), Vector2(48.5, 17), Vector2(45.5, 22), colour)
				elif look.enemy_shape == "esquina":
					_triangle(Vector2(34.5, -1.7), Vector2(45.7, -1.7), Vector2(45.7, 9.5), colour)

	func _all_round(away: float, width: float, colour: Color) -> void:
		for stroke: PackedVector2Array in strokes(away, mark.numbered, mark.warned):
			draw_polyline(stroke, colour, thickness(width, look.step, zoom), true)

	func _corners(away: float, width: float, colour: Color) -> void:
		var edge := outline(away)
		if not mark.numbered:
			_line([Vector2(-away, 9), edge[1], Vector2(10, -away)], width, colour)
		if not mark.warned or away >= CLEAR_OF_DOT:
			_line(top_right(away, mark.warned), width, colour)
		_line([Vector2(PLATE.x + away, 21), edge[4], Vector2(34, PLATE.y + away)], width, colour)
		_line([Vector2(10, PLATE.y + away), edge[5], Vector2(-away, 21)], width, colour)

	func _line(points: PackedVector2Array, width: float, colour: Color) -> void:
		draw_polyline(points, colour, thickness(width, look.step, zoom), true)

	func _triangle(a: Vector2, b: Vector2, c: Vector2, colour: Color) -> void:
		draw_colored_polygon(PackedVector2Array([a, b, c]), colour)
		draw_polyline(PackedVector2Array([a, b, c, a]), colour, 0.5, true)


## Colour added to the dark of the plate: the icon stays white. The strength line keeps its own background, or its colour would change.
class Tint extends Node2D:
	const LINE_TOP := 22.6
	const LINE_FOOT := 25.8
	const LINE_START := 4.4
	const LINE_START_WITH_FIGURES := 16.0
	const LINE_END := 39.6
	const NUMBER := Vector2(7.2, 6.6)  # what the group number covers of the plate
	const DOT := Vector2(40, 3)
	const DOT_ROOM := 4.6  # its radius and its glow
	const DOT_STEPS := 8
	var colour := Color.BLACK:
		set(value):
			if value != colour:
				colour = value
				queue_redraw()
	var figures := false:
		set(value):
			if value != figures:
				figures = value
				queue_redraw()

	var numbered := false:
		set(value):
			if value != numbered:
				numbered = value
				queue_redraw()

	var warned := false:
		set(value):
			if value != warned:
				warned = value
				queue_redraw()

	func _init() -> void:
		var light := CanvasItemMaterial.new()
		light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = light

	## The plate above the strength line.
	static func area(without_number: bool, without_dot: bool) -> PackedVector2Array:
		var corner := [Vector2(0, NUMBER.y), NUMBER, Vector2(NUMBER.x, 0)] if without_number else [Vector2.ZERO]
		var cut := [Vector2(PLATE.x - CUT, 0), Vector2(PLATE.x, CUT)]
		if without_dot:
			cut = [cut[0]] + range(DOT_STEPS + 1).map(func(step: int) -> Vector2: return DOT + Vector2.from_angle(lerpf(TAU * 0.604, TAU * 0.146, step / float(DOT_STEPS))) * DOT_ROOM) + [cut[1]]
		return PackedVector2Array(corner + cut + [Vector2(PLATE.x, LINE_TOP), Vector2(0, LINE_TOP)])

	func _draw() -> void:
		var start := LINE_START_WITH_FIGURES if figures else LINE_START
		draw_colored_polygon(area(numbered, warned), colour)
		draw_rect(Rect2(0, LINE_TOP, start, PLATE.y - LINE_TOP), colour)
		draw_rect(Rect2(LINE_END, LINE_TOP, PLATE.x - LINE_END, PLATE.y - LINE_TOP), colour)
		draw_rect(Rect2(start, LINE_FOOT, LINE_END - start, PLATE.y - LINE_FOOT), colour)


func _ready() -> void:
	name = "DefiladeEsUnitIdentity"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	var look := chosen_look()
	for plate: Node in _plates():
		if plate.is_visible_in_tree():
			_put(plate, mark_of(_entry(plate), look), look, ON_MAP)


## Switching the module off leaves every icon as the game draws it.
func _exit_tree() -> void:
	for plate: Node in _plates():
		_put(plate, {}, {}, ON_MAP)


static func chosen_look() -> Dictionary:
	var chosen := func(key: String) -> Variant: return _MODULES.setting(_MODULES.IDENTITY, key)
	return {
		"shown": SWITCHES.keys().filter(func(side: Side) -> bool: return chosen.call(SWITCHES[side])),
		"own_shape": chosen.call("forma_propias"), "selected_shape": chosen.call("forma_seleccion"),
		"ally_shape": chosen.call("forma_aliadas"), "enemy_shape": chosen.call("forma_enemigas"),
		"own": _MODULES.AMMO_COLOURS.get(chosen.call("color_propias")), "ally": _MODULES.AMMO_COLOURS.get(chosen.call("color_aliadas")),
		"enemy": _MODULES.ENEMY_COLOURS[chosen.call("color_enemigas")], "step": THICKNESS[chosen.call("grosor")],
	}


## Whose the unit is, its colour and whether it is selected; empty when it gets no frame.
static func mark_of(entry: Dictionary, look: Dictionary) -> Dictionary:
	if not (entry.get("mine") is bool and entry.get("theirs") is bool and entry.get("col") is Color):
		return {}
	var side := Side.ENEMY if entry.theirs else Side.OWN if entry.mine else Side.ALLY
	if not side in look.shown:
		return {}
	var fixed: Variant = {Side.OWN: look.own, Side.ALLY: look.ally}.get(side)
	var colour: Color = fixed if fixed is Color else entry.col
	return {
		"side": side, "colour": colour if side == Side.ENEMY else _unlike(colour, look.enemy), "selected": side == Side.OWN and entry.get("held") == true,
		"numbered": side == Side.OWN and entry.get("key") is int and entry.key > 0, "warned": side != Side.ENEMY and entry.get("tone") is int and entry.tone > 0,
		"figures": entry.get("sq") != null or (entry.get("count") is int and entry.count > 1),
	}


## The same hue, lighter if it could be taken for the enemy's.
static func _unlike(colour: Color, enemy: Color) -> Color:
	var shade := colour
	for step in range(1, 9):
		if Vector3(shade.r, shade.g, shade.b).distance_to(Vector3(enemy.r, enemy.g, enemy.b)) >= APART:
			break
		shade = colour.lerp(Color.WHITE, step * 0.1)
	return shade


static func fill_of(mark: Dictionary, look: Dictionary) -> Color:
	var fill := Color.BLACK
	if mark.get("selected", false):
		fill = mark.colour * minf(SELECTED_FILL[look.selected_shape], BRIGHTEST_FILL / maxf(mark.colour.get_luminance(), 0.01))
	elif mark.get("side") == Side.ENEMY:
		fill = look.enemy * float(ENEMY_FILL.get(look.enemy_shape, 0.0))
	return Color(fill, 1.0)


## Icons merged on the map are drawn by the game from a summary of them all.
static func _entry(plate: Node) -> Dictionary:
	var merged: Variant = plate.get("show_e")
	if merged is Dictionary and not merged.is_empty():
		return merged
	var own: Variant = plate.get("e")
	return own if own is Dictionary else {}


func _plates() -> Array:
	var marks := get_tree().root.get_node_or_null(MARKS)
	var nodes: Variant = marks.get("_nodes") if marks != null else null
	return nodes.values().filter(is_instance_valid) if nodes is Dictionary else []


static func _put(plate: Node, mark: Dictionary, look: Dictionary, place: Vector2) -> void:
	var frame := plate.get_node_or_null(NodePath(FRAME)) as Frame
	var tint := plate.get_node_or_null(NodePath(TINT)) as Tint
	var fill := fill_of(mark, look)
	if tint != null and fill == Color.BLACK:
		tint.queue_free()
		tint.name = &"Gone"
	if mark.is_empty():
		if frame != null:
			frame.queue_free()
			frame.name = &"Gone"
		return
	if frame == null:
		frame = Frame.new()
		frame.name = FRAME
		frame.position = place
		plate.add_child(frame)
		plate.move_child(frame, 0)
	frame.zoom = frame.get_global_transform_with_canvas().get_scale().y * frame.get_viewport().get_final_transform().get_scale().y if frame.is_inside_tree() else 1.0
	frame.look = look
	frame.mark = mark
	if fill == Color.BLACK:
		return
	if tint == null or tint.name != TINT:
		tint = Tint.new()
		tint.name = TINT
		tint.position = place
		plate.add_child(tint)
		plate.move_child(tint, 0)  # under the ammunition line, which would lose its colour
	tint.figures = mark.figures
	tint.numbered = mark.numbered
	tint.warned = mark.warned
	tint.colour = fill


## Icons as the player will see them, for the page where the look is chosen.
func sample() -> Array:
	const ZOOM := 2.2
	var look := chosen_look()
	look.shown = SWITCHES.keys()
	var shown := []
	for example: Array in [
		["Tuya", {"mine": true, "theirs": false, "col": Color(0.26, 0.39, 0.85)}],
		["Seleccionada", {"mine": true, "theirs": false, "col": Color(0.26, 0.39, 0.85), "held": true}],
		["Aliado 1", {"mine": false, "theirs": false, "col": Color(0.24, 0.71, 0.29)}],
		["Aliado 2", {"mine": false, "theirs": false, "col": Color(1.0, 0.88, 0.10)}],
		["Enemigo 1", {"mine": false, "theirs": true, "col": Color(0.96, 0.51, 0.19)}],
		["Enemigo 2", {"mine": false, "theirs": true, "col": Color(0.96, 0.96, 0.94)}],
	]:
		var icon := Control.new()
		icon.custom_minimum_size = PLATE * ZOOM + Vector2(16, 20)
		var plate := SamplePlate.new()
		plate.life = example[1].col
		plate.scale = Vector2.ONE * ZOOM
		plate.position = Vector2(12, 12)
		icon.add_child(plate)
		_put(plate, mark_of(example[1], look), look, Vector2.ZERO)
		(plate.get_node(NodePath(FRAME)) as Frame).zoom = ZOOM
		shown.append([icon, example[0]])
	return shown


class SamplePlate extends Node2D:
	var life := Color.WHITE

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(PLATE.x - CUT, 0), Vector2(PLATE.x, CUT), PLATE, Vector2(0, PLATE.y)]), Color(0.09, 0.09, 0.09))
		for part: Rect2 in [Rect2(7, 6, 18, 9), Rect2(27, 8, 9, 7)]:  # a lorry
			draw_rect(part, Color(0.92, 0.92, 0.92))
		for wheel: float in [11.0, 18.0, 32.0]:
			draw_circle(Vector2(wheel, 17), 2.6, Color(0.92, 0.92, 0.92))
		draw_rect(Rect2(5, 23.25, PLATE.x - 10, 2), life)
