# ChronoDeck Multiplayer (Cloudflare Quick Tunnels)

ChronoDeck v1.1.0 bringt zwei Online-Modi. Verbindung und Paketierung sind so gebaut, dass
kein Spieler Ports im Router freigeben, keine Firewall anfassen oder lange URLs abtippen muss.

## Modi

| Modus | Beschreibung |
|---|---|
| **Duell (VS)** | Beide Spieler erhalten denselben Run-Seed und spielen parallel. Wer zuerst den Chrono-Wächter besiegt, gewinnt das Duell; bei beidseitigem Scheitern entscheidet die erreichte Etage. Fortschritt wird grob synchronisiert (Etage/Gold/LP/Ergebnis, alle 3 s + bei Szenenwechseln). |
| **Coop (Teamrun)** | Geteilter Run auf demselben Seed: geteilte HP, geteiltes Deck, geteilte Fragmente. Im Kampf führt der **Host** die `CombatEngine` autoritativ aus; der Gast rendert den gespiegelten Kampfzustand (Karten spielen, Zug beenden, Zurückspulen — beide dürfen alles anklicken). Nicht-Kampf-Screens laufen *first-click-wins*, der Host balanciert über eine periodische Run-Synchronisation. Der Host wählt auf der Karte den Pfad. |

## Ablauf (exakt wie für den Spieler sichtbar)

**Hosten**
1. Menü → *MULTIPLAYER (CLOUD)* → *HOCHLADEN & HOSTEN* → Modus wählen (VS/Coop).
2. Das Spiel startet einen lokalen WebSocket-Server (Port 8791–8800) und öffnet im
   Hintergrund **cloudflared** mit `tunnel --no-autoupdate --url http://127.0.0.1:<port>`.
3. Aus der cloudflared-Ausgabe wird die Quick-Tunnel-URL
   (`https://<zufallswort>.trycloudflare.com`) gelesen. Prominent angezeigt wird nur der
   Mittelteil — z. B. **`myapp123`**, per Klick kopierbar. Darunter steht die volle URL in
   kleiner Schrift.

**Connecten (Mitspieler)**
1. Menü → *MULTIPLAYER (CLOUD)* → *BEITRETEN (CONNECTEN)* → nur den Mittelteil eintippen
   (z. B. `myapp123`).
2. Tolerant gegenüber Copy-Paste-Fehlern: `https://`, `http://`, `wss://`, `ws://`,
   `.trycloudflare.com`, Pfade, Query-Strings, Ports, Großschreibung und Leerzeichen
   werden automatisch entfernt/akzeptiert — `myapp123.trycloudflare.com.evil.com` und
   `my_app!` dagegen werden abgelehnt.
3. Das Spiel verbindet sich via **wss://** (Cloudflare terminiert TLS am Edge, Tunnel zum
   Host ist ebenfalls TLS von Cloudflare aus gesehen; die lokale Strecke
   cloudflared↔Spielserver ist plain HTTP auf loopback).
4. Dem Gast wird ein **4-stelliger Bestätigungscode** angezeigt
   („Warte auf Bestätigung vom Host – dein Code: 4829“).

**Bestätigung („Boom, fertig“)**
1. Beim Host erscheint automatisch *BEITRITTSANFRAGE* mit einem Eingabefeld.
2. Er tippt denselben 4-stelligen Code → bestätigt. Falscher Code → Versuche zählen
   runter (3 Fehlversuche ⇒ Gast wird getrennt). *ABLEHNEN* trennt ebenfalls.
3. Nach der Freigabe überträgt der Host den Match-Seed → beide Clients starten denselben
   Run. Nur freigegebene Peers erhalten Spielzustand.

## Architektur

- `scripts/net/net_utils.gd` — reine Helfer (Code-Normalisierung, URL-Parsing,
  Pairing-Code). Unit-getestet in `tests/test_runner.gd`.
- `scripts/net/cloudflared_tunnel.gd` — startet/überwacht den cloudflared-Prozess
  (`OS.execute_with_pipe(..., blocking=false)`); scant stdout/stderr nach
  `*.trycloudflare.com`; Kill bei Reset/Exit.
- `scripts/net/net_manager.gd` (Autoload `Net`) — WebSocketMultiplayerPeer
  (Host: `create_server`, Gast: `create_client("wss://<code>.trycloudflare.com")`),
  Pairing, Rollen, Match-Sync (VS-Snapshots, Coop-Run-Sync), RPC-Protokoll.
- `scripts/ui/screens/net_lobby.gd` — Lobby-UI (Host-Setup, Raumcode-Anzeige,
  Bestätigungsdialog, Client-Wait).
- Combat-Sync (Coop): Host sendet `{state, events, intents}` via `rpc_coop_combat_sync`;
  der Gast rendert ausschließlich diesen Zustand (`_remote`-Pfad im CombatScreen).
  Aktionen des Gastes laufen über `rpc_coop_action` → Host validiert (`can_play`,
  `can_rewind`, …) → führt aus → publiziert Zustand + Events.

### Sicherheit / Grenzen
- Pairing-Codes sind 4-stellig — beabsichtigt niedrigschwellig, aber **nur innerhalb
  eines kurzlebigen Quick Tunnels mit wahlfreier Subdomain** erreichbar. Der Host kann
  Anfragen ablehnen; 3 Fehlversuche ⇒ Kick; 120 s ohne Bestätigung ⇒ Kick; max. 3
  wartende Verbindungen.
- Der 4-stellige Code ist keine Kryptographie gegen einen entschlossenen Angreifer,
  der die Tunnel-URL errät — Quick-Tunnel-Subdomains sind nicht ratbar und nicht
  gelistet; zusätzlich muss der Host den Code bestätigen. Nicht akzeptiere Gäste
  erhalten keinerlei Spielzustand.
- Kein Persistenz-Sync, keine Rejoin-Logik nach Verbindungsabbruch (Match ist dann
  beendet; VS darf solo weitergespielt werden, Coop bricht sauber ab).
- Coop-Screens außerhalb des Kampfes: *first-click-wins* — der Host balanciert seinen
  Lauf; der Gast folgt visuell nach dem Run-Sync des Hosts.

## cloudflared bündeln (CI)

Die Release-Pakete enthalten cloudflared bereits (Download zur Build-Zeit aus
<https://github.com/cloudflare/cloudflared/releases>, Tag **2026.11.2**):

| Plattform | Asset | Ziel im pck |
|---|---|---|
| Windows (EXE/MSI) | `cloudflared-windows-amd64.exe` | `bundled/cloudflared/windows/cloudflared.exe` |
| macOS (DMG, universal) | `cloudflared-darwin-amd64.tgz` + `cloudflared-darwin-arm64.tgz` | `bundled/cloudflared/darwin-{amd64,arm64}/cloudflared` |
| Linux (AppImage/DEB/Flatpak) | `cloudflared-linux-amd64` | `bundled/cloudflared/linux/cloudflared` |

Beim Start wird das gebündelte Binary nach `user://cloudflared_bin/` extrahiert
(einmalig, danach gecacht); unter macOS/Linux wird es ausführbar markiert. Fehlt das
gebündelte Binary, sucht das Spiel nach einer System-Installation
(`/usr/local/bin/cloudflared`, `/opt/homebrew/bin/cloudflared`, …). Sonst zeigt die
Lobby eine verständliche Fehlermeldung. `bundled/cloudflared/` ist git-ignoriert —
Binärdateien landen nie im Repository.

**Lizenz:** cloudflared steht unter Apache-2.0 — Bündeln ist gestattet.
**Flatpak-Hinweis:** Der Sandbox kann das Ausführen extrahierter Binaries je nach
Systemkonfiguration erschweren; im Zweifel hilft `flatpak run` mit
`--filesystem=host` für den Modellversuch oder eine System-Installation von cloudflared.

## Limits / bekannte Punkte
- Quick Tunnels sind flüchtig: Die URL ändert sich bei jedem Host-Start, es gibt keine
  feste Domain und keinen Verfügbarkeitsvertrag von Cloudflare für dieses Feature.
- Kein Gamepad-/Touch-Optimierung der Lobby (Desktop-first).
- Coop-vs-VS-Moduswechsel mitten im Lauf ist nicht vorgesehen; die Wahl trifft der Host
  beim Tunnelaufbau.
