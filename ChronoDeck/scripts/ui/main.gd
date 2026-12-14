extends Control
## Wurzel-Controller: verwaltet Screen-Wechsel & globalen Lauf-Fluss.

const MenuScreen = preload("res://scripts/ui/screens/menu.gd")
const MapScreen = preload("res://scripts/ui/screens/map_screen.gd")
const CombatScreen = preload("res://scripts/ui/screens/combat_screen.gd")
const RewardScreen = preload("res://scripts/ui/screens/reward_screen.gd")
const ShopScreen = preload("res://scripts/ui/screens/shop_screen.gd")
const RestScreen = preload("res://scripts/ui/screens/rest_screen.gd")
const EventScreen = preload("res://scripts/ui/screens/event_screen.gd")
const EndScreen = preload("res://scripts/ui/screens/end_screen.gd")
const NetLobby = preload("res://scripts/ui/screens/net_lobby.gd")
const MetaScreen = preload("res://scripts/ui/screens/meta_screen.gd")

var current: Control = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Net.match_started.connect(_on_match_started)
	Net.remote_screen_change.connect(_on_remote_screen)
	Net.connection_lost.connect(_on_net_connection_lost)
	show_menu()

func _clear() -> void:
	if current:
		current.hide()
		current.process_mode = Node.PROCESS_MODE_DISABLED
		current.queue_free()
		current = null

func _show(screen: Control) -> void:
	_clear()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.size = get_viewport_rect().size
	add_child(screen)
	current = screen
	UI.tween_in(screen, 0.3)

func show_menu() -> void:
	Game.has_run = false
	Audio.play_music("menu")
	_show(MenuScreen.new())

func show_multiplayer() -> void:
	Audio.play_sfx("click")
	_show(NetLobby.new())

func _on_match_started(_seed: int, _mode: String) -> void:
	Audio.play_music("menu")
	show_map()

func _on_remote_screen(screen: String, payload: Dictionary) -> void:
	# Gast folgt dem Bildschirmwechsel des Hosts.
	match screen:
		"map": show_map()
		"combat":
			# Verhindere, dass der Gast veralteten Kampfzustand rendert,
			# bevor der erste Sync des Hosts ankommt.
			Net.coop_state.clear()
			Net.coop_intents.clear()
			Net.last_coop_events.clear()
			show_combat(payload)
		"reward": show_reward(payload)
		"shop": show_shop()
		"rest": show_rest()
		"event": show_event(payload)
		"end": show_end(str(payload.get("result", "defeat")))
		"menu": show_menu()

func _on_net_connection_lost(reason: String) -> void:
	var toast_host := UI.make_centered_label(reason, 16, UI.CRIMSON)
	toast_host.position = Vector2(290, 20)
	toast_host.size = Vector2(700, 30)
	toast_host.z_index = 100
	add_child(toast_host)
	get_tree().create_timer(2.5).timeout.connect(toast_host.queue_free)
	var coop_or_invalid := Net.mode == "coop" or not Game.has_run
	if coop_or_invalid:
		# Coop bricht ohne Host zusammen; VS darf solo weitergespielt werden.
		Net.reset()
		show_menu()

func _coop_publish(screen: String, payload: Dictionary) -> void:
	if Net.coop_is_host():
		Net.coop_publish_run()
		Net.coop_publish_screen(screen, payload)

func start_run(daily: bool = false) -> void:
	var seed := 0
	if daily:
		# Täglicher Lauf: Seed aus heutigem Datum
		var date := Time.get_date_dict_from_system()
		seed = int(date["year"]) * 10000 + int(date["month"]) * 100 + int(date["day"])
	Game.start_new_run(seed, daily)
	Audio.play_sfx("click")
	show_map()

func show_map() -> void:
	Audio.play_music("menu")
	_show(MapScreen.new())
	Net.report_progress()
	_coop_publish("map", {})

func show_combat(node: Dictionary) -> void:
	var is_boss: bool = node["type"] == "boss"
	if is_boss:
		Audio.play_music("boss")
	else:
		Audio.play_music("combat")
	var s := CombatScreen.new()
	s.setup(node)
	_coop_publish("combat", node)
	_show(s)

func show_reward(node: Dictionary) -> void:
	var s := RewardScreen.new()
	s.setup(node)
	_show(s)
	_coop_publish("reward", node)

func show_shop() -> void:
	_show(ShopScreen.new())
	_coop_publish("shop", {})

func show_rest() -> void:
	_show(RestScreen.new())
	_coop_publish("rest", {})

func show_event(node: Dictionary) -> void:
	_show(EventScreen.new())
	_coop_publish("event", node)

func show_end(result: String) -> void:
	if result == "victory":
		Audio.play_music("menu")
	else:
		Audio.stop_music()
	var s := EndScreen.new()
	s.setup(result)
	_show(s)
	Net.report_finish()
	_coop_publish("end", {"result": result})

func show_meta() -> void:
	_show(MetaScreen.new())

## Vom CombatScreen aufgerufen, wenn der Kampf vorbei ist.
func on_combat_finished(node: Dictionary, victory: bool, shards: int) -> void:
	if victory:
		Game.complete_current_node()
		Audio.play_sfx("victory")
		if node["type"] == "boss":
			Game.end_run("victory")
			show_end("victory")
		else:
			show_reward(node)
	else:
		Audio.play_sfx("defeat")
		Game.end_run("defeat")
		show_end("defeat")
