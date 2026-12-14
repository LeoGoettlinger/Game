extends Control
## Zeitloser Marktplatz: Karten, ein Relikt, Heilung und Kartenentfernung.

var _stock: Array = []
var _relic_stock: String = ""
var _shop_rng := RandomNumberGenerator.new()
var _gold_label: Label

const CARD_PRICE := 55
const RELIC_PRICE := 140
const HEAL_PRICE := 45
const REMOVE_PRICE := 75

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_rng.seed = int(Game.run["seed"]) + int(Game.run["floor_reached"]) * 499 + 17
	_roll_stock()
	_build()

func _roll_stock() -> void:
	var pool: Array = DataStore.cards().keys()
	pool.sort()
	var options: Array = []
	var guard := 0
	while options.size() < 3 and guard < 500:
		guard += 1
		var pick: String = pool[_shop_rng.randi_range(0, pool.size() - 1)]
		if not (pick in options):
			options.append(pick)
	_stock = options
	_relic_stock = Game.random_unowned_relic(int(Game.run["seed"]) + int(Game.run["floor_reached"]) * 71 + 3)

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_menu.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# Kopfzeile
	var title := UI.make_centered_label("ZEITLOSER MARKT", 46, UI.GOLD)
	title.position = Vector2(0, 26)
	title.size = Vector2(1280, 64)
	add_child(title)
	var merchant := UI.make_centered_label("„Ah, ein Reisender durch die Zeit …“", 15, UI.VIOLET)
	merchant.position = Vector2(0, 88)
	merchant.size = Vector2(1280, 26)
	add_child(merchant)
	_gold_label = UI.make_centered_label("Gold: %d" % int(Game.run["gold"]), 22, UI.GOLD)
	_gold_label.position = Vector2(0, 118)
	_gold_label.size = Vector2(1280, 32)
	add_child(_gold_label)
	# Waren-Zeile
	var x := (1280 - (3 * 190 + 2 * 30)) / 2
	for i in _stock.size():
		var card_id: String = _stock[i]
		var def := DataStore.card_def(card_id)
		var col := VBoxContainer.new()
		col.position = Vector2(x + i * 220, 168)
		col.add_theme_constant_override("separation", 6)
		add_child(col)
		var widget := CardWidget.new()
		widget.setup(def, Vector2(176, 248))
		widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(widget)
		var buy := UI.make_button("%d Gold" % CARD_PRICE, UI.GOLD, 17, Vector2(150, 44))
		buy.icon = load("res://assets/textures/icon_gold.png")
		buy.expand_icon = true
		buy.pressed.connect(func(): _buy_card(card_id, buy))
		col.add_child(buy)
	# Dienstleistungen rechts unten
	var services := HBoxContainer.new()
	services.position = Vector2(340, 476)
	services.size = Vector2(600, 60)
	services.alignment = BoxContainer.ALIGNMENT_CENTER
	services.add_theme_constant_override("separation", 18)
	add_child(services)
	services.add_child(_make_service("Heile 30%% LP\n(%d Gold)" % HEAL_PRICE, "regen", UI.GREEN, _buy_heal))
	services.add_child(_make_service("Entferne 1 Karte\n(%d Gold)" % REMOVE_PRICE, "cross", UI.CRIMSON, _buy_remove))
	# Relikt
	if _relic_stock != "":
		var def: Dictionary = DataStore.relics()[_relic_stock]
		var relic_panel := HBoxContainer.new()
		relic_panel.position = Vector2(430, 356)
		relic_panel.size = Vector2(420, 60)
		relic_panel.alignment = BoxContainer.ALIGNMENT_CENTER
		relic_panel.add_theme_constant_override("separation", 12)
		add_child(relic_panel)
		relic_panel.add_child(UI.make_icon(str(def.get("icon", "gem")), 44, UI.GOLD))
		var relic_text := VBoxContainer.new()
		relic_panel.add_child(relic_text)
		var rn := UI.make_label(str(def.get("name", _relic_stock)), 15, UI.GOLD)
		relic_text.add_child(rn)
		var relic_desc := UI.make_label(str(def.get("desc", "")), 11, UI.DIM)
		relic_desc.custom_minimum_size = Vector2(230, 20)
		relic_text.add_child(relic_desc)
		var buy_relic := UI.make_button("%d Gold" % RELIC_PRICE, UI.GOLD, 14, Vector2(130, 40))
		relic_panel.add_child(buy_relic)
		buy_relic.pressed.connect(func(): _buy_relic(buy_relic))
	# Verlassen
	var leave := UI.make_button("MARKT VERLASSEN", UI.CYAN, 18, Vector2(300, 52))
	leave.position = Vector2((1280 - 300) / 2, 620)
	leave.pressed.connect(func():
		Audio.play_sfx("click")
		Game.complete_current_node()
		get_parent().show_map())
	add_child(leave)

func _make_service(label_text: String, icon: String, accent: Color, handler: Callable) -> Button:
	var b := UI.make_button(label_text.replace("\\n", "\n"), accent, 13, Vector2(260, 64))
	b.icon = load("res://assets/textures/icon_%s.png" % icon)
	b.expand_icon = true
	b.pressed.connect(handler)
	return b

func _refresh_gold() -> void:
	_gold_label.text = "Gold: %d" % int(Game.run["gold"])

func _buy_card(card_id: String, button: Button) -> void:
	if not Game.spend_gold(CARD_PRICE):
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Gold!", UI.CRIMSON)
		return
	Game.add_card_to_deck(card_id, false)
	Audio.play_sfx("gold")
	button.text = "VERKAUFT"
	button.disabled = true
	_refresh_gold()
	UI.toast(self, "„%s“ gekauft!" % DataStore.card_def(card_id)["name"], UI.GOLD)

func _buy_relic(button: Button) -> void:
	if _relic_stock == "":
		return
	if not Game.spend_gold(RELIC_PRICE):
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Gold!", UI.CRIMSON)
		return
	Game.add_relic(_relic_stock)
	_relic_stock = ""
	Audio.play_sfx("upgrade")
	button.text = "VERKAUFT"
	button.disabled = true
	_refresh_gold()
	UI.toast(self, "Relikt erworben!", UI.GOLD)

func _buy_heal() -> void:
	if not Game.spend_gold(HEAL_PRICE):
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Gold!", UI.CRIMSON)
		return
	var amount: int = max(1, int(round(Game.run["max_hp"] * 0.3)))
	Game.heal_run(amount)
	Audio.play_sfx("heal")
	_refresh_gold()
	UI.toast(self, "+%d LP" % amount, UI.GREEN)

func _buy_remove() -> void:
	if not Game.spend_gold(REMOVE_PRICE):
		Audio.play_sfx("error")
		UI.toast(self, "Nicht genug Gold!", UI.CRIMSON)
		return
	_refresh_gold()
	Audio.play_sfx("click")
	var overlay := DeckOverlay.new(Game.run["deck"], "remove")
	overlay.card_picked.connect(func(index: int):
		var removed: Dictionary = Game.run["deck"][index]
		Game.run["deck"].remove_at(index)
		Audio.play_sfx("click")
		UI.toast(self, "„%s“ vergessen …" % DataStore.card_def(removed["id"], removed.get("upgraded", false))["name"], UI.DIM))
	overlay.closed.connect(func():
		# Keine Karte gewählt → Gold erstatten
		Game.run["gold"] = int(Game.run["gold"]) + REMOVE_PRICE
		_refresh_gold())
	add_child(overlay)
