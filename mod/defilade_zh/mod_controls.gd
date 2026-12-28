extends RefCounted
## The controls of the mod's menu: a SÍ / NO switch, choices side by side, colours and keys.

const _STYLE := preload("mod_style.gd")
const _CREDIT := preload("credit.gd")
const GOOD := Color(0.55, 0.82, 0.55)
const WARN := Color(0.93, 0.6, 0.42)
const _DARK := Color(0.08, 0.065, 0.04)
const _EDGE := Color(1, 1, 1, 0.22)


class Switch extends Button:
	const SIZE := Vector2(58, 24)
	const KNOB := Vector2(28, 18)
	const GAP := 3.0
	const ON := Color(0.58, 0.82, 0.56)
	const OFF := Color(0.36, 0.39, 0.41)
	const TEXT_SIZE := 11

	## Where the block is: 0 is off, 1 is on.
	var knob := 0.0:
		set(place):
			knob = place
			queue_redraw()

	func _draw() -> void:
		var fade := 0.4 if disabled else 1.0
		var on := knob > 0.5
		var colour := OFF.lerp(ON, knob).lightened(0.15 if is_hovered() and not disabled else 0.0)
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color.TRANSPARENT
		edge.border_color = Color(colour, fade)
		edge.set_border_width_all(1)
		edge.set_corner_radius_all(2)
		draw_style_box(edge, Rect2(Vector2.ZERO, SIZE))
		var block := Rect2(Vector2(lerpf(GAP, SIZE.x - GAP - KNOB.x, knob), GAP), KNOB)
		draw_rect(block, Color(colour, fade))
		var font := get_theme_font(&"font")
		var line := block.position.y + (KNOB.y + font.get_ascent(TEXT_SIZE) - font.get_descent(TEXT_SIZE)) / 2.0
		draw_string(font, Vector2(block.position.x, line), "SÍ" if on else "NO", HORIZONTAL_ALIGNMENT_CENTER, KNOB.x, TEXT_SIZE, Color(Color(0.04, 0.08, 0.04) if on else Color.WHITE, fade))


## "moved" makes the block slide from the other side: the menu is built again after every click.
static func switch(on: bool, font: Font, action: Callable, moved: bool) -> Switch:
	var button := Switch.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override(&"font", font)
	button.custom_minimum_size = Switch.SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.knob = float(on)
	if moved:
		button.knob = float(not on)
		button.ready.connect(func() -> void: button.create_tween().tween_property(button, ^"knob", float(on), 0.12))
	button.pressed.connect(action)
	return button


## All the choices at once: one click takes any of them.
static func choices(id: String, names: Dictionary, chosen: Variant, font: Font, take: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override(&"separation", -1)  # neighbours share their edge
	for choice: Variant in names:
		var taken: bool = choice == chosen
		var button := text_button(names[choice], font, take.bind(choice), _DARK if taken else _CREDIT.INK)
		button.name = "%s_%s" % [id, choice]
		if taken:
			for state: StringName in [&"normal", &"hover", &"pressed"]:
				button.add_theme_stylebox_override(state, _face(_CREDIT.LINK, _CREDIT.LINK))
			button.add_theme_color_override(&"font_hover_color", _DARK)
		row.add_child(button)
	return row


## The colour that its neighbour uses is dimmed: two lines alike would say nothing.
static func colours(id: String, shades: Dictionary, names: Dictionary, chosen: Variant, unavailable: Variant, take: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override(&"separation", 5)
	for shade: String in shades:
		var button := Button.new()
		button.name = "%s_%s" % [id, shade]
		button.focus_mode = Control.FOCUS_NONE
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.tooltip_text = names[shade]
		button.custom_minimum_size = Vector2(24, 24)
		button.disabled = shade == unavailable
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var look := StyleBoxFlat.new()
			look.bg_color = Color(shades[shade], 0.2 if button.disabled else 1.0)
			look.set_corner_radius_all(2)
			if shade == chosen:
				look.border_color = _CREDIT.INK
				look.set_border_width_all(3)
				look.set_expand_margin_all(2)
			elif state == &"hover":
				look.set_expand_margin_all(1)
			button.add_theme_stylebox_override(state, look)
		button.pressed.connect(take.bind(shade))
		row.add_child(button)
	return row


## Drawn like the key of a keyboard, with a thicker lower edge.
static func key(text: String, font: Font, action: Callable, waiting: bool) -> Button:
	var button := text_button(text, font, action, _CREDIT.LINK if waiting else _CREDIT.INK)
	button.custom_minimum_size.x = 84
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var look := button.get_theme_stylebox(state) as StyleBoxFlat
		look.border_width_bottom = 3
		look.set_corner_radius_all(4)
		if waiting:
			look.border_color = _CREDIT.LINK
	return button


static func text_button(text: String, font: Font, action: Callable, colour: Color) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override(&"font", font)
	button.add_theme_font_size_override(&"font_size", 13)
	for state: StringName in [&"font_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, colour)
	button.add_theme_color_override(&"font_hover_color", _CREDIT.INK)
	button.add_theme_stylebox_override(&"normal", _face(Color.TRANSPARENT, _EDGE))
	button.add_theme_stylebox_override(&"hover", _face(Color(1, 1, 1, 0.10), _EDGE))
	button.add_theme_stylebox_override(&"pressed", _face(Color(1, 1, 1, 0.16), _EDGE))
	button.pressed.connect(action)
	return button


static func _face(fill: Color, edge: Color) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.bg_color = fill
	look.border_color = edge
	look.set_border_width_all(1)
	look.set_corner_radius_all(2)  # rounded edges are smoothed; square ones lose whole sides in a small window
	look.content_margin_left = 11
	look.content_margin_right = 11
	look.content_margin_top = 4
	look.content_margin_bottom = 4
	return look
