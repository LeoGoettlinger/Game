extends Node
## Audio-Manager: Musik-Loops + SFX, Lautstärke über Busse Master/Music/SFX.

var _music_player: AudioStreamPlayer
var _sfx_players: Array = []
var _current_music := ""

func _ready() -> void:
	_ensure_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	apply_volumes()

func _ensure_buses() -> void:
	# Standard: Bus 0 = Master ist vorhanden
	var names := []
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	if not ("Music" in names):
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if not ("SFX" in names):
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(Game.profile.get("volume_master", 1.0)))))
	_set_bus_db("Music", float(Game.profile.get("volume_music", 0.8)))
	_set_bus_db("SFX", float(Game.profile.get("volume_sfx", 1.0)))
	get_window().mode = Window.MODE_FULLSCREEN if Game.profile.get("fullscreen", false) else Window.MODE_WINDOWED

func _set_bus_db(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, linear)))

func play_music(track: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _current_music == track:
		return
	_current_music = track
	var path := "res://assets/audio/music_%s.wav" % track
	if not ResourceLoader.exists(path):
		_music_player.stop()
		return
	var stream := load(path) as AudioStreamWAV
	if stream:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size() / 2 # 16-bit Mono
		_music_player.stream = stream
		_music_player.play()

func stop_music() -> void:
	_current_music = ""
	_music_player.stop()

func play_sfx(name: String, pitch_var: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path := "res://assets/audio/sfx_%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return
	_sfx_players[0].stream = stream
	_sfx_players[0].play()

func duck_music(_seconds: float = 0.5) -> void:
	_set_bus_db("Music", float(Game.profile.get("volume_music", 0.8)) * 0.4)

func unduck_music() -> void:
	_set_bus_db("Music", float(Game.profile.get("volume_music", 0.8)))

func music_playing() -> bool:
	return _music_player.playing

func stop_all() -> void:
	stop_music()
	for player in _sfx_players:
		player.stop()
