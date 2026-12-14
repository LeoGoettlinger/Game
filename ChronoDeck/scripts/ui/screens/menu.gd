extends Control
## Hauptmenü: Neues Spiel, Täglicher Lauf, Zeitreise (Upgrades), Einstellungen.

var _settings_overlay: Control = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_menu.png")
	add_child(bg)
	# Dunkler Boden-Verlauf für Lesbarkeit
	var gradient := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.02, 0.06, 0.0))
	g.set_color(1, Color(0.02, 0.02, 0.06, 0.55))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0.35)
	gt.fill_to = Vector2(0, 1)
	gradient.texture = gt
	gradient.set_anchors_preset(Control.PRESET_FULL_RECT)
	gradient.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(gradient)

	# Rotierende Uhr-Deko hinter dem Titel
	var clock := UI.make_icon("spiral", 420, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.30))
	clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock.offset_left = 430
	clock.offset_right = 850
	clock.offset_top = 20
	clock.offset_bottom = 440
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock)
	var tw := create_tween().set_loops()
	tw.tween_property(clock, "rotation", TAU, 40.0).from(0.0)

	# Titel
	var title := UI.make_centered_label("CHRONODECK", 96, UI.CYAN)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(0, 90)
	title.size = Vector2(1280, 130)
	title.add_theme_color_override("font_shadow_color", Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_constant_override("shadow_outline_size", 24)
	add_child(title)
	var subtitle := UI.make_centered_label("ZEIT  ·  REUE  ·  NEUANFANG", 17, UI.VIOLET)
	subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
	subtitle.position = Vector2(0, 218)
	subtitle.size = Vector2(1280, 30)
	add_child(subtitle)

	# Buttons
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -170
	vbox.offset_top = -92
	vbox.offset_right = 170
	vbox.offset_bottom = 240
	vbox.add_theme_constant_override("separation", 13)
	add_child(vbox)

	var btn_new := UI.make_button("NEUER LAUF", UI.CYAN, 24, Vector2(340, 62))
	btn_new.pressed.connect(_on_new_run)
	vbox.add_child(btn_new)

	var btn_mp := UI.make_button("MULTIPLAYER  (CLOUD)", UI.TEAL, 18, Vector2(340, 50))
	btn_mp.pressed.connect(func():
		Audio.play_sfx("click")
		_root().show_multiplayer())
	vbox.add_child(btn_mp)

	var btn_daily := UI.make_button("TÄGLICHER LAUF", UI.GOLD, 18, Vector2(340, 50))
	btn_daily.pressed.connect(_on_daily_run)
	vbox.add_child(btn_daily)

	var btn_meta := UI.make_button("ZEITREISE  (%d Splitter)" % int(Game.profile["shards"]), UI.VIOLET, 18, Vector2(340, 50))
	btn_meta.pressed.connect(func():
		Audio.play_sfx("click")
		_root().show_meta())
	vbox.add_child(btn_meta)

	var btn_settings := UI.make_button("EINSTELLUNGEN", UI.TEXT, 18, Vector2(340, 50))
	btn_settings.pressed.connect(_toggle_settings)
	vbox.add_child(btn_settings)

	# Statistikleiste unten
	var stats := UI.make_centered_label(
		"Siege: %d    ·    Niederlagen: %d    ·    Bester Akt: Etage %d" % [int(Game.profile["wins"]), int(Game.profile["losses"]), int(Game.profile["best_floor"])],
		14, UI.DIM)
	stats.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stats.position = Vector2(0, -70)
	stats.size = Vector2(1280, 30)
	add_child(stats)
	var version := UI.make_centered_label("ChronoDeck  ·  v%s  ·  Ein Deckbauspiel über die Zeit" % ProjectSettings.get_setting("application/config/version"), 11, Color(UI.DIM.r, UI.DIM.g, UI.DIM.b, 0.6))
	version.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	version.position = Vector2(0, -38)
	version.size = Vector2(1280, 24)
	add_child(version)

func _root() -> Control:
	return get_parent() as Control

func _on_new_run() -> void:
	Audio.play_sfx("click")
	_root().start_run(false)

func _on_daily_run() -> void:
	Audio.play_sfx("click")
	_root().start_run(true)

# ---------------------------------------------------------------- Einstellungen
func _toggle_settings() -> void:
	Audio.play_sfx("click")
	if _settings_overlay:
		_settings_overlay.queue_free()
		_settings_overlay = null
		return
	_settings_overlay = Control.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_overlay)
	var dim := UI.make_overlay()
	_settings_overlay.add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -260
	panel.offset_top = -220
	panel.offset_right = 260
	panel.offset_bottom = 220
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, UI.CYAN, 2, 22, 1.0))
	_settings_overlay.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 34
	vbox.offset_right = -34
	vbox.offset_top = 28
	vbox.offset_bottom = -28
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)
	var title := UI.make_centered_label("EINSTELLUNGEN", 26, UI.CYAN)
	vbox.add_child(title)
	vbox.add_child(_make_slider("Gesamtlautstärke", "volume_master"))
	vbox.add_child(_make_slider("Musik", "volume_music"))
	vbox.add_child(_make_slider("Effekte", "volume_sfx"))
	var fullscreen := CheckBox.new()
	fullscreen.text = "Vollbild"
	fullscreen.button_pressed = bool(Game.profile.get("fullscreen", false))
	fullscreen.add_theme_font_size_override("font_size", 17)
	fullscreen.add_theme_color_override("font_color", UI.TEXT)
	fullscreen.toggled.connect(func(on):
		Game.profile["fullscreen"] = on
		Audio.apply_volumes()
		Game.save_profile())
	vbox.add_child(fullscreen)
	var reduced := CheckBox.new()
	reduced.text = "Reduzierte Effekte (kein Schütteln/Blitz)"
	reduced.button_pressed = bool(Game.profile.get("reduce_fx", false))
	reduced.add_theme_font_size_override("font_size", 17)
	reduced.add_theme_color_override("font_color", UI.TEXT)
	reduced.tooltip_text = "Deaktiviert Bildschirm-Schütteln und Blitz-Effekte im Kampf"
	reduced.toggled.connect(func(on):
		Game.profile["reduce_fx"] = on
		Game.save_profile())
	vbox.add_child(reduced)
	var close := UI.make_button("SCHLIESSEN", UI.CYAN, 18, Vector2(0, 50))
	close.pressed.connect(_toggle_settings)
	vbox.add_child(close)

func _make_slider(label_text: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := UI.make_label(label_text, 16, UI.TEXT)
	label.custom_minimum_size = Vector2(210, 30)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(Game.profile.get(key, 1.0))
	slider.custom_minimum_size = Vector2(230, 30)
	slider.value_changed.connect(func(value):
		Game.profile[key] = value
		Audio.apply_volumes()
		Game.save_profile())
	row.add_child(slider)
	return row
