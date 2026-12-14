class_name CombatEngine
extends RefCounted
## Reiner, Node-freier Kampflogik-Kern (Slay-the-Spire-artig).
## Vollständig headless testbar via tests/test_runner.gd.
## Die UI pollt get_state() und konsumiert Events über take_events().

var state: Dictionary = {}
var events: Array = []
var _snapshot: Dictionary = {}
var _uid_counter: int = 1
var rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- Setup
func new_combat(player: Dictionary, deck: Array, relic_ids: Array, enemy_ids: Array, seed_value: int = 0) -> void:
	# player: {hp, max_hp, gold, fragments, attack_bonus}
	rng.seed = seed_value if seed_value != 0 else int(Time.get_unix_time_from_system()) & 0x7fffffff
	state = {
		"turn": 0,
		"gold_earned": 0,
		"shards_earned": 0,
		"fragments": int(player.get("fragments", 0)),
		"over": false,
		"result": "", # "victory" | "defeat"
		"last_card": {},
		"free_rewind_used": false,
		"revive_used": false,
		"vigor_used": false,
		"relics": relic_ids.duplicate(),
		"attack_bonus": int(player.get("attack_bonus", 0)),
		"player": {
			"hp": int(player["hp"]), "max_hp": int(player["max_hp"]),
			"block": int(player.get("starting_block", 0)), "energy": 0, "max_energy": 3,
			"strength": 0, "weak": 0, "vulnerable": 0, "poison": 0,
			"thorns": 0, "regen": 0,
		},
		"enemies": [],
		"draw_pile": [], "hand": [], "discard_pile": [], "exhaust_pile": [],
	}
	# Relics: Energie-Bonus sofort
	if _has_relic("storm_battery"):
		state["player"]["max_energy"] += 1
	else:
		state["player"]["max_energy"] += int(player.get("max_energy_bonus", 0))
	# Gegner instanziieren
	var enemy_defs := DataStore.enemies()
	for eid in enemy_ids:
		var d: Dictionary = enemy_defs[eid]
		state["enemies"].append({
			"id": eid, "name": d["name"], "sprite": d["sprite"], "tier": d["tier"],
			"hp": int(d["max_hp"]), "max_hp": int(d["max_hp"]), "block": 0,
			"move_index": 0, "strength": 0, "weak": 0, "vulnerable": 0,
			"poison": 0, "stun": 0, "regen": 0, "gold": d.get("gold", [8, 14]),
			"shards": int(d.get("shards", 1)),
		})
	# Deck mischen
	var deck_copy := deck.duplicate(true)
	_shuffle(deck_copy)
	for card in deck_copy:
		card["uid"] = _next_uid()
		state["draw_pile"].append(card)
	# Kampfbeginn-Relics
	if _has_relic("hourglass_shard"):
		state["fragments"] += 1
		_log("relic", {"relic": "hourglass_shard"})
	if _has_relic("chrono_core"):
		for e in state["enemies"]:
			if e["tier"] == "elite" or e["tier"] == "boss":
				state["fragments"] += 1
				_log("relic", {"relic": "chrono_core"})
				break
	if _has_relic("thorn_vest"):
		state["player"]["thorns"] += 2
		_log("relic", {"relic": "thorn_vest"})
	if _has_relic("war_drum"):
		state["player"]["strength"] += 1
		_log("relic", {"relic": "war_drum"})

func start() -> void:
	_begin_player_turn()

func get_state() -> Dictionary:
	return state

func take_events() -> Array:
	var e: Array = events
	events = []
	return e

func is_over() -> bool:
	return state["over"]

# ---------------------------------------------------------------- Spielerzug
func _begin_player_turn() -> void:
	state["turn"] += 1
	var p: Dictionary = state["player"]
	# Statuseffecte zu Zugbeginn
	if p["poison"] > 0:
		_damage_player_raw(p["poison"], "poison")
		p["poison"] = max(0, p["poison"] - 1)
	if p["regen"] > 0:
		p["hp"] = min(int(p["max_hp"]), int(p["hp"]) + int(p["regen"]))
		p["regen"] = max(0, p["regen"] - 1)
	p["weak"] = max(0, int(p["weak"]) - 1)
	p["vulnerable"] = max(0, int(p["vulnerable"]) - 1)
	if _check_player_death():
		return
	# Runde beginnt: Block zurücksetzen, Energie aufladen
	p["block"] = 0
	if _has_relic("gear_heart"):
		p["block"] += 2
	if state["turn"] == 1 and _has_relic("iron_idol"):
		p["block"] += 5
		_log("relic", {"relic": "iron_idol"})
	p["energy"] = p["max_energy"]
	_log("turn_begin", {"turn": state["turn"]})
	# Karten ziehen (erste Runde + Spielers Marke)
	var draw_count := 5
	if state["turn"] == 1 and _has_relic("gamblers_token"):
		draw_count += 1
	_draw_cards(draw_count)
	# Snapshot für Zurückspulen: vollständiger Zustand zu Zugbeginn (Hand, Energie, Blöcke)
	_snapshot = _deep_copy(state)

func end_turn() -> void:
	if state["over"]:
		return
	# Hand ablegen
	var discarded: int = state["hand"].size()
	state["discard_pile"].append_array(state["hand"])
	state["hand"] = []
	if discarded > 0:
		_log("discard_hand", {})
	# Gegner handeln
	for i in state["enemies"].size():
		var e: Dictionary = state["enemies"][i]
		if e["hp"] <= 0:
			continue
		if e["poison"] > 0:
			_damage_enemy_raw(i, e["poison"], "poison")
			e["poison"] = max(0, int(e["poison"]) - 1)
		if e["regen"] > 0:
			e["hp"] = min(int(e["max_hp"]), int(e["hp"]) + int(e["regen"]))
			e["regen"] = max(0, int(e["regen"]) - 1)
		if _check_victory():
			return
		if e["stun"] > 0:
			e["stun"] = max(0, int(e["stun"]) - 1)
			_log("stunned", {"enemy_index": i, "name": e["name"]})
		else:
			_execute_enemy_move(i)
			if _check_player_death():
				return
		# Status-Counter reduzieren & nächsten Zug planen
		e["weak"] = max(0, int(e["weak"]) - 1)
		e["vulnerable"] = max(0, int(e["vulnerable"]) - 1)
		_advance_enemy_move(i)
	if _check_victory():
		return
	_begin_player_turn()

# ---------------------------------------------------------------- Karten spielen
func can_play(hand_index: int) -> bool:
	if state["over"]:
		return false
	var hand: Array = state["hand"]
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var def := DataStore.card_def(hand[hand_index]["id"], hand[hand_index].get("upgraded", false))
	return int(def["cost"]) <= int(state["player"]["energy"])

func play_card(hand_index: int, target_index: int = 0) -> bool:
	if not can_play(hand_index):
		_log("error", {"reason": "not_enough_energy"})
		return false
	var hand: Array = state["hand"]
	var card: Dictionary = hand[hand_index]
	var def := DataStore.card_def(card["id"], card.get("upgraded", false))
	state["player"]["energy"] -= int(def["cost"])
	hand.remove_at(hand_index)
	_log("card_played", {"id": def["id"], "name": def["name"], "upgraded": def["upgraded"], "cost": def["cost"]})
	_apply_effects(def.get("effects", []), target_index, def)
	# Ablage / Erschöpfung
	if def.get("exhaust", false):
		state["exhaust_pile"].append(card)
		_log("exhaust", {"id": def["id"]})
		if _has_relic("ancient_gear"):
			state["fragments"] += 1
			_log("relic", {"relic": "ancient_gear"})
	else:
		state["discard_pile"].append(card)
	# Echo-Karten überschreiben das letzte gespielte nicht
	var is_echo := false
	for fx in def.get("effects", []):
		if fx.get("kind") == "repeat_last":
			is_echo = true
	if not is_echo:
		state["last_card"] = {"id": def["id"], "upgraded": def["upgraded"]}
	_check_victory()
	return true

func _apply_effects(effects: Array, target_index: int, source_def: Dictionary) -> void:
	for fx in effects:
		match fx.get("kind", ""):
			"damage":
				_deal_damage_to_enemy(target_index, int(fx["amount"]) + int(state["attack_bonus"]))
			"damage_per_fragment":
				_deal_damage_to_enemy(target_index, int(fx["amount"]) * int(state["fragments"]) + int(state["attack_bonus"]))
			"damage_block":
				_deal_damage_to_enemy(target_index, int(state["player"]["block"]) + int(state["attack_bonus"]))
			"block":
				state["player"]["block"] = int(state["player"]["block"]) + int(fx["amount"])
				_log("block", {"amount": fx["amount"]})
			"heal":
				_heal_player(int(fx["amount"]))
			"draw":
				_draw_cards(int(fx["amount"]))
			"energy":
				state["player"]["energy"] = int(state["player"]["energy"]) + int(fx["amount"])
				_log("energy", {"amount": fx["amount"]})
			"fragment":
				state["fragments"] = max(0, int(state["fragments"]) + int(fx["amount"]))
				_log("fragment", {"amount": fx["amount"], "total": state["fragments"]})
			"self_damage":
				_damage_player_raw(int(fx["amount"]), "self")
			"status":
				_apply_status(fx, target_index)
			"repeat_last":
				var last_def: Dictionary = state.get("last_card", {})
				if last_def.is_empty():
					_log("error", {"reason": "nothing_to_echo"})
				else:
					var echo := DataStore.card_def(last_def["id"], last_def.get("upgraded", false))
					_log("echo", {"id": echo["id"], "name": echo["name"]})
					_apply_effects(echo.get("effects", []), target_index, echo)
		_check_victory()

func _apply_status(fx: Dictionary, target_index: int) -> void:
	var status: String = fx["status"]
	var amount := int(fx["amount"])
	var target: String = fx.get("target", "enemy")
	match target:
		"self":
			var p: Dictionary = state["player"]
			p[status] = int(p.get(status, 0)) + amount
			_log("status", {"target": "player", "status": status, "amount": amount})
		"enemy":
			var e := _get_enemy(target_index)
			if e.is_empty(): return
			if status == "strength" or status == "regen":
				e[status] = int(e.get(status, 0)) + amount
			else:
				e[status] = int(e.get(status, 0)) + amount
			_log("status", {"target": "enemy", "status": status, "amount": amount, "enemy_index": target_index})
		"all_enemies":
			for i in state["enemies"].size():
				var e: Dictionary = state["enemies"][i]
				if e["hp"] > 0:
					e[status] = int(e.get(status, 0)) + amount
					_log("status", {"target": "enemy", "status": status, "amount": amount, "enemy_index": i})
		"player":
			var p: Dictionary = state["player"]
			p[status] = int(p.get(status, 0)) + amount
			_log("status", {"target": "player", "status": status, "amount": amount})

# ---------------------------------------------------------------- Schadensmodell
func _deal_damage_to_enemy(target_index: int, base_amount: int) -> void:
	var e := _get_enemy(target_index)
	if e.is_empty() or e["hp"] <= 0:
		return
	var amount := float(base_amount + int(state["player"]["strength"]))
	if int(state["player"]["weak"]) > 0:
		amount *= 0.75
	if int(e["vulnerable"]) > 0:
		amount *= 1.5
		if _has_relic("void_lens"):
			amount *= 1.25
	amount = max(0.0, round(amount))
	_damage_enemy_raw(target_index, int(amount), "attack")

func _damage_enemy_raw(target_index: int, amount: int, source: String) -> void:
	var e: Dictionary = state["enemies"][target_index]
	if e["hp"] <= 0:
		return
	var remaining := amount
	if int(e["block"]) > 0:
		var absorbed: int = min(int(e["block"]), remaining)
		e["block"] -= absorbed
		remaining -= absorbed
		_log("block_hit", {"target": "enemy", "amount": absorbed, "enemy_index": target_index})
	if remaining > 0:
		e["hp"] = max(0, int(e["hp"]) - remaining)
		_log("damage", {"target": "enemy", "amount": remaining, "enemy_index": target_index, "source": source})
	if e["hp"] <= 0:
		_on_enemy_death(target_index)

func _damage_player_raw(amount: int, source: String) -> void:
	var p: Dictionary = state["player"]
	var remaining := amount
	if int(p["block"]) > 0:
		var absorbed: int = min(int(p["block"]), remaining)
		p["block"] -= absorbed
		remaining -= absorbed
		_log("block_hit", {"target": "player", "amount": absorbed})
	if remaining > 0:
		p["hp"] = max(0, int(p["hp"]) - remaining)
		_log("damage", {"target": "player", "amount": remaining, "source": source})

func _heal_player(amount: int) -> void:
	var p: Dictionary = state["player"]
	var before := int(p["hp"])
	p["hp"] = min(int(p["max_hp"]), before + amount)
	_log("heal", {"amount": int(p["hp"]) - before})

func _check_player_death() -> bool:
	var p: Dictionary = state["player"]
	if int(p["hp"]) > 0:
		return false
	if _has_relic("phoenix_feather") and not state["revive_used"]:
		state["revive_used"] = true
		p["hp"] = 1
		_log("phoenix", {})
		return false
	state["over"] = true
	state["result"] = "defeat"
	_log("defeat", {})
	return true

func _on_enemy_death(index: int) -> void:
	var e: Dictionary = state["enemies"][index]
	_log("enemy_death", {"enemy_index": index, "name": e["name"], "gold": _enemy_gold(e)})
	state["gold_earned"] = int(state["gold_earned"]) + _enemy_gold(e)
	state["shards_earned"] = int(state["shards_earned"]) + int(e["shards"])
	if _has_relic("blood_gear"):
		_heal_player(2)
	if _has_relic("vigor_chalice") and not state.get("vigor_used", false):
		state["vigor_used"] = true
		_heal_player(6)
		_log("relic", {"relic": "vigor_chalice"})

func _enemy_gold(e: Dictionary) -> int:
	var g: Array = e["gold"]
	var base := rng.randi_range(int(g[0]), int(g[1]))
	if _has_relic("gilded_core"):
		base = int(round(base * 1.25))
	return base

func _check_victory() -> bool:
	if state["over"]:
		return true
	for e in state["enemies"]:
		if int(e["hp"]) > 0:
			return false
	state["over"] = true
	state["result"] = "victory"
	_log("victory", {"gold": state["gold_earned"], "shards": state["shards_earned"]})
	return true

# ---------------------------------------------------------------- Gegner
func _execute_enemy_move(index: int) -> void:
	var e: Dictionary = state["enemies"][index]
	var def: Dictionary = DataStore.enemies()[e["id"]]
	var moves: Array = def["moves"]
	var move: Dictionary = moves[int(e["move_index"]) % moves.size()]
	_log("enemy_move", {"enemy_index": index, "name": e["name"], "move": move["name"]})
	for fx in move.get("effects", []):
		match fx.get("kind", ""):
			"damage":
				var amount := float(int(fx["amount"]) + int(e["strength"]))
				if int(e["weak"]) > 0:
					amount *= 0.75
				if int(state["player"]["vulnerable"]) > 0:
					amount *= 1.5
				amount = max(0.0, round(amount))
				_damage_player_raw(int(amount), "enemy")
				# Dornen zurückschlagen
				if int(state["player"]["thorns"]) > 0 and e["hp"] > 0:
					_damage_enemy_raw(index, int(state["player"]["thorns"]), "thorns")
			"block":
				e["block"] = int(e["block"]) + int(fx["amount"])
				_log("block", {"target": "enemy", "amount": fx["amount"], "enemy_index": index})
			"heal":
				e["hp"] = min(int(e["max_hp"]), int(e["hp"]) + int(fx["amount"]))
				_log("heal", {"target": "enemy", "amount": fx["amount"], "enemy_index": index})
			"status":
				_apply_enemy_status(fx, index)

func _apply_enemy_status(fx: Dictionary, index: int) -> void:
	var status: String = fx["status"]
	var amount := int(fx["amount"])
	var target: String = fx.get("target", "player")
	if target == "self":
		var e: Dictionary = state["enemies"][index]
		e[status] = int(e.get(status, 0)) + amount
		_log("status", {"target": "enemy", "status": status, "amount": amount, "enemy_index": index})
	else:
		var p: Dictionary = state["player"]
		p[status] = int(p.get(status, 0)) + amount
		_log("status", {"target": "player", "status": status, "amount": amount})

func _advance_enemy_move(index: int) -> void:
	var e: Dictionary = state["enemies"][index]
	var def: Dictionary = DataStore.enemies()[e["id"]]
	var moves: Array = def["moves"]
	if str(def.get("ai", "cycle")) == "random":
		e["move_index"] = rng.randi_range(0, moves.size() - 1)
	else:
		e["move_index"] = (int(e["move_index"]) + 1) % moves.size()

func get_enemy_intent(index: int) -> Dictionary:
	var e := _get_enemy(index)
	if e.is_empty():
		return {}
	var def: Dictionary = DataStore.enemies()[e["id"]]
	var moves: Array = def["moves"]
	var move: Dictionary = moves[int(e["move_index"]) % moves.size()]
	var dmg := 0
	var has_block := false
	var has_heal := false
	var has_status := false
	for fx in move.get("effects", []):
		match fx.get("kind", ""):
			"damage":
				var amount := float(int(fx["amount"]) + int(e["strength"]))
				if int(e["weak"]) > 0:
					amount *= 0.75
				dmg += int(round(amount))
			"block": has_block = true
			"heal": has_heal = true
			"status": has_status = true
	return {"name": move["name"], "damage": dmg, "block": has_block, "heal": has_heal, "status": has_status, "stunned": int(e["stun"]) > 0}

func _get_enemy(index: int) -> Dictionary:
	if index < 0 or index >= state["enemies"].size():
		return {}
	return state["enemies"][index]

# ---------------------------------------------------------------- Zurückspulen
func rewind_cost() -> int:
	if _has_relic("chronos_watch") and not state["free_rewind_used"]:
		return 0
	return 1

func can_rewind() -> bool:
	if state["over"] or _snapshot.is_empty():
		return false
	return int(state["fragments"]) >= rewind_cost()

func rewind() -> bool:
	if not can_rewind():
		_log("error", {"reason": "cannot_rewind"})
		return false
	var cost := rewind_cost()
	var cur_fragments := int(state["fragments"])
	var free_rewind_used: bool = state["free_rewind_used"] or cost == 0
	state = _deep_copy(_snapshot)
	state["free_rewind_used"] = free_rewind_used
	state["fragments"] = cur_fragments - cost
	events.append({"kind": "rewind", "cost": cost})
	return true

# ---------------------------------------------------------------- Hilfsfunktionen
func _draw_cards(amount: int) -> void:
	for i in amount:
		if state["draw_pile"].is_empty():
			if state["discard_pile"].is_empty():
				_log("deck_empty", {})
				return
			state["draw_pile"] = state["discard_pile"].duplicate(true)
			state["discard_pile"] = []
			_shuffle(state["draw_pile"])
			_log("reshuffle", {})
		var card: Dictionary = state["draw_pile"].pop_back()
		state["hand"].append(card)
		_log("draw", {"id": card["id"]})

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _has_relic(id: String) -> bool:
	for r in state.get("relics", []):
		if r == id:
			return true
	return false

func _next_uid() -> int:
	_uid_counter += 1
	return _uid_counter

func _log(kind: String, data: Dictionary) -> void:
	var entry := {"kind": kind}
	for k in data:
		entry[k] = data[k]
	events.append(entry)

func _deep_copy(v):
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _deep_copy(v[k])
		return d
	elif v is Array:
		var a := []
		for item in v:
			a.append(_deep_copy(item))
		return a
	return v
