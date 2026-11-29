class_name NetUtils
## Reine Hilfsfunktionen für den Multiplayer-Stack (keine Abhängigkeit von Szenen/Autoloads).
## Wird von NetManager und den Tests genutzt.

## Normalisiert eine Raumcode-/Tunnel-Eingabe des Mitspielers.
## Akzeptiert: "myapp123", "myapp123.trycloudflare.com",
## "https://myapp123.trycloudflare.com", "wss://...", mit Slashes/Leerzeichen drumherum.
## Liefert den reinen Hostnamen-Mittelteil ("myapp123") oder "" bei ungültiger Eingabe.
static func normalize_room_code(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	if s.is_empty():
		return ""
	# Schema entfernen (http/https/ws/wss, mit optionalem ://)
	for prefix in ["https://", "http://", "wss://", "ws://"]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	# Restliches nach dem ersten "/" verwerfen (Pfade/Fragmente)
	var slash := s.find("/")
	if slash >= 0:
		s = s.substr(0, slash)
	# Port abschneiden, falls jemand einen angibt
	var colon := s.find(":")
	if colon >= 0:
		s = s.substr(0, colon)
	# Vollständige trycloudflare.com-Domain auf den Mittelteil reduzieren
	var suffix := ".trycloudflare.com"
	if s.ends_with(suffix):
		s = s.substr(0, s.length() - suffix.length())
	# "www." o.ä. tolerieren wir nicht stillschweigend, aber wir entfernen führende Punkte
	s = s.strip_edges().trim_prefix(".")
	if not is_valid_room_code(s):
		return ""
	return s

## Gültiges Cloudflare-Try-Tunnel-Subdomain-Pattern: 1-63 Zeichen, a-z0-9 und "-",
## beginnt und endet nicht mit "-". (trycloudflare generiert kurze Wörter/Zahlenschemata.)
static func is_valid_room_code(code: String) -> bool:
	if code.is_empty() or code.length() > 63:
		return false
	if code.begins_with("-") or code.ends_with("-"):
		return false
	for i in code.length():
		var c := code.unicode_at(i)
		var is_lower := c >= 97 and c <= 122
		var is_digit := c >= 48 and c <= 57
		var is_hyphen := c == 45
		if not (is_lower or is_digit or is_hyphen):
			return false
	return true

## Baut die WebSocket-URL aus einem validierten Raumcode.
static func ws_url_for_code(code: String) -> String:
	return "wss://%s.trycloudflare.com" % code

## Sucht in einer cloudflared-Ausgabezeile die Try-Tunnel-URL. Liefert den Code oder "".
static func parse_tunnel_url_line(line: String) -> String:
	var lower := line.to_lower()
	var marker := ".trycloudflare.com"
	var idx := lower.find(marker)
	if idx < 0:
		return ""
	var scheme_idx := lower.rfind("https://", idx)
	if scheme_idx < 0:
		return ""
	var start := scheme_idx + "https://".length()
	var code := lower.substr(start, idx - start)
	if is_valid_room_code(code):
		return code
	return ""

## 4-stelliger Bestätigungscode, kryptographisch genug für genau diesen Zweck:
## Rate-Limiting + Freigabe liegt beim Host, nicht am Geheimnis.
static func generate_pairing_code() -> String:
	return "%04d" % randi_range(0, 9999)

static func is_valid_pairing_code(code: String) -> bool:
	if code.length() != 4:
		return false
	for i in code.length():
		var c := code.unicode_at(i)
		if c < 48 or c > 57:
			return false
	return true
