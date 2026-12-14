extends Node
class_name CloudflaredTunnel
## Startet einen Cloudflare-Quick-Tunnel (trycloudflare.com) für den lokalen Spielserver.
## Nutzt das gebündelte (ins pck eingebettete und nach user:// extrahierte) cloudflared,
## falls vorhanden, sonst ein System-cloudflared aus dem PATH.
##
## Verwendung:
##   var tun := CloudflaredTunnel.new()
##   add_child(tun)
##   tun.tunnel_ready.connect(func(code): ...)
##   tun.tunnel_failed.connect(func(reason): ...)
##   tun.start(port)
##   ...
##   tun.stop()

signal tunnel_ready(code: String, full_url: String)
signal tunnel_failed(reason: String)
signal tunnel_log_line(line: String)

const TUNNEL_URL_TIMEOUT := 40.0

var _pid: int = -1
var _stdout: FileAccess = null
var _stderr: FileAccess = null
var _port: int = 0
var _elapsed: float = 0.0
var _ready_emitted: bool = false
var _edge_connected := false
var _room_code := ""
var _last_error := ""
var _buffers: Array[String] = ["", ""]

## Pfad zur cloudflared-Binary (extrahiert nach user://, falls gebündelt).
static func bundled_rel_path() -> String:
	match OS.get_name():
		"Windows":
			return "bundled/cloudflared/windows/cloudflared.exe"
		"Linux":
			return "bundled/cloudflared/linux/cloudflared"
		"macOS":
			# Universal-Build: Architektur zur Laufzeit bestimmen (Engine-Feature)
			if OS.has_feature("arm64"):
				return "bundled/cloudflared/darwin-arm64/cloudflared"
			return "bundled/cloudflared/darwin-amd64/cloudflared"
	return ""

## Extrahiert das gebündelte cloudflared nach user://cloudflared_bin/. Liefert Pfad oder "".
static func ensure_binary() -> String:
	var dest_dir := "user://cloudflared_bin"
	var exe_name := "cloudflared.exe" if OS.get_name() == "Windows" else "cloudflared"
	var dest := "%s/%s" % [dest_dir, exe_name]
	if FileAccess.file_exists(dest):
		_make_executable_if_needed(dest)
		return dest
	DirAccess.make_dir_recursive_absolute(dest_dir)
	var rel := bundled_rel_path()
	var src := "res://" + rel
	if FileAccess.file_exists(src):
		var f := FileAccess.open(src, FileAccess.READ)
		var out := FileAccess.open(dest, FileAccess.WRITE)
		if f != null and out != null:
			out.store_buffer(f.get_buffer(f.get_length()))
			f.close()
			out.close()
			_make_executable_if_needed(dest)
			return dest
	# Fallback: System-cloudflared im PATH?
	for candidate in _system_candidates():
		if FileAccess.file_exists(candidate):
			return candidate
	return ""

static func _system_candidates() -> Array:
	match OS.get_name():
		"Windows":
			return ["C:/Program Files (x86)/cloudflared/cloudflared.exe", "C:/Program Files/cloudflared/cloudflared.exe"]
		"macOS":
			return ["/usr/local/bin/cloudflared", "/opt/homebrew/bin/cloudflared"]
		"Linux":
			return ["/usr/local/bin/cloudflared", "/usr/bin/cloudflared"]
	return []

static func _make_executable_if_needed(path: String) -> void:
	if OS.get_name() == "Windows":
		return
	# Godot hat kein direktes chmod; Umweg über OS.execute (nur unix).
	OS.execute("chmod", PackedStringArray(["755", ProjectSettings.globalize_path(path)]))

func is_available() -> bool:
	return ensure_binary() != ""

func start(port: int) -> void:
	stop()
	_port = port
	_elapsed = 0.0
	_ready_emitted = false
	_edge_connected = false
	_room_code = ""
	_last_error = ""
	_buffers = ["", ""]
	var exe := ensure_binary()
	if exe.is_empty():
		tunnel_failed.emit("cloudflared wurde nicht gefunden.\nDas gebündelte Binary fehlt und es ist keine System-Installation vorhanden.")
		return
	var abs_exe := ProjectSettings.globalize_path(exe) if (exe.begins_with("user://") or exe.begins_with("res://")) else exe
	var args := PackedStringArray(["tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port])
	var pipes: Dictionary = OS.execute_with_pipe(abs_exe, args, false)
	if pipes.is_empty():
		tunnel_failed.emit("cloudflared konnte nicht gestartet werden (%s)." % abs_exe)
		return
	_pid = int(pipes.get("pid", -1))
	_stdout = pipes.get("stdio")
	_stderr = pipes.get("stderr")
	set_process(true)

func stop() -> void:
	set_process(false)
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	_stdout = null
	_stderr = null

func _process(delta: float) -> void:
	_elapsed += delta
	_drain_pipes()
	if not OS.is_process_running(_pid):
		stop()
		var reason := "cloudflared wurde unerwartet beendet."
		if _last_error.contains("status 429"):
			reason = "Cloudflare lehnt neue Räume vorübergehend ab (HTTP 429). Bitte später erneut versuchen."
		tunnel_failed.emit(reason + _failure_detail())
	elif not _ready_emitted and _elapsed > TUNNEL_URL_TIMEOUT:
		stop()
		tunnel_failed.emit("Timeout beim Aufbau des Cloudflare-Tunnels.\nPrüfe deine Internetverbindung." + _failure_detail())

func _failure_detail() -> String:
	return "" if _last_error.is_empty() else "\ncloudflared: " + _last_error

func _drain_pipes() -> void:
	var streams: Array[FileAccess] = [_stdout, _stderr]
	for i in streams.size():
		var stream := streams[i]
		if stream == null:
			continue
		var available := mini(stream.get_length(), 65536)
		if available <= 0:
			continue
		_buffers[i] += stream.get_buffer(available).get_string_from_utf8()
		var lines := _buffers[i].split("\n")
		_buffers[i] = lines[lines.size() - 1].right(65536)
		for j in lines.size() - 1:
			_handle_line(lines[j].strip_edges())

func _handle_line(line: String) -> void:
	if line.is_empty():
		return
	tunnel_log_line.emit(line)
	if line.contains(" ERR ") or line.contains("failed to request quick Tunnel") or line.contains("quick tunnel provisioning failed"):
		_last_error = line.left(240)
	var code := NetUtils.parse_tunnel_url_line(line)
	if not code.is_empty():
		_room_code = code
	if line.contains("Registered tunnel connection"):
		_edge_connected = true
	if not _ready_emitted and _edge_connected and not _room_code.is_empty():
		_ready_emitted = true
		tunnel_ready.emit(_room_code, "https://%s.trycloudflare.com" % _room_code)
