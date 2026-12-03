class_name CardWidget
extends Control
## Eine klickbare Spielkarte im StS-Stil (Artwork, Kosten-Gem, Name, Text).

signal card_clicked(card: CardWidget)

const TYPE_LABEL := {"attack": "Angriff", "skill": "Fähigkeit", "power": "Macht"}
const ARCHETYPE_ICON := {"physical": "sword", "chrono": "fragment", "paradox": "spiral", "void": "eye"}
const ARCHETYPE_COLOR := {"physical": Color(0.55, 0.72, 1.0), "chrono": Color(0.25, 0.88, 1.0), "paradox": Color(0.72, 0.58, 1.0), "void": Color(1.0, 0.38, 0.5)}

var card_def: Dictionary = {}
var selected: bool = false
var playable: bool = true
var _hover := false

func setup(def: Dictionary, size := Vector2(176, 248)) -> void:
	card_def = def
	custom_minimum_size = size
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build()
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var w := size.x
	var h := size.y
	var archetype: String = card_def.get("archetype", "physical")
	var upgraded: bool = card_def.get("upgraded", false)
	var tex_path := "res://assets/textures/card_%s%s.png" % [archetype, "_up" if upgraded else ""]
	var art := TextureRect.new()
	art.texture = load(tex_path)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	# Artwork-Fenster (Archetyp-Icon)
	var art_icon := UI.make_icon(ARCHETYPE_ICON.get(archetype, "star"), 96, ARCHETYPE_COLOR[archetype])
	art_icon.set_anchors_preset(Control.PRESET_TOP_WIDE)
	art_icon.offset_left = w / 2.0 - 48
	art_icon.offset_top = h * 0.20
	art_icon.offset_right = w / 2.0 + 48
	art_icon.offset_bottom = h * 0.20 + 96
	art_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_icon)
	# Name
	var name_label := UI.make_label(str(card_def.get("name", "?")), 13, UI.GOLD if upgraded else UI.TEXT)
	name_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_label.offset_left = 14
	name_label.offset_top = h * 0.465
	name_label.offset_right = w - 14
	name_label.offset_bottom = h * 0.555
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = false
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)
	# Typzeile
	var type_label := UI.make_label(
		(TYPE_LABEL.get(card_def.get("type", "skill"), "?") + "  ·  " + archetype.capitalize() + (("  +" if upgraded else ""))),
		9, UI.DIM)
	type_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	type_label.offset_left = 14
	type_label.offset_top = h * 0.555
	type_label.offset_right = w - 14
	type_label.offset_bottom = h * 0.605
	type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(type_label)
	# Beschreibung
	var desc := UI.make_label(str(card_def.get("text", "")), 10, UI.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	desc.offset_left = 18
	desc.offset_top = h * 0.615
	desc.offset_right = w - 18
	desc.offset_bottom = h - 14
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desc)
	# Kosten in der oberen linken Gem-Ecke
	var cost_label := UI.make_centered_label(str(int(card_def.get("cost", 0))), 22, Color(0.05, 0.05, 0.1))
	cost_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cost_label.offset_left = 6
	cost_label.offset_top = 6
	cost_label.offset_right = 32
	cost_label.offset_bottom = 40
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cost_label)
	# Erschöpfen-Markierung
	if card_def.get("exhaust", false):
		var ex := UI.make_icon("exhaust", 22, UI.CRIMSON)
		ex.position = Vector2(w - 34, 12)
		ex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ex)
	pivot_offset = size / 2.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(self)

func _on_hover(entered: bool) -> void:
	_hover = entered
	var tw := create_tween()
	# Pivot top-center damit Karte nach oben "herausragt"
	pivot_offset = Vector2(size.x / 2.0, size.y)
	if entered:
		tw.tween_property(self, "scale", Vector2(1.28, 1.28), 0.12).set_trans(Tween.TRANS_BACK)
		z_index = 10
	else:
		tw.tween_property(self, "scale", Vector2.ONE, 0.12)
		z_index = 0

func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()

func _draw() -> void:
	if selected:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, UI.CYAN, false, 4.0)
	if not playable:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.1, 0.16, 0.55), true)
