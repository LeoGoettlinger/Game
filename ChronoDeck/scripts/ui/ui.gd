class_name UI
extends RefCounted
## Zentrale UI-Fabrik: Farben, StyleBoxen, Buttons, Labels, Icons.

const VOID := Color(0.04, 0.03, 0.10)
const PANEL := Color(0.10, 0.08, 0.22, 0.92)
const PANEL_LIGHT := Color(0.16, 0.13, 0.32, 0.95)
const CYAN := Color(0.25, 0.88, 1.0)
const TEAL := Color(0.18, 0.83, 0.75)
const VIOLET := Color(0.65, 0.55, 0.98)
const GOLD := Color(1.0, 0.78, 0.35)
const CRIMSON := Color(1.0, 0.33, 0.44)
const GREEN := Color(0.43, 0.91, 0.63)
const TEXT := Color(0.94, 0.96, 1.0)
const DIM := Color(0.62, 0.66, 0.80)

static func panel_style(bg: Color = PANEL, border: Color = CYAN, border_width: int = 2, radius: int = 18, border_alpha: float = 1.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(border.r, border.g, border.b, border_alpha)
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	return s

static func button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := panel_style(bg, border, 2, 14, 0.9)
	return s

static func make_button(text: String, accent: Color = CYAN, font_size: int = 18, min_size := Vector2(220, 54)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_stylebox_override("normal", panel_style(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.28, 0.95), accent, 2, 14, 0.85))
	b.add_theme_stylebox_override("hover", panel_style(Color(accent.r * 0.34, accent.g * 0.34, accent.b * 0.40, 0.98), accent, 3, 14, 1.0))
	b.add_theme_stylebox_override("pressed", panel_style(Color(accent.r * 0.15, accent.g * 0.15, accent.b * 0.18, 0.98), accent, 2, 14, 1.0))
	b.add_theme_stylebox_override("disabled", panel_style(Color(0.08, 0.08, 0.14, 0.8), Color(0.3, 0.3, 0.4, 0.5), 2, 14, 0.6))
	return b

static func make_icon_button(icon_name: String, tooltip: String, size: Vector2 = Vector2(72, 72), accent: Color = CYAN) -> Button:
	var b := make_button("", accent, 16, size)
	b.icon = load("res://assets/textures/icon_%s.png" % icon_name)
	b.expand_icon = true
	b.tooltip_text = tooltip
	return b

static func make_label(text: String, font_size: int = 18, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l

static func make_centered_label(text: String, font_size: int = 18, color: Color = TEXT) -> Label:
	var l := make_label(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func make_icon(icon_name: String, px: int = 32, color_modulate: Color = Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/textures/icon_%s.png" % icon_name)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = color_modulate
	return t

static func make_texture(path: String, expand: bool = true) -> TextureRect:
	var t := TextureRect.new()
	var tex := load(path) as Texture2D
	t.texture = tex
	if expand:
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t

static func make_hp_bar(width: int = 260) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.custom_minimum_size = Vector2(width, 26)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.10, 0.9)
	bg.border_color = CRIMSON.darkened(0.4)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(13)
	var fill := StyleBoxFlat.new()
	fill.bg_color = CRIMSON
	fill.set_corner_radius_all(11)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

static func apply_hp_color(bar: ProgressBar) -> void:
	var ratio := bar.value / bar.max_value if bar.max_value > 0 else 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0 - ratio * 0.75, 0.28 + ratio * 0.45, 0.35, 1.0)
	fill.set_corner_radius_all(11)
	bar.add_theme_stylebox_override("fill", fill)

static func make_overlay() -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(0.02, 0.02, 0.06, 0.72)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

static func tween_in(node: CanvasItem, duration: float = 0.35) -> void:
	var tw := node.create_tween()
	node.modulate.a = 0.0
	node.scale = Vector2(0.92, 0.92)
	node.pivot_offset = node.size / 2.0
	tw.tween_property(node, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func toast(parent: Control, text: String, color: Color = GOLD) -> void:
	var l := make_centered_label(text, 20, color)
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.position = Vector2(parent.size.x / 2.0 - 300, 150)
	l.custom_minimum_size = Vector2(600, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	var tw := parent.create_tween()
	l.modulate.a = 0.0
	tw.tween_property(l, "modulate:a", 1.0, 0.18)
	tw.tween_interval(1.1)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
