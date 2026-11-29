extends Control
## Zeitreise: Splitter in permanente Meta-Upgrades investieren.

var _shards_label: Label
var _trees_box: GridContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_menu.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.09, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var title := UI.make_centered_label("ZEITREISE", 48, UI.VIOLET)
	title.position = Vector2(0, 36)
	title.size = Vector2(1280, 64)
	add_child(title)
	var sub := UI.make_centered_label("Splitter aus beendeten Läufen formen dein Echo in der Zeit.", 15, UI.DIM)
	sub.position = Vector2(0, 102)
	sub.size = Vector2(1280, 26)
	add_child(sub)
	var shard_icon := UI.make_icon("fragment", 34, UI.CYAN)
	shard_icon.position = Vector2(500, 138)
	add_child(shard_icon)
	_shards_label = UI.make_label(str(int(Game.profile["shards"])), 26, UI.CYAN)
	_shards_label.position = Vector2(542, 138)
	_shards_label.size = Vector2(140, 40)
	_shards_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_shards_label)

	_trees_box = GridContainer.new()
	_trees_box.columns = 3
	_trees_box.position = Vector2(70, 196)
	_trees_box.size = Vector2(1140, 380)
	_trees_box.add_theme_constant_override("h_separation", 24)
	_trees_box.add_theme_constant_override("v_separation", 18)
	add_child(_trees_box)
	_rebuild_trees()

	var back := UI.make_button("ZURÜCK", UI.DIM, 17, Vector2(220, 50))
	back.position = Vector2((1280 - 220) / 2, 624)
	back.pressed.connect(func():
		Audio.play_sfx("click")
		get_parent().show_menu())
	add_child(back)

func _rebuild_trees() -> void:
	for child in _trees_box.get_children():
		child.queue_free()
	_shards_label.text = str(int(Game.profile["shards"]))
	for tree in DataStore.meta_trees():
		_trees_box.add_child(_make_tree_panel(tree))

func _make_tree_panel(tree: Dictionary) -> PanelContainer:
	var id: String = tree["id"]
	var level := Game.upgrade_level(id)
	var max_level := int(tree["max_level"])
	var costs: Array = tree["costs"]
	var maxed := level >= max_level
	var cost := 0 if maxed else int(costs[level])
	var accent := UI.GOLD if maxed else UI.VIOLET

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(352, 176)
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, accent, 2, 18, 0.95))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	head.add_child(UI.make_icon(str(tree.get("icon", "star")), 40, accent))
	var name_label := UI.make_label(str(tree["name"]).to_upper(), 17, accent)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name_label)

	var desc := UI.make_label(str(tree["desc"]), 12, UI.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(330, 40)
	v.add_child(desc)

	# Stufen-Pips
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 6)
	v.add_child(pips)
	for i in max_level:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(34, 8)
		pip.color = accent if i < level else Color(0.3, 0.3, 0.4, 0.8)
		pips.add_child(pip)

	var btn := Button.new()
	if maxed:
		btn.text = "MAXIMAL"
		btn.disabled = true
	else:
		btn.text = "STUFE %d  →  %d SPLITTER" % [level + 1, cost]
		btn.disabled = int(Game.profile["shards"]) < cost
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", UI.TEXT)
	btn.add_theme_color_override("font_disabled_color", UI.DIM)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", UI.panel_style(Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.3, 0.95), accent, 2, 12, 0.9))
	btn.add_theme_stylebox_override("hover", UI.panel_style(Color(accent.r * 0.38, accent.g * 0.38, accent.b * 0.44, 0.98), accent, 2, 12, 1.0))
	btn.add_theme_stylebox_override("disabled", UI.panel_style(Color(0.08, 0.08, 0.14, 0.8), Color(0.3, 0.3, 0.4), 2, 12, 0.6))
	if not maxed:
		btn.pressed.connect(func():
			if Game.buy_upgrade(id):
				Audio.play_sfx("upgrade")
				_rebuild_trees()
			else:
				Audio.play_sfx("error"))
	v.add_child(btn)
	return panel
