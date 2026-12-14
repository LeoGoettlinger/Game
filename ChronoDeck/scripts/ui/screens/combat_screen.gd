extends Control
## Kampf: Energie, Fragmente, Zurückspulen, Gegner-Intents, Hand.

const CARD_SIZE := Vector2(150, 212)
const NORMAL_POOL := ["clockwork_imp", "rust_golem", "void_wraith", "gear_knight", "tick_spider", "chrono_eye", "clockwork_rat"]
const ELITE_POOL := ["paradox_knight", "void_serpent", "time_warden", "rift_herald"]

var node: Dictionary = {}
var engine: CombatEngine
var selected_card: CardWidget = null
var selected_index: int = -1
var _enemy_widgets: Array = []
var _hand_widgets: Array = []
var _hand_area: Control
var _player_hp_bar: ProgressBar
var _player_hp_text: Label
var _player_block: HBoxContainer
var _player_status: HBoxContainer
var _energy_label: Label
var _frag_label: Label
var _turn_label: Label
var _gold_label: Label
var _draw_label: Label
var _discard_label: Label
var _rewind_btn: Button
var _end_turn_btn: Button
var _float_layer: Control
var _over_handled := false
var _remote := false
var _net_state: Dictionary = {}
var _net_intents: Array = []

func setup(n: Dictionary) -> void:
	node = n

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_init_engine()
	if _remote:
		_net_state = Net.coop_state.duplicate(true)
		_net_intents = Net.coop_intents.duplicate(true)
		Net.coop_combat_sync.connect(_on_net_coop_sync)
	_build_ui()
	if _remote and _net_state.is_empty():
		# Warte auf den ersten Host-Sync; UI ist bereits sichtbar.
		pass
	else:
		_refresh()
		var events: Array = []
		if _remote:
			events = Net.last_coop_events.duplicate(true)
		else:
			events = engine.take_events()
			if Net.coop_is_host():
				Net.coop_publish_combat(engine, events)
		_process_events(events)

# ---------------------------------------------------------------- Setup
func _state() -> Dictionary:
	return _net_state if _remote else engine.get_state()

func _init_engine() -> void:
	if Net.coop_is_client():
		# Gast: Der Host ist autoritativ; wir rendern nur seinen Zustand.
		_remote = true
		engine = null
		return
	engine = CombatEngine.new()
	var floor_num := int(Game.run["floor_reached"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.run["seed"]) + floor_num * 7919 + 13
	var enemy_ids: Array = []
	match node["type"]:
		"combat":
			var count := 1 if floor_num <= 2 else 2
			for i in count:
				enemy_ids.append(NORMAL_POOL[rng.randi_range(0, NORMAL_POOL.size() - 1)])
		"elite":
			enemy_ids.append(ELITE_POOL[rng.randi_range(0, ELITE_POOL.size() - 1)])
		"boss":
			enemy_ids.append("chronos_warden")
	var player := Game.combat_player_snapshot()
	engine.new_combat(player, Game.combat_deck(), Game.run["relics"].duplicate(), enemy_ids, int(Game.run["seed"]) + floor_num * 131 + 7)
	engine.start()

func _build_background() -> void:
	var bg_name := "bg_boss" if node.get("type") == "boss" else "bg_combat"
	var bg := UI.make_texture("res://assets/textures/%s.png" % bg_name)
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.07, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

func _build_ui() -> void:
	# ---- Obere Leiste
	var top := Panel.new()
	top.position = Vector2(0, 0)
	top.size = Vector2(1280, 64)
	top.add_theme_stylebox_override("panel", UI.panel_style(Color(0.05, 0.04, 0.12, 0.85), UI.CYAN, 0, 0, 0.0))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var frag_icon := UI.make_icon("fragment", 30, UI.CYAN)
	frag_icon.position = Vector2(30, 16)
	top.add_child(frag_icon)
	_frag_label = UI.make_label("0", 22, UI.CYAN)
	_frag_label.position = Vector2(66, 13)
	_frag_label.size = Vector2(70, 36)
	_frag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frag_label.tooltip_text = "Chrono-Fragmente: nötig zum Zurückspulen"
	top.add_child(_frag_label)
	var gold_icon := UI.make_icon("gold", 28, UI.GOLD)
	gold_icon.position = Vector2(150, 17)
	top.add_child(gold_icon)
	_gold_label = UI.make_label("0", 20, UI.GOLD)
	_gold_label.position = Vector2(184, 14)
	_gold_label.size = Vector2(90, 36)
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_gold_label)
	_turn_label = UI.make_centered_label("ZUG 1", 17, UI.DIM)
	_turn_label.position = Vector2(500, 14)
	_turn_label.size = Vector2(280, 36)
	_turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_turn_label)
	var node_type: String = node.get("type", "combat")
	var fight_name := "DER CHRONO-WÄCHTER" if node_type == "boss" else ("ELITE-KAMPF" if node_type == "elite" else "KAMPF")
	var fight_label := UI.make_label(fight_name, 15, UI.GOLD if node_type == "boss" else (UI.CRIMSON if node_type == "elite" else UI.DIM))
	fight_label.position = Vector2(1050, 18)
	fight_label.size = Vector2(210, 30)
	fight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fight_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(fight_label)
	# ---- Spieler (unten links)
	_build_player_panel()
	# ---- Gegner
	_build_enemies()
	# ---- Hand
	_hand_area = Control.new()
	_hand_area.position = Vector2(0, 452)
	_hand_area.size = Vector2(1280, 260)
	_hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_area)
	# Ablage/Nachziehen Zähler
	_draw_label = UI.make_label("Nachziehen: 0", 14, UI.DIM)
	_draw_label.position = Vector2(30, 640)
	_draw_label.size = Vector2(160, 26)
	add_child(_draw_label)
	_discard_label = UI.make_label("Ablage: 0", 14, UI.DIM)
	_discard_label.position = Vector2(1090, 640)
	_discard_label.size = Vector2(160, 26)
	_discard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_discard_label)
	# ---- Rechte Spalte: Zurückspulen + Zug beenden
	_rewind_btn = UI.make_button("ZURÜCKSPULEN  (1)", UI.CYAN, 15, Vector2(196, 56))
	_rewind_btn.icon = load("res://assets/textures/icon_rewind.png")
	_rewind_btn.expand_icon = true
	_rewind_btn.position = Vector2(1064, 470)
	_rewind_btn.pressed.connect(_on_rewind)
	_rewind_btn.focus_mode = Control.FOCUS_NONE  # Tastensteuerung: R
	add_child(_rewind_btn)
	_end_turn_btn = UI.make_button("ZUG BEENDEN", UI.GOLD, 19, Vector2(196, 64))
	_end_turn_btn.position = Vector2(1064, 536)
	_end_turn_btn.pressed.connect(_on_end_turn)
	_end_turn_btn.tooltip_text = "Leertaste / Enter"
	_end_turn_btn.focus_mode = Control.FOCUS_NONE  # Space/Enter loopt über _unhandled_input
	add_child(_end_turn_btn)
	var hint := UI.make_centered_label("1–9 Karte · Q/W/E Ziel · R Zurück", 11, UI.DIM)
	hint.position = Vector2(1064, 602)
	hint.size = Vector2(196, 18)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	# Floating-Text-Schicht
	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_layer)

func _build_player_panel() -> void:
	var panel := Panel.new()
	panel.position = Vector2(24, 380)
	panel.size = Vector2(280, 240)
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.07, 0.06, 0.17, 0.88), UI.CYAN, 2, 18, 0.6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var sprite := UI.make_texture("res://assets/textures/enemy_player.png", false)
	sprite.position = Vector2(14, 8)
	sprite.size = Vector2(96, 96)
	panel.add_child(sprite)
	var name_label := UI.make_label("CHRONOMAGIER", 12, UI.CYAN)
	name_label.position = Vector2(120, 8)
	name_label.size = Vector2(150, 20)
	panel.add_child(name_label)
	# Energie-Orb
	var orb := UI.make_icon("energy", 44, UI.GOLD)
	orb.position = Vector2(120, 34)
	panel.add_child(orb)
	_energy_label = UI.make_label("3/3", 26, UI.GOLD)
	_energy_label.position = Vector2(170, 36)
	_energy_label.size = Vector2(80, 42)
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_energy_label)
	# HP-Balken
	_player_hp_bar = UI.make_hp_bar(244)
	UI.apply_hp_color(_player_hp_bar)
	_player_hp_bar.position = Vector2(18, 116)
	panel.add_child(_player_hp_bar)
	_player_hp_text = UI.make_centered_label("80/80", 13, UI.TEXT)
	_player_hp_text.position = Vector2(18, 142)
	_player_hp_text.size = Vector2(244, 20)
	panel.add_child(_player_hp_text)
	# Block-Badge
	_player_block = _make_block_badge()
	_player_block.position = Vector2(18, 168)
	panel.add_child(_player_block)
	# Statuszeile
	_player_status = HBoxContainer.new()
	_player_status.position = Vector2(120, 168)
	_player_status.size = Vector2(130, 34)
	_player_status.add_theme_constant_override("separation", 6)
	panel.add_child(_player_status)

func _make_block_badge() -> HBoxContainer:
	var box := HBoxContainer.new()
	var icon := UI.make_icon("block", 28, Color(0.6, 0.78, 1.0))
	box.add_child(icon)
	var num := UI.make_label("0", 20, Color(0.6, 0.78, 1.0))
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.size = Vector2(40, 28)
	box.add_child(num)
	return box

func _build_enemies() -> void:
	var enemies: Array = _state().get("enemies", [])
	if _remote and enemies.is_empty():
		return  # Warte auf Host-Sync
	_enemy_widgets = []
	var count: int = enemies.size()
	var spacing: float = min(320.0, 1100.0 / float(count))
	var start_x: float = 640.0 - (spacing * float(count - 1)) / 2.0 + 120.0
	for i in count:
		var e: Dictionary = enemies[i]
		var root := Control.new()
		var pos_x := start_x + i * spacing
		root.position = Vector2(pos_x - 95, 120)
		root.size = Vector2(190, 330)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		# Intent (über dem Kopf)
		var intent_box := HBoxContainer.new()
		intent_box.position = Vector2(0, 0)
		intent_box.size = Vector2(190, 40)
		intent_box.alignment = BoxContainer.ALIGNMENT_CENTER
		intent_box.add_theme_constant_override("separation", 6)
		root.add_child(intent_box)
		# HP-Balken
		var hp_bar := UI.make_hp_bar(170)
		hp_bar.max_value = e["max_hp"]
		hp_bar.value = e["hp"]
		UI.apply_hp_color(hp_bar)
		hp_bar.position = Vector2(10, 42)
		root.add_child(hp_bar)
		var hp_text := UI.make_centered_label("", 11, UI.TEXT)
		hp_text.position = Vector2(10, 68)
		hp_text.size = Vector2(170, 18)
		root.add_child(hp_text)
		# Sprite (klickbar)
		var sprite := TextureButton.new()
		sprite.texture_normal = load("res://assets/textures/enemy_%s.png" % e["sprite"])
		sprite.position = Vector2(5, 88)
		sprite.size = Vector2(180, 180)
		sprite.ignore_texture_size = true
		sprite.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		sprite.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sprite.pressed.connect(_on_enemy_clicked.bind(i))
		sprite.mouse_entered.connect(func(): _on_enemy_hover(i, true))
		sprite.mouse_exited.connect(func(): _on_enemy_hover(i, false))
		root.add_child(sprite)
		# Block-Badge + Status
		var status_box := HBoxContainer.new()
		status_box.position = Vector2(10, 264)
		status_box.size = Vector2(170, 34)
		status_box.add_theme_constant_override("separation", 5)
		status_box.alignment = BoxContainer.ALIGNMENT_CENTER
		root.add_child(status_box)
		var block_box := _make_block_badge()
		block_box.position = Vector2(10, 296)
		root.add_child(block_box)
		var name := UI.make_centered_label(str(e["name"]), 13, UI.TEXT)
		name.position = Vector2(0, -30)
		name.size = Vector2(190, 24)
		root.add_child(name)
		_enemy_widgets.append({"root": root, "sprite": sprite, "hp_bar": hp_bar, "hp_text": hp_text, "intent": intent_box, "status": status_box, "block": block_box, "name": name})

func _on_enemy_hover(index: int, entered: bool) -> void:
	if selected_card == null:
		return
	var w: Dictionary = _enemy_widgets[index]
	var sprite: TextureButton = w["sprite"]
	sprite.modulate = Color(1.35, 1.35, 1.15) if entered else Color(1.2, 1.2, 1.1)

func _refresh() -> void:
	var s: Dictionary = _state()
	var p: Dictionary = s["player"]
	# Spieler
	_player_hp_bar.max_value = p["max_hp"]
	_player_hp_bar.value = p["hp"]
	UI.apply_hp_color(_player_hp_bar)
	_player_hp_text.text = "%d / %d LP" % [int(p["hp"]), int(p["max_hp"])]
	_energy_label.text = "%d/%d" % [int(p["energy"]), int(p["max_energy"])]
	_frag_label.text = str(int(s["fragments"]))
	_gold_label.text = str(int(Game.run["gold"]) + int(s["gold_earned"]))
	_turn_label.text = "ZUG %d" % int(s["turn"])
	_draw_label.text = "Nachziehen: %d" % s["draw_pile"].size()
	_discard_label.text = "Ablage: %d" % s["discard_pile"].size()
	_set_block_badge(_player_block, int(p["block"]))
	_fill_status(_player_status, p)
	# Gegner
	for i in _enemy_widgets.size():
		var w: Dictionary = _enemy_widgets[i]
		var e: Dictionary = s["enemies"][i]
		var alive: bool = int(e["hp"]) > 0
		w["root"].modulate = Color.WHITE if alive else Color(0.25, 0.25, 0.3, 0.5)
		w["hp_bar"].max_value = e["max_hp"]
		w["hp_bar"].value = e["hp"]
		UI.apply_hp_color(w["hp_bar"])
		w["hp_text"].text = "%d / %d LP" % [int(e["hp"]), int(e["max_hp"])]
		_set_block_badge(w["block"], int(e["block"]))
		_fill_status(w["status"], e)
		_fill_intent(w["intent"], i)
	# Zurückspulen-Button
	if _remote:
		_rewind_btn.text = "ZURÜCKSPULEN  (1)"
		_rewind_btn.disabled = int(s.get("fragments", 0)) < 1
		_rewind_btn.tooltip_text = "Mache deinen letzten Zug rückgängig. Kostet 1 Fragment. (Host prüft)"
	else:
		var cost := engine.rewind_cost()
		_rewind_btn.text = "ZURÜCKSPULEN  (%d)" % cost
		_rewind_btn.disabled = not engine.can_rewind()
		_rewind_btn.tooltip_text = "Mache deinen letzten Zug rückgängig. Kostet %d Fragment(e)." % cost
	_fill_hand()

func _set_block_badge(box: HBoxContainer, amount: int) -> void:
	box.visible = amount > 0
	if box.get_child_count() >= 2:
		(box.get_child(1) as Label).text = str(amount)

func _fill_status(container: HBoxContainer, unit: Dictionary) -> void:
	for child in container.get_children():
		child.queue_free()
	var mapping := [["strength", "strength"], ["vulnerable", "vulnerable"], ["weak", "weak"], ["poison", "poison"], ["thorns", "thorns"], ["regen", "regen"], ["stun", "exhaust"]]
	for pair in mapping:
		var key: String = pair[0]
		var val := int(unit.get(key, 0))
		if val <= 0:
			continue
		var chip := HBoxContainer.new()
		var icon := UI.make_icon(pair[1], 20, Color(1.0, 0.62, 0.25) if key == "strength" else UI.GREEN)
		chip.add_child(icon)
		var num := UI.make_label(str(val), 14, UI.TEXT)
		chip.add_child(num)
		container.add_child(chip)

func _fill_intent(box: HBoxContainer, enemy_index: int) -> void:
	for child in box.get_children():
		child.queue_free()
	var intent: Dictionary
	if _remote:
		intent = _net_intents[enemy_index] if enemy_index < _net_intents.size() else {}
	else:
		intent = engine.get_enemy_intent(enemy_index)
	if intent.is_empty():
		return
	if intent.get("stunned", false):
		var icon := UI.make_icon("exhaust", 30, UI.CYAN)
		box.add_child(icon)
		var l := UI.make_label("BETÄUBT", 12, UI.CYAN)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
		return
	var dmg: int = intent["damage"]
	if dmg > 0:
		var icon := UI.make_icon("sword", 30, UI.CRIMSON)
		box.add_child(icon)
		var l := UI.make_label(str(dmg), 23, UI.CRIMSON)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
	if intent.get("block", false):
		box.add_child(UI.make_icon("block", 26, Color(0.6, 0.78, 1.0)))
	if intent.get("heal", false):
		box.add_child(UI.make_icon("regen", 26, UI.GREEN))
	if intent.get("status", false) and dmg == 0 and not intent.get("block", false) and not intent.get("heal", false):
		box.add_child(UI.make_icon("eye", 26, UI.VIOLET))

func _fill_hand() -> void:
	for w in _hand_widgets:
		w.queue_free()
	_hand_widgets = []
	selected_card = null
	selected_index = -1
	var hand: Array = _state().get("hand", [])
	var n := hand.size()
	if n == 0:
		return
	var card_w := CARD_SIZE.x
	var overlap: float = min(46.0, (card_w * n - 300.0) / max(1.0, float(n - 1))) if n > 1 else 0.0
	var total_w := card_w + overlap * float(n - 1)
	var start_x := (1280.0 - total_w) / 2.0 - 30
	for i in n:
		var card: Dictionary = hand[i]
		var def := DataStore.card_def(card["id"], card.get("upgraded", false))
		var widget := CardWidget.new()
		widget.setup(def, CARD_SIZE)
		var arc := sin(float(i) / float(max(1, n - 1)) * PI) * -14.0 if n > 1 else 0.0
		widget.position = Vector2(start_x + i * overlap, 36 + arc)
		widget.z_index = i
		widget.playable = _can_play_index(i)
		widget.custom_minimum_size = CARD_SIZE
		widget.set_meta("hand_index", i)
		widget.card_clicked.connect(_on_card_clicked)
		_hand_area.add_child(widget)
		_hand_widgets.append(widget)

func _can_play_index(index: int) -> bool:
	if _remote:
		var hand: Array = _state().get("hand", [])
		if index < 0 or index >= hand.size():
			return false
		var def := DataStore.card_def(hand[index]["id"], hand[index].get("upgraded", false))
		return int(def["cost"]) <= int(_state()["player"]["energy"])
	return engine.can_play(index)

func _on_card_clicked(widget: CardWidget) -> void:
	var index: int = int(widget.get_meta("hand_index", -1))
	if not _can_play_index(index):
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Energie!", UI.CRIMSON)
		return
	var def := widget.card_def
	# Braucht das die Karte ein Ziel? (Schadens- oder feindliche Status-Effekte)
	var needs_target := false
	for fx in def.get("effects", []):
		var k := str(fx.get("kind", ""))
		if k in ["damage", "damage_per_fragment", "damage_block"]:
			needs_target = true
		if k == "status" and str(fx.get("target", "enemy")) in ["enemy"]:
			needs_target = true
	if not needs_target:
		_play_card(index, 0)
		return
	# Auto-Target bei genau einem lebenden Gegner
	var living_targets := _alive_enemy_indices()
	if living_targets.size() == 1:
		_play_card(index, living_targets[0])
		return
	# Auswahlmodus umschalten
	if selected_card == widget:
		selected_card.set_selected(false)
		selected_card = null
		selected_index = -1
		return
	if selected_card:
		selected_card.set_selected(false)
	selected_card = widget
	selected_index = index
	widget.set_selected(true)
	# Gegner aufblitzen lassen
	for i in _enemy_widgets.size():
		var w: Dictionary = _enemy_widgets[i]
		var alive := int(_state()["enemies"][i]["hp"]) > 0
		if alive:
			w["sprite"].modulate = Color(1.2, 1.2, 1.1)
	Audio.play_sfx("hover")

func _alive_enemy_indices() -> Array[int]:
	var alive: Array[int] = []
	var enemies: Array = _state().get("enemies", [])
	for i in enemies.size():
		if int(enemies[i]["hp"]) > 0:
			alive.append(i)
	return alive

func _on_enemy_clicked(index: int) -> void:
	if selected_card == null:
		return
	if int(_state()["enemies"][index]["hp"]) <= 0:
		return
	_play_card(selected_index, index)

func _play_card(index: int, target_index: int) -> void:
	if _remote:
		Net.coop_request_play_card(index, target_index)
		Audio.play_sfx("card")
		_clear_selection()
		return
	if not engine.play_card(index, target_index):
		Audio.play_sfx("error")
		return
	Audio.play_sfx("card")
	_clear_selection()
	_after_action()

func _clear_selection() -> void:
	if selected_card:
		selected_card.set_selected(false)
	selected_card = null
	selected_index = -1

func _after_action() -> void:
	_refresh()
	var events := engine.take_events()
	_process_events(events)
	if Net.coop_is_host():
		Net.coop_publish_combat(engine, events)
	_check_combat_over()

func _on_end_turn() -> void:
	if _remote:
		if str(_state().get("result", "")) != "":
			return
		Audio.play_sfx("click")
		Net.coop_request_end_turn()
		return
	if engine.is_over():
		return
	Audio.play_sfx("click")
	engine.end_turn()
	_after_action()

func _on_rewind() -> void:
	if _remote:
		Audio.play_sfx("click")
		Net.coop_request_rewind()
		return
	if not engine.can_rewind():
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Fragmente!", UI.CRIMSON)
		return
	engine.rewind()
	Audio.play_sfx("rewind")
	if _reduce_fx():
		_after_action()
		return
	# Bildschirm-Blitz
	var flash := ColorRect.new()
	flash.color = Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.35)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.5)
	tw.tween_callback(flash.queue_free)
	_after_action()

# ---------------------------------------------------------------- Events & Feedback
func _process_events(events: Array) -> void:
	var delay := 0.0
	for ev in events:
		match ev.get("kind", ""):
			"damage":
				if ev.get("target") == "enemy":
					var idx: int = int(ev.get("enemy_index", 0))
					_spawn_float(_enemy_screen_pos(idx), "-%d" % int(ev["amount"]), UI.CRIMSON, 34, delay)
					_flash_enemy(idx, delay)
					Audio.play_sfx("hit", 0.08)
					delay += 0.12
				else:
					_spawn_float(Vector2(190, 420), "-%d" % int(ev["amount"]), UI.CRIMSON, 34, delay)
					_shake(delay)
					Audio.play_sfx("hit", 0.08)
					delay += 0.12
			"block_hit":
				if ev.get("target") == "enemy":
					var idx: int = int(ev.get("enemy_index", 0))
					_spawn_float(_enemy_screen_pos(idx) + Vector2(0, 40), "Block", Color(0.6, 0.78, 1.0), 18, delay)
				else:
					_spawn_float(Vector2(190, 470), "Block", Color(0.6, 0.78, 1.0), 18, delay)
				Audio.play_sfx("block")
			"heal":
				var pos := Vector2(190, 420)
				if ev.get("target") == "enemy":
					pos = _enemy_screen_pos(int(ev.get("enemy_index", 0)))
				_spawn_float(pos, "+%d" % int(ev["amount"]), UI.GREEN, 28, delay)
				Audio.play_sfx("heal", 0.05)
			"enemy_death":
				var idx: int = int(ev.get("enemy_index", 0))
				_spawn_float(_enemy_screen_pos(idx) + Vector2(0, -20), "+%d Gold" % int(ev.get("gold", 0)), UI.GOLD, 22, delay)
				Audio.play_sfx("gold", 0.1)
				_kill_enemy_visual(idx, delay)
				delay += 0.15
			"enemy_move":
				pass
			"phoenix":
				_spawn_float(Vector2(240, 350), "PHÖNIX-FEDER!", UI.GOLD, 36, 0.1)
				Audio.play_sfx("upgrade")
			"echo":
				UI.toast(self, "Echo: %s" % str(ev.get("name", "")), UI.VIOLET)
			"reshuffle":
				UI.toast(self, "Ablage neu gemischt", UI.DIM)
			"victory":
				pass
			"defeat":
				pass
			_:
				pass

# ---------------------------------------------------------------- Multiplayer (Coop)
func _process(_delta: float) -> void:
	if not Net.coop_is_host() or engine == null:
		return
	if engine.is_over():
		return
	var actions := Net.coop_take_pending_actions()
	if actions.is_empty():
		return
	var changed := false
	for entry in actions:
		var a: Dictionary = entry.get("action", {})
		match str(a.get("action", "")):
			"play_card":
				var i := int(a.get("index", -1))
				var t := int(a.get("target", 0))
				if engine.can_play(i):
					engine.play_card(i, t)
					changed = true
			"end_turn":
				engine.end_turn()
				changed = true
			"rewind":
				if engine.can_rewind():
					engine.rewind()
					changed = true
	if changed:
		Audio.play_sfx("card")
		_after_action()

func _on_net_coop_sync(state: Dictionary, events: Array, intents: Array) -> void:
	_net_state = state
	_net_intents = intents
	# Falls sich die Gegnerzahl geändert hat (neuer Kampf), widgets neu aufbauen
	var net_count: int = state.get("enemies", []).size()
	if _enemy_widgets.size() != net_count:
		for w in _enemy_widgets:
			(w["root"] as Control).queue_free()
		_enemy_widgets = []
		_build_enemies()
	_refresh()
	_process_events(events)
	_check_combat_over()

func _exit_tree() -> void:
	if Net.coop_combat_sync.is_connected(_on_net_coop_sync):
		Net.coop_combat_sync.disconnect(_on_net_coop_sync)

func _enemy_screen_pos(index: int) -> Vector2:
	if index < 0 or index >= _enemy_widgets.size():
		return Vector2(640, 240)
	var w: Dictionary = _enemy_widgets[index]
	return w["root"].position + Vector2(95, 120)

func _spawn_float(pos: Vector2, text: String, color: Color, size: int, delay: float) -> void:
	var label := UI.make_centered_label(text, size, color)
	label.position = pos - Vector2(80, 20)
	label.size = Vector2(160, 44)
	label.z_index = 50
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(label)
	label.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(label, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(label, "position:y", pos.y - 70.0, 0.8).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(label, "modulate:a", 0.0, 0.3)
	tw.tween_callback(label.queue_free)

func _flash_enemy(index: int, delay: float) -> void:
	if _reduce_fx():
		return
	if index < 0 or index >= _enemy_widgets.size():
		return
	var sprite: TextureButton = _enemy_widgets[index]["sprite"]
	var base := Color.WHITE
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(sprite, "modulate", Color(2.2, 1.6, 1.6), 0.07)
	tw.tween_property(sprite, "modulate", base, 0.25)

func _kill_enemy_visual(index: int, delay: float) -> void:
	if index < 0 or index >= _enemy_widgets.size():
		return
	var root: Control = _enemy_widgets[index]["root"]
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(root, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(root, "scale", Vector2(0.6, 0.6), 0.6).set_trans(Tween.TRANS_BACK)

func _shake(delay: float) -> void:
	if _reduce_fx():
		return
	var origin := position
	var tw := create_tween()
	tw.tween_interval(delay)
	for offset in [Vector2(10, 0), Vector2(-8, 3), Vector2(6, -2), Vector2(-3, 1), Vector2.ZERO]:
		tw.tween_property(self, "position", origin + offset, 0.05)

func _check_combat_over() -> void:
	if _over_handled:
		return
	if _remote:
		var st := _state()
		if str(st.get("result", "")).is_empty():
			return
		_over_handled = true
		_end_turn_btn.disabled = true
		_rewind_btn.disabled = true
		for w in _hand_widgets:
			w.playable = false
			w.queue_redraw()
		var victory_r := str(st["result"]) == "victory"
		var banner := "SIEG!" if victory_r else "NIEDERLAGE"
		_spawn_float(Vector2(640, 200), banner, UI.GOLD if victory_r else UI.CRIMSON, 56 if victory_r else 48, 0.2)
		# Der Host wertet den Sieg aus und wechselt beide Bildschirme (remote_screen_change).
		return
	if not engine.is_over():
		return
	_over_handled = true
	_end_turn_btn.disabled = true
	_rewind_btn.disabled = true
	for w in _hand_widgets:
		w.playable = false
		w.queue_redraw()
	var result := str(engine.get_state()["result"])
	var victory := result == "victory"
	var delay := 1.6
	if victory:
		_spawn_float(Vector2(640, 200), "SIEG!", UI.GOLD, 64, 0.2)
	else:
		_spawn_float(Vector2(640, 200), "NIEDERLAGE", UI.CRIMSON, 56, 0.2)
	var shards := int(engine.get_state().get("shards_earned", 0))
	Game.apply_combat_result(engine.get_state(), shards)
	await get_tree().create_timer(delay).timeout
	get_parent().on_combat_finished(node, victory, shards)

# ---------------------------------------------------------------- Tastatur & Effekte
func _unhandled_input(event: InputEvent) -> void:
	if _over_handled:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_keyboard_card(int(event.keycode) - int(KEY_1))
			get_viewport().set_input_as_handled()
		KEY_Q:
			_keyboard_target(0)
			get_viewport().set_input_as_handled()
		KEY_W:
			_keyboard_target(1)
			get_viewport().set_input_as_handled()
		KEY_E:
			_keyboard_target(2)
			get_viewport().set_input_as_handled()
		KEY_R:
			_on_rewind()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_on_end_turn()
			get_viewport().set_input_as_handled()

func _keyboard_card(index: int) -> void:
	var hand: Array = _state().get("hand", [])
	if index < 0 or index >= hand.size():
		return
	if index < _hand_widgets.size():
		_on_card_clicked(_hand_widgets[index])

func _keyboard_target(enemy_index: int) -> void:
	if selected_index < 0:
		return
	if enemy_index < 0 or enemy_index >= _enemy_widgets.size():
		return
	if int(_state()["enemies"][enemy_index]["hp"]) <= 0:
		return
	_play_card(selected_index, enemy_index)

func _reduce_fx() -> bool:
	return bool(Game.profile.get("reduce_fx", false))
