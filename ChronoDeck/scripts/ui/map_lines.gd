class_name MapLines
extends Control
## Zeichnet die Verbindungslinien des Akt-Pfads (in _draw).

var _map: Dictionary = {}
var _completed: Array = []
var _available: Array = []
var _pos_fn: Callable

func setup(map: Dictionary, completed: Array, available: Array, pos_fn: Callable) -> void:
	_map = map
	_completed = completed
	_available = available
	_pos_fn = pos_fn
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	for e in _map.get("edges", []):
		var a_id := int(e[0])
		var b_id := int(e[1])
		var a: Dictionary = {}
		var b: Dictionary = {}
		for n in _map["nodes"]:
			if int(n["id"]) == a_id:
				a = n
			elif int(n["id"]) == b_id:
				b = n
		if a.is_empty() or b.is_empty():
			continue
		var pa: Vector2 = _pos_fn.call(a)
		var pb: Vector2 = _pos_fn.call(b)
		var unlocked: bool = (a_id in _completed) and ((b_id in _available) or (b_id in _completed))
		var color := Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.75) if unlocked else Color(0.45, 0.45, 0.60, 0.35)
		draw_line(pa, pb, color, 4.0 if unlocked else 2.5, true)
