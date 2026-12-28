extends RefCounted
## The game's menu look, for the mod's own cards and pages.

const _CREDIT := preload("credit.gd")
const MUTE := Color(0.62, 0.64, 0.66)
const _GAME_FONT := "res://Assets/UI/fonts/Inter.woff2"


static func box(alpha: float, margin: float) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.016, 0.02, 0.025, alpha)
	look.border_color = Color(_CREDIT.LINK, 0.45)
	look.set_border_width_all(1)
	look.corner_radius_top_right = 10
	look.corner_detail = 1
	look.set_content_margin_all(margin)
	return look


static func label(text: String, font: Font, colour: Color, px: int) -> Label:
	var line := Label.new()
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # before the text: it is Spanish already
	line.text = text
	line.add_theme_color_override(&"font_color", colour)
	line.add_theme_font_override(&"font", font)
	line.add_theme_font_size_override(&"font_size", px)
	return line


static func link(text: String, font: Font, action: Callable, colour: Color = _CREDIT.LINK) -> LinkButton:
	var button := _CREDIT.link(text, colour)
	button.add_theme_font_override(&"font", font)
	button.add_theme_font_size_override(&"font_size", 13)
	button.pressed.connect(action)
	return button


static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.10)
	line.custom_minimum_size.y = 1.0
	return line


static func font(weight := 400, spacing := 1) -> Font:
	var look := FontVariation.new()
	look.base_font = load(_GAME_FONT) if ResourceLoader.exists(_GAME_FONT) else ThemeDB.fallback_font
	look.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	look.spacing_glyph = spacing
	return look
