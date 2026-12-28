extends SceneTree
## Frames on the map: whose unit each one tells, in which colour, and that nothing is left when they are switched off.

const Identity := preload("res://defilade_zh/unit_identity.gd")
const Settings := preload("res://defilade_zh/mod_settings.gd")
const Modules := preload("res://defilade_zh/modules.gd")
const BLUE := Color(0.26, 0.39, 0.85)
const CRIMSON := Color(0.90, 0.10, 0.29)
const RED := Color(1.0, 0.16, 0.13)
const GREEN := Color(0.24, 0.71, 0.29)
## Colours that the game gives to the players.
const PLAYERS: Array[Color] = [BLUE, CRIMSON, GREEN, Color(1.0, 0.88, 0.10), Color(0.96, 0.51, 0.19), Color(0.96, 0.96, 0.94)]

var _failed := 0


class Plate extends Node2D:
	var e := {}
	var show_e := {}


class Marks extends CanvasLayer:
	var _nodes := {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_whose_it_is()
	_never_like_the_enemy()
	_what_is_filled()
	_how_it_is_drawn()
	_what_the_player_chooses()
	await _on_the_map()
	print("unit identity: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _entry(mine: bool, theirs: bool, colour := BLUE, held := false) -> Dictionary:
	return {"mine": mine, "theirs": theirs, "col": colour, "held": held, "sq": null, "count": 1}


func _mark(entry: Dictionary) -> Dictionary:
	return Identity.mark_of(entry, Identity.chosen_look())


func _whose_it_is() -> void:
	_equal("own", _mark(_entry(true, false)), {"side": Identity.Side.OWN, "colour": BLUE, "selected": false, "numbered": false, "warned": false, "figures": false})
	_equal("own, selected", _mark(_entry(true, false, BLUE, true)).selected, true)
	_equal("ally, in their colour", _mark(_entry(false, false, GREEN)), {"side": Identity.Side.ALLY, "colour": GREEN, "selected": false, "numbered": false, "warned": false, "figures": false})
	_equal("enemy in blue is still an enemy", _mark(_entry(false, true)).side, Identity.Side.ENEMY)
	_equal("only own units are shown as selected", [_mark(_entry(false, false, BLUE, true)).selected, _mark(_entry(false, true, BLUE, true)).selected], [false, false])
	var several := _entry(true, false)
	several.count = 3
	_equal("several units have a figure", _mark(several).figures, true)
	var used := _entry(true, false)
	used.key = 2
	used.tone = 1
	_equal("the corners the game uses", [_mark(used).numbered, _mark(used).warned], [true, true])
	used.mine = false
	_equal("only own units show a group number", _mark(used).numbered, false)
	used.theirs = true
	_equal("the game warns of nothing on an enemy", _mark(used).warned, false)
	_equal("an icon that cannot be read gets nothing", [_mark({}), _mark({"mine": true}), _mark({"mine": null, "theirs": null, "col": null})], [{}, {}, {}])


## A player whose colour is like that of the enemy keeps the hue, in a lighter shade.
func _never_like_the_enemy() -> void:
	for enemy: String in Modules.ENEMY_COLOURS:
		Modules.put_setting(Modules.IDENTITY, "color_enemigas", enemy)
		for colour: Color in PLAYERS + Modules.AMMO_COLOURS.values():
			for mine: bool in [true, false]:
				var shown: Color = _mark(_entry(mine, false, colour)).colour
				var apart := Vector3(shown.r, shown.g, shown.b).distance_to(Vector3(Modules.ENEMY_COLOURS[enemy].r, Modules.ENEMY_COLOURS[enemy].g, Modules.ENEMY_COLOURS[enemy].b))
				_equal("%s against a %s enemy" % [colour, enemy], apart >= 0.45, true)
	Modules.usual_look(Modules.IDENTITY)
	var crimson: Color = _mark(_entry(true, false, CRIMSON)).colour
	_equal("still the hue of the player", absf(crimson.h - CRIMSON.h) < 0.02, true)


func _what_is_filled() -> void:
	var look := Identity.chosen_look()
	_equal("own, not selected", Identity.fill_of(_mark(_entry(true, false)), look), Color.BLACK)
	_equal("own, selected: its colour, dimmed", Identity.fill_of(_mark(_entry(true, false, BLUE, true)), look), Color(BLUE * 0.3, 1.0))
	_equal("ally", Identity.fill_of(_mark(_entry(false, false)), look), Color.BLACK)
	_equal("enemy with a corner", Identity.fill_of(_mark(_entry(false, true)), look), Color.BLACK)
	look.enemy_shape = "fondo"
	_equal("enemy with a filled plate", Identity.fill_of(_mark(_entry(false, true)), look), Color(RED * 0.28, 1.0))
	look.selected_shape = "fondo_vivo"
	_equal("a light colour does not hide the white icon", Identity.fill_of(_mark(_entry(true, false, Color.WHITE, true)), look).get_luminance() <= 0.4, true)
	_equal("no unit", Identity.fill_of({}, look), Color.BLACK)


func _how_it_is_drawn() -> void:
	var edge: PackedVector2Array = Identity.Frame.outline(2.0)
	_equal("closed, and away from the corners", [edge[0], edge[6]], [Vector2(-2, 15), Vector2(-2, 15)])
	for corners: Array in [[false, false, 1], [true, false, 1], [false, true, 1], [true, true, 2]]:
		var strokes: Array = Identity.Frame.strokes(0.6, corners[0], corners[1])
		_equal("strokes with number %s and dot %s" % corners.slice(0, 2), strokes.size(), corners[2])
		for stroke: PackedVector2Array in strokes:
			for i in stroke.size() - 1:
				if corners[0]:
					_equal("clear of the group number", _near(Rect2(-5, -5, 12, 12), stroke[i], stroke[i + 1]), false)
				if corners[1]:
					_equal("clear of the warning dot", Geometry2D.get_closest_point_to_segment(Vector2(40, 3), stroke[i], stroke[i + 1]).distance_to(Vector2(40, 3)) > 4.5, true)
	_equal("the fill leaves the group number clear", Geometry2D.is_point_in_polygon(Vector2(4, 3), Identity.Tint.area(true, false)), false)
	_equal("without a number it fills the corner", Geometry2D.is_point_in_polygon(Vector2(4, 3), Identity.Tint.area(false, false)), true)
	for near: Vector2 in [Vector2(37, 3.5), Vector2(39, 6), Vector2(40, 4.5)]:
		_equal("the fill leaves the warning dot clear", Geometry2D.is_point_in_polygon(near, Identity.Tint.area(false, true)), false)
	_equal("and still reaches round it", Geometry2D.is_point_in_polygon(Vector2(42, 12), Identity.Tint.area(true, true)), true)
	for warned: bool in [false, true]:
		var corner: PackedVector2Array = Identity.Frame.top_right(4.0, warned)
		_equal("the white corner is clear of the dot, warned %s" % warned, not warned or not _near(Rect2(35.5, -1.5, 9, 9), corner[1], corner[2]), true)
	var slant := edge[3] - edge[2]
	_equal("the cut corner keeps its angle", is_equal_approx(slant.x, slant.y), true)
	_equal("as far from the cut as from the sides", is_equal_approx(Geometry2D.get_closest_point_to_segment_uncapped(Vector2(36, 0), edge[2], edge[3]).distance_to(Vector2(36, 0)), 2.0), true)
	for zoom: float in [0.55, 0.82, 1.0, 1.312, 1.6, 2.4]:
		for step: float in Identity.THICKNESS.values():
			_equal("never too thin to be seen, %s at %s" % [step, zoom], Identity.Frame.thickness(2.4, step, zoom) * zoom >= 1.5 - 0.001, true)


func _near(area: Rect2, from: Vector2, to: Vector2) -> bool:
	for step in 21:
		if area.has_point(from.lerp(to, step / 20.0)):
			return true
	return false


func _what_the_player_chooses() -> void:
	var usual := Identity.chosen_look()
	_equal("as it comes", [usual.own_shape, usual.selected_shape, usual.ally_shape, usual.enemy_shape, usual.own, usual.ally, usual.enemy, usual.step], ["marco", "esquinas", "barra_borde", "esquina", null, null, RED, 1.0])
	for option: Dictionary in Modules.module(Modules.IDENTITY).look:
		_equal("%s comes with one of its choices" % option.key, option.choices.has(option.usual), true)
		for colour: String in option.get("colours", {}):
			_equal("the colour %s has a name" % colour, option.choices.has(colour), true)
		for choice: Variant in option.choices:
			Modules.put_setting(Modules.IDENTITY, option.key, choice)
			for entry: Dictionary in [_entry(true, false), _entry(true, false, BLUE, true), _entry(false, false), _entry(false, true)]:
				Identity.fill_of(_mark(entry), Identity.chosen_look())
	_equal("no colour for the enemy is also one for the player's side", Modules.ENEMY_COLOURS.keys().filter(func(name: String) -> bool: return Modules.AMMO_COLOURS.has(name)), [])
	Modules.put_setting(Modules.IDENTITY, "color_propias", "celeste")
	Modules.put_setting(Modules.IDENTITY, "color_aliadas", "verde_vivo")
	_equal("a colour of their own", [_mark(_entry(true, false)).colour, _mark(_entry(false, false, CRIMSON)).colour], [Modules.AMMO_COLOURS.celeste, Modules.AMMO_COLOURS.verde_vivo])
	Settings.put(Modules.IDENTITY, "forma_enemigas", "no such shape")
	_equal("a shape that does not exist is the usual one", Identity.chosen_look().enemy_shape, "esquina")
	Modules.put_setting(Modules.IDENTITY, "marcar_aliadas", false)
	Modules.usual_look(Modules.IDENTITY)
	var back := Identity.chosen_look()
	_equal("which ones are marked is left as chosen", back.shown, [Identity.Side.OWN, Identity.Side.ENEMY])
	Modules.put_setting(Modules.IDENTITY, "marcar_aliadas", true)
	_equal("back to how it came", Identity.chosen_look(), usual)


func _on_the_map() -> void:
	var marks := Marks.new()
	marks.name = "UnitMarks"
	var command := Node.new()
	command.name = "Command"
	command.add_child(marks)
	var game := Node.new()
	game.name = "Main"
	game.add_child(command)
	var entries := [_entry(true, false), _entry(false, false, CRIMSON), _entry(false, true), {}]
	for i in entries.size():
		var plate := Plate.new()
		plate.e = entries[i]
		marks.add_child(plate)
		marks._nodes[i] = plate
	root.add_child(game)
	var identity := Identity.new()
	root.add_child(identity)
	var ammo := Node2D.new()
	marks.get_child(0).add_child(ammo)
	await _pass(identity)
	_equal("everyone has a frame, nobody a filled plate", _seen(marks), [[true, false], [true, false], [true, false], [false, false]])
	var frame: Node2D = marks.get_child(0).get_node("DefiladeEsIdentity")
	entries[0].held = true
	await _pass(identity)
	_equal("selected: filled", _seen(marks)[0], [true, true])
	_equal("the fill is under the ammunition line", marks.get_child(0).get_node("DefiladeEsIdentityTint").get_index() < ammo.get_index(), true)
	_equal("the same frame is used again", marks.get_child(0).get_node("DefiladeEsIdentity") == frame, true)
	entries[0].held = false
	await _pass(identity)
	entries[0].held = true  # chosen again before the old fill is gone
	identity._process(1.0)
	await process_frame
	_equal("selected, dropped and selected", _seen(marks)[0], [true, true])
	entries[0].held = false
	identity._process(1.0)
	entries[0].held = true
	identity._process(1.0)
	await process_frame
	await process_frame
	_equal("within the same frame", _seen(marks)[0], [true, true])
	entries[0].held = false
	marks.get_child(0).show_e = _entry(true, false, BLUE, true)
	await _pass(identity)
	_equal("merged icons follow what the game shows", _seen(marks)[0], [true, true])
	marks.get_child(0).show_e = {}
	Modules.put_setting(Modules.IDENTITY, "marcar_enemigas", false)
	await _pass(identity)
	_equal("enemies not marked", _seen(marks), [[true, false], [true, false], [false, false], [false, false]])
	Modules.put_setting(Modules.IDENTITY, "marcar_enemigas", true)
	entries[0].held = true
	for option: Dictionary in Modules.module(Modules.IDENTITY).look:
		for choice: Variant in option.choices:
			for used: bool in [false, true]:
				Modules.put_setting(Modules.IDENTITY, option.key, choice)
				for entry: Dictionary in entries.slice(0, 3):
					entry.key = int(used)
					entry.tone = int(used)
				await _pass(identity)  # every shape is really drawn: an error in one of them fails the suite
				var fill := marks.get_child(0).get_node("DefiladeEsIdentityTint")
				_equal("corners in use reach the fill", [fill.numbered, fill.warned], [used, used])
	Modules.usual_look(Modules.IDENTITY)
	entries[0].held = false
	var sample: Array = identity.sample()
	_equal("a sample of each", sample.map(func(shown: Array) -> bool: return shown[0].get_child(0).has_node("DefiladeEsIdentity")), [true, true, true, true, true, true])
	for shown: Array in sample:
		shown[0].free()
	entries[0].held = true
	await _pass(identity)
	identity.queue_free()
	await process_frame
	await process_frame
	_equal("switched off", _seen(marks), [[false, false], [false, false], [false, false], [false, false]])
	_equal("nothing left behind", marks.get_child(0).get_children(), [ammo])
	game.free()


func _pass(identity: Node) -> void:
	identity._process(1.0)
	await process_frame
	await process_frame


func _seen(marks: Node) -> Array:
	return marks.get_children().map(func(plate: Node) -> Array: return [plate.has_node("DefiladeEsIdentity"), plate.has_node("DefiladeEsIdentityTint")])


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
