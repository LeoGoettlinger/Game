# ChronoDeck

**Ein roguelike Deckbau-Kartenspiel über Zeit, Reue und den Preis des Neuanfangs.**
Baue dein Deck, meistere deinen Fluch, spule die Zeit zurück — und breche den Kreislauf.

ChronoDeck ist komplett eigenentwickelt: alle Assets (Grafiken, Audio, Karten) wurden
prozedural erzeugt, der gesamte Code ist offen in diesem Repository.

## Was dich erwartet

- **48 Karten** über vier Archetypen (Chrono, Paradox, Void, Physisch) mit Signature-Upgrades
- **12 einzigartige Gegner** (u. a. Uhrwerk-Ratte und Rift-Herold) + der Endgegner **Der Chrono-Wächter**, mit Lese-Intents für jede Runde
- **Zurückspulen-Mechanik**: Chrono-Fragmente erlauben es, deinen letzten Zug rückgängig zu machen
- **Relics, Fragmente, Meta-Fortschritt („Zeitreise“)** — Splitter lassen sich in dauerhafte Upgrades investieren
- **Kampfsystem** mit Energie, Fragmenten, Schilden, Status-Effekten (Gift, Schwäche, Stärke u. a.)
- **Ein verzweigter Akt** mit 12 Etagen: Kämpfe, Eliten, Raststätten, Händler, Ereignisse, Boss
- **Täglicher Lauf** mit datumsbasiertem Seed und Bestenliste (lokal)
- **Multiplayer (neu in v1.1.0)**: Online-Duell oder Coop über Cloudflare Quick Tunnels —
  ohne Portfreigabe und ohne URLs abzutippen. Siehe [docs/MULTIPLAYER.md](ChronoDeck/docs/MULTIPLAYER.md).
- **Tastatursteuerung (neu in v1.2.0)**: `1–9` Karte spielen, `Q/W/E` Ziel wählen,
  `R` Zurückspulen, `Enter` Zug beenden — auch in der Kartenwahl nach dem Sieg.
- **Größeres Paket (v1.2.0)**: 12 neue Karten, 4 neue Relikte, 2 neue Gegner —
  plus Einstellung „Reduzierte Effekte“ (kein Schütteln/Blitzen) für empfindliche Spieler.

## Multiplayer in 30 Sekunden

1. Host: Menü → **MULTIPLAYER (CLOUD)** → **HOCHLADEN & HOSTEN** → Modus wählen (Duell/Coop).
   Es öffnet sich im Hintergrund ein Cloudflare-Tunnel; du siehst einen kurzen **Raumcode**
   (z. B. `myapp123`).
2. Gast: Menü → **BEITRETEN (CONNECTEN)** → nur diesen Code eintippen.
   (Die komplette `https://…trycloudflare.com`-URL darf mitkopiert werden — sie wird
   automatisch zurechtgestutzt.)
3. Dem Gast wird ein **4-stelliger Bestätigungscode** angezeigt. Der Host tippt genau
   diesen Code ein — und der Gast ist drin. 3 Fehlversuche und der Gast fliegt.

## Downloads (v1.2.0)

| Plattform | Datei |
|---|---|
| Windows | [`ChronoDeck.exe`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/ChronoDeck.exe) (portabel) · [`Setup.msi`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/ChronoDeck-1.2.0-Setup.msi) |
| macOS | [`ChronoDeck-1.2.0.dmg`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/ChronoDeck-1.2.0.dmg) (unsigniert — per Rechtsklick → Öffnen) |
| Linux | [`AppImage`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/ChronoDeck-1.2.0-x86_64.AppImage) · [`DEB`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/chronodeck_1.2.0_amd64.deb) · [`Flatpak`](https://github.com/LeoGoettlinger/Game/releases/download/v1.2.0/ChronoDeck-1.2.0.flatpak) |

Alle Pakete enthalten cloudflared bereits — Multiplayer funktioniert out-of-the-box.

## Entwickeln

```bash
# Assets neu generieren (Pillow nötig)
python3 ChronoDeck/tools/generate_assets.py

# Tests headless ausführen (Godot 4.4.1)
godot --headless --path ChronoDeck --import --quit   # einmal, baut Klassen-Cache
godot --headless --path ChronoDeck --script res://tests/test_runner.gd

# Spiel starten
godot --path ChronoDeck
```

Datenintegrität (Karten/Gegner/Relikte/Events/Meta) wird in CI validiert:
`python3 .github/scripts/validate_data.py`.

## CI / Releases

- **Tests-Workflow**: Datenvalidierung → Godot-Import → Headless-Test-Suite.
- **Build-Workflow**: Bei Tags `v*` wird ein GitHub-Release mit allen Paketen
  (EXE/MSI, DMG, AppImage/DEB/Flatpak) erstellt und angehängt.
- Aktuelle Pakete: siehe [Releases](https://github.com/LeoGoettlinger/Game/releases).

## Hinweis zu den Paketen

Die Binaries sind unsigniert. Windows SmartScreen bzw. macOS Gatekeeper melden
entsprechend; unter macOS hilft Rechtsklick → Öffnen. Der Quellcode ist vollständig offen —
du kannst alles selbst verifizieren und bauen.

## Lizenz

Siehe [LICENSE](LICENSE). cloudflared (in den Paketen enthalten) steht unter Apache-2.0,
© Cloudflare, Inc.

### Release-Prüfungen

```bash
python3 .github/scripts/validate_data.py
godot --headless --path ChronoDeck --import --quit
python3 .github/scripts/test_integration.py "$(command -v godot)"
```

Die Integrationstests verwenden Wegwerfprofile und zwei getrennte Spielprozesse
für die Multiplayer-Modi. Sie ersetzen keinen sichtbaren Spieltest. Über
**Build & Package → Run workflow → verify_tunnel** lassen sich Coop und VS
zusätzlich über echte Cloudflare-Quick-Tunnels testen. Der Paket-Workflow
führt ihn bei Pushes aus; bei Release-Tags ist er Pflicht. Die Paketjobs starten außerdem die ausgelieferten
Programme und prüfen eingebettete Spieldaten, Musik und den Tunnel-Helfer.
Vor Veröffentlichung zusätzlich auf echten Desktops Anzeige, Ton, Eingabe und
einen Lauf pro Modus prüfen, einschließlich Verbindungsabbruch und erneutem
Beitritt. Die bereits veröffentlichten Download-Links bleiben unverändert,
bis ein neuer Release diese Prüfungen bestanden hat.
