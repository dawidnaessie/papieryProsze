class_name RetroTheme
extends RefCounted
## Motyw 1280x720 łączący krystalicznie ostry tekst monospace (14px-22px)
## z twardymi ramkami (corner_radius = 0) oraz grubym pixel-artem (Nearest).

static var _cached_theme: Theme = null
static var _cached_font: SystemFont = null


static func get_mono_font() -> SystemFont:
	if _cached_font == null:
		_cached_font = SystemFont.new()
		_cached_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
		_cached_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_cached_font.hinting = TextServer.HINTING_NORMAL
	return _cached_font


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t := Theme.new()
	var font := get_mono_font()
	t.default_font = font
	t.default_font_size = 15

	var panel_box := make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 8, 6)
	t.set_stylebox("panel", "PanelContainer", panel_box)

	var btn_normal := make_box(PixelArtGenerator.PAL_STEEL_MID, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 10, 6)
	var btn_hover := make_box(PixelArtGenerator.PAL_OLIVE_MID, PixelArtGenerator.PAL_AMBER_GOLD, 2, 10, 6)
	var btn_pressed := make_box(PixelArtGenerator.PAL_BLACK, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 10, 6)
	var btn_disabled := make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_MID, 2, 10, 6)
	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PixelArtGenerator.PAL_WHITE_OFF)
	t.set_color("font_hover_color", "Button", PixelArtGenerator.PAL_WHITE_OFF)
	t.set_color("font_pressed_color", "Button", PixelArtGenerator.PAL_AMBER_GOLD)
	t.set_color("font_disabled_color", "Button", PixelArtGenerator.PAL_STEEL_LIGHT)
	t.set_font_size("font_size", "Button", 15)

	var tab_panel := make_box(PixelArtGenerator.PAL_OLIVE_DARK, PixelArtGenerator.PAL_OLIVE_LIGHT, 2, 8, 8)
	var tab_selected := make_box(PixelArtGenerator.PAL_OLIVE_MID, PixelArtGenerator.PAL_GREEN_MUTED, 2, 12, 6)
	var tab_unselected := make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_MID, 2, 12, 6)
	t.set_stylebox("panel", "TabContainer", tab_panel)
	t.set_stylebox("tab_selected", "TabContainer", tab_selected)
	t.set_stylebox("tab_unselected", "TabContainer", tab_unselected)
	t.set_stylebox("tab_hovered", "TabContainer", tab_selected)
	t.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", PixelArtGenerator.PAL_WHITE_OFF)
	t.set_color("font_unselected_color", "TabContainer", PixelArtGenerator.PAL_STEEL_LIGHT)
	t.set_font_size("font_size", "TabContainer", 14)

	var input_normal := make_box(PixelArtGenerator.PAL_BLACK, PixelArtGenerator.PAL_OLIVE_LIGHT, 2, 8, 5)
	var input_focus := make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_AMBER_GOLD, 2, 8, 5)
	t.set_stylebox("normal", "LineEdit", input_normal)
	t.set_stylebox("focus", "LineEdit", input_focus)
	t.set_color("font_color", "LineEdit", PixelArtGenerator.PAL_WHITE_OFF)
	t.set_color("font_placeholder_color", "LineEdit", PixelArtGenerator.PAL_STEEL_LIGHT)
	t.set_font_size("font_size", "LineEdit", 15)

	t.set_font_size("font_size", "Label", 15)
	t.set_font_size("normal_font_size", "RichTextLabel", 14)
	t.set_font_size("bold_font_size", "RichTextLabel", 14)
	t.set_font_size("italics_font_size", "RichTextLabel", 14)

	_cached_theme = t
	return _cached_theme


static func make_box(
	bg_color: Color,
	border_color: Color,
	border_width: int = 2,
	margin_h: int = 8,
	margin_v: int = 6
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = 0
	box.corner_radius_top_right = 0
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	box.anti_aliasing = false
	box.content_margin_left = float(margin_h)
	box.content_margin_right = float(margin_h)
	box.content_margin_top = float(margin_v)
	box.content_margin_bottom = float(margin_v)
	return box
