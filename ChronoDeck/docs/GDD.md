# ChronoDeck — Game Design Document (Vertical Slice / MVP+)

## Elevator Pitch
**ChronoDeck** – ein Roguelike-Deckbuilder, in dem du deine Fehler zurückspulen kannst.
Du siehst die Zukunft (Gegner-Intents 3 Runden voraus), baust ein Deck und *probst* es:
Rewinds kosten Zeitfragmente, machen Paradox-Karten aber stärker. Failure ist nur Daten für den nächsten Versuch.

## Core Loop
Explore (Timeline-Map) → Fight (Kartenkampf) → Rewind (Fehler korrigieren) → Reward (Karten/Relikte/Gold) → Build (Deck + Meta-Progression) → Boss → Repeat (neuer Seed).

## Gameplay-Säulen
1. **Timeline Vision** – Gegner-Intents werden 3 Runden im Voraus gezeigt (Relikt: +1).
2. **Rewind** – Vollständige Combat-State-Snapshots pro Karten-Play; Rückspulen kostet 1 Zeitfragment, erhöht aber den Rewind-Zähler (Paradox-Skalierung).
3. **Paradox-Karten** – werden mit jedem Rewind stärker.
4. **Deckbuilding** – 36 Karten, 4 Archetypen (Physical / Chrono / Paradox / Void), Upgrades an Rastplätzen.
5. **Meta-Progression** – Chrono-Shards → permanente Upgrades (6 Bäume).

## Content (Vertical Slice)
- 36 Karten (4 Archetypen, 4 Seltenheiten), 12 Relikte, 6 Events
- 6 normale Gegner, 3 Eliten, 1 Boss (The Chronos Warden)
- 1 Akt mit 12 Timeline-Knoten (Fight / Elite / Rest / Shop / Event / Boss), Seed-basiert (Daily Runs)
- Meta-Shop mit 6 Upgrade-Bäumen, Statistiken, Settings (Lautstärke, Screen-Shake)
- Komplett prozedurale Assets (Python/PIL + synthetisiertes Audio) – keine externen Dateien

## Technik (nach SKILL.md)
- **Engine**: Godot 4.3 (GDScript), Export: Windows EXE + MSI (WiX), macOS DMG, Linux AppImage + DEB + Flatpak
- **Architektur**: Game-State-Machine (Menu/Map/Combat/Reward/Shop/Rest/Event/GameOver/Victory), Event-Bus, datengetrieben (JSON: Karten/Gegner/Relikte/Events)
- **Combat-Engine**: reine Logik-Klasse (keine Nodes) → headless unit-testbar; Snapshots via Deep-Copy für Rewind
- **Fixed Timestep** für Animationen/Partikel; Screen-Shake, Damage-Numbers, Tweens für Juice
- **Save-System**: JSON (Meta + Run-Continue)
- **CI/CD**: GitHub Actions – Tests (headless Godot), Build + Packaging aller Formate, Release-Artefakte zum Download

## Performance-Budget (60 fps)
Logik < 4 ms (Kartenkampf ist trivial), Render < 10 ms (2D, wenige Draw-Calls), Audio < 1 ms. Kein Problem.

## Erfolgskriterien
- [ ] Headless-Tests grün (Combat-Simulation, Rewind-Invarianten, Map-Generierung)
- [ ] Alle 6 Paketformate bauen in CI
- [ ] Vollständiger Run spielbar: Menu → Map → Kämpfe → Boss → Victory/GameOver → Meta
