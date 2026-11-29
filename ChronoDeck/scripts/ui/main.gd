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
const MetaScreen = preload("res://scripts/ui/screens/meta_screen.gd")

var current: Control = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	show_menu()

func _clear() -> void:
	if current:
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

func show_combat(node: Dictionary) -> void:
	var is_boss := node["type"] == "boss"
	var is_elite := node["type"] == "elite"
	if is_boss:
		Audio.play_music("boss")
	else:
		Audio.play_music("combat")
	var s := CombatScreen.new()
	s.setup(node)
	_show(s)

func show_reward(node: Dictionary) -> void:
	var s := RewardScreen.new()
	s.setup(node)
	_show(s)

func show_shop() -> void:
	_show(ShopScreen.new())

func show_rest() -> void:
	_show(RestScreen.new())

func show_event(node: Dictionary) -> void:
	_show(EventScreen.new())

func show_end(result: String) -> void:
	if result == "victory":
		Audio.play_music("menu")
	else:
		Audio.stop_music()
	var s := EndScreen.new()
	s.setup(result)
	_show(s)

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
