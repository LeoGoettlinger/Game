extends Control
## Endscreen: Sieg oder Niederlage mit Statistiken.

var result: String = "defeat"

const FLAVOR_VICTORY := ["Die Zeitreihe atmet wieder.", "Der Wächter kniet — die Zeit gehört dir."]
const FLAVOR_DEFEAT := ["Die Schleife beginnt von neuem …", "Diese Zeitlinie erlischt. Eine andere wartet."]

func setup(r: String) -> void:
	result = r

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var is_victory := result == "victory"
	var bg := UI.make_texture("res://assets/textures/bg_boss.png" if is_victory else "res://assets/textures/bg_menu.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var icon_name := "crown" if is_victory else "skull"
	var icon := UI.make_icon(icon_name, 110, UI.GOLD if is_victory else UI.CRIMSON)
	icon.position = Vector2((1280 - 110) / 2, 70)
	add_child(icon)

	var title := UI.make_centered_label("ZEIT GEBROCHEN!" if is_victory else "ZEITLINIE VERSIEGELT",
		54, UI.GOLD if is_victory else UI.CRIMSON)
	title.position = Vector2(0, 190)
	title.size = Vector2(1280, 76)
	add_child(title)
	var flavor := UI.make_centered_label(FLAVOR_VICTORY[0] if is_victory else FLAVOR_DEFEAT[0], 17, UI.DIM)
	flavor.position = Vector2(0, 262)
	flavor.size = Vector2(1280, 28)
	add_child(flavor)
	# Multiplayer-Ergebnis
	if Net.coop_remote():
		var coop := UI.make_centered_label("COOP — geteiltes Schicksal (%s)" % ("ihr habt gesiegt" if is_victory else "der Lauf ist erloschen"), 20, UI.TEAL)
		coop.position = Vector2(0, 292)
		coop.size = Vector2(1280, 30)
		add_child(coop)
	elif Net.role != Net.ROLE_NONE and Net.mode == "vs":
		var vs_text: String
		if Net.peer_lost:
			vs_text = "VS — GEGNER GETRENNT · SOLO RUN GESPIELT"
		else:
			vs_text = Net.vs_result_label()
			if vs_text.is_empty():
				vs_text = "VS — Warte auf das Ergebnis des Gegners …"
		var vs_label := UI.make_centered_label(vs_text, 22, UI.GOLD)
		vs_label.position = Vector2(0, 290)
		vs_label.size = Vector2(1280, 34)
		add_child(vs_label)
		Net.vs_match_finished.connect(func(_outcome: String): vs_label.text = Net.vs_result_label())

	# Statistiken
	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(430, 320)
	stats_panel.size = Vector2(420, 150)
	stats_panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, UI.CYAN if is_victory else UI.CRIMSON, 2, 18, 0.95))
	add_child(stats_panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 8)
	stats_panel.add_child(grid)
	var stats := [
		["Erreichte Etage", "%d / 12" % int(Game.run.get("floor_reached", 0) if not Game.run.is_empty() else 12)],
		["Verbleibende LP", str(Game.run.get("hp", 0)) if not Game.run.is_empty() else "0"],
		["Gold erbeutet", str(Game.run.get("gold", 0)) if not Game.run.is_empty() else "0"],
		["Splitter verdient", "+%d" % int(Game.run.get("shards_earned", 0)) if not Game.run.is_empty() else "0"],
	]
	for pair in stats:
		grid.add_child(UI.make_label(str(pair[0]), 15, UI.DIM))
		grid.add_child(UI.make_label(str(pair[1]), 15, UI.TEXT))

	# Buttons
	var row := HBoxContainer.new()
	row.position = Vector2(390, 520)
	row.size = Vector2(500, 60)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	if not Net.coop_remote():
		var again := UI.make_button("NOCH EIN LAUF", UI.CYAN, 19, Vector2(240, 56))
		again.pressed.connect(func():
			Audio.play_sfx("click")
			get_parent().start_run(false))
		row.add_child(again)
	var menu := UI.make_button("HAUPTMENÜ", UI.DIM, 19, Vector2(200, 56))
	menu.pressed.connect(func():
		Audio.play_sfx("click")
		get_parent().show_menu())
	row.add_child(menu)
