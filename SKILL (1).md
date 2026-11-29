---
name: game-from-zero
description: Komplettes Game Development von Null - Idea bis Release: Concept, Prototyping, Vertical Slice, Production, Polish, Launch, LiveOps. Für Solo-Devs & kleine Teams. Engine-agnostisch.
---

# Game From Zero Skill

End-to-End Game Development: Von der Idee zum veröffentlichten Spiel. Für Solo-Entwickler und kleine Teams.

## Phase 0: Concept & Validation (Woche 1-2)

### Idea Generation Framework
```
┌─────────────────────────────────────────────────────────────┐
│  CORE CONCEPT TEMPLATE                                       │
├─────────────────────────────────────────────────────────────┤
│  Genre:          [z.B. Roguelike Deckbuilder]               │
│  Core Loop:      [Explore → Fight → Loot → Build → Repeat]  │
│  USP (Unique):   [Karten werden zu Würfeln, Zeit-Manipulation]│
│  Target Player:  [Core Gamer, 20-35, 5-10h/woche]           │
│  Platform:       [PC Steam, später Switch]                  │
│  Scope:          [6-9 Monate, Solo/2-Personen]              │
│  Monetization:   [Premium $15-20, keine MTX]                │
└─────────────────────────────────────────────────────────────┘
```

### Validation Checklist (Bevor du Code schreibst)
- [ ] **Elevator Pitch** in 1 Satz verständlich
- [ ] **3 Referenz-Spiele** identifiziert (Was machen sie gut/schlecht?)
- [ ] **Marktanalyse**: SteamSpy/SteamDB für ähnliche Spiele (Reviews, Preis, Launch-Datum)
- [ ] **Riskiest Assumption** definiert (z.B. "Machen Karten-als-Würfel-Mechanik Spaß?")
- [ ] **Paper Prototype** getestet (Pappe, Würfel, 5 Minuten mit 3 Leuten)
- [ ] **One-Pager** erstellt (für Publisher/Team/Förderung)

### Greenlight Criteria
```
✅ Prototype macht in 5 Min Spaß (Core Loop)
✅ Technisch machbar (keine ungelösten Hard Problems)
✅ Scope realistisch (Max 3x geschätzte Zeit)
✅ Markt existiert (mind. 3 erfolgreiche Vergleichs-Spiele)
✅ Du willst es 2 Jahre lang machen
```

## Phase 1: Prototyping (Woche 3-6)

### Tech Stack Decision Matrix
| Faktor | Unity | Godot | Unreal | Custom (C++/Rust) | Web (TS/JS) |
|--------|-------|-------|--------|-------------------|-------------|
| **2D** | ★★★★☆ | ★★★★★ | ★★★☆☆ | ★★★★★ | ★★★★☆ |
| **3D** | ★★★★★ | ★★★★☆ | ★★★★★ | ★★★★★ | ★★★☆☆ |
| **Learning Curve** | Mittel | Niedrig | Hoch | Sehr Hoch | Niedrig |
| **Console Export** | $$$ | Kostenlos* | $$$ | $$$$$ | Nicht nativ |
| **Source Control** | Gut | Gut | Perforce | Git | Git |
| **Team Size** | 1-50+ | 1-10 | 5-200+ | 1-5 | 1-5 |

*Godot Console via W4 Games (kostet)

### Minimal Viable Prototype (MVP)
```
Woche 1: Greyboxing
  ├── Player Movement (Grundbewegung, Kamera)
  ├── 1 Enemy Type (Bewegung, Schaden, Tod)
  ├── 1 Weapon/Ability (Input → Effect)
  ├── 1 Level Layout (Whitebox)
  └── Win/Loss Condition

Woche 2: Core Loop
  ├── Spawn System (Wellen, Zufall)
  ├── Economy (Währung, Drop, Shop)
  ├── Progression (XP, Level, Upgrades)
  └── Run Structure (Start → Boss → Ende → Meta)

Woche 3: Juice & Feel
  ├── Screen Shake, Hit Pause, Flash
  ├── Particles, Sound, Animation Cancel
  ├── Input Buffering, Coyote Time
  └── UI Feedback (Schaden, Cooldowns)

Woche 4: Vertical Slice
  ├── 3-5 Min repräsentativer Gameplay
  ├── Art Style definiert (Color Palette, Silhouette)
  ├── 2-3 Enemy Types, 1 Boss
  ├── 5-10 Upgrades/Items
  └── Meta Progression (Persistent Upgrades)
```

### Prototyping Rules
- **Kein Polish** – Programmer Art, Platzhalter-Assets
- **Hardcoded Values** – Keine Data-Driven Systeme noch
- **Throwaway Code** – Erwartung: 80% wird ersetzt
- **Daily Playtest** – Selbst spielen, Notizen machen
- **Weekly Build** – Freitags spielbarer Build für Feedback

## Phase 2: Vertical Slice (Monat 2-3)

### Definition of Done (Vertical Slice)
- [ ] **3-5 Minuten** Core Gameplay Loop
- [ ] **Visueller Stil** final (nicht Assets, aber Direction)
- [ ] **Alle Core Systems** funktional (Combat, Movement, Economy, Progression)
- [ ] **Performance Budget** eingehalten (Ziel: 60fps auf Min-Spec)
- [ ] **Input/Accessibility** Basics (Remapping, Colorblind, Difficulty)
- [ ] **Save/Load** funktioniert
- [ ] **Build Pipeline** (CI → Artefakt → Test)

### Systems to Solidify
```
┌────────────────────────────────────────────┐
│  CORE SYSTEMS (Production-Ready)           │
├────────────────────────────────────────────┤
│  1. Game State Machine (Boot→Menu→Game)    │
│  2. Scene/Level Management (Loading, Async)│
│  3. Entity/ECS Framework                   │
│  4. Input System (Action Map, Rebinding)   │
│  5. Audio System (Mixer, Pooling, 3D)      │
│  6. Save System (Slot, Versioning, Cloud)  │
│  7. Settings (Graphics, Audio, Gameplay)   │
│  8. Localization Framework (CSV/JSON)      │
│  9. Analytics/Telemetry (Opt-in)           │
│  10. Crash Reporting (Sentry, Custom)      │
└────────────────────────────────────────────┘
```

### Data-Driven Design
```json
// data/weapons/sword_basic.json
{
  "id": "sword_basic",
  "name": "Iron Sword",
  "type": "melee",
  "damage": 12,
  "attackSpeed": 1.2,
  "range": 1.5,
  "knockback": 3.0,
  "effects": ["bleed:0.2"],
  "visuals": {
    "sprite": "sword_01",
    "trail": "trail_slash",
    "hitEffect": "hit_spark"
  },
  "audio": {
    "swing": "sfx_swing_01",
    "hit": "sfx_hit_flesh_01"
  },
  "unlock": { "type": "start", "cost": 0 }
}
```

```csharp
// System reads data, no hardcoding
public class WeaponSystem {
    private Dictionary<string, WeaponData> database;
    
    public WeaponData Get(string id) => database[id];
    
    public void Attack(Entity attacker, WeaponData weapon) {
        var damage = CalculateDamage(attacker, weapon);
        var hit = Physics.Raycast(attacker.pos, attacker.dir, weapon.range);
        if (hit) ApplyDamage(hit.entity, damage, weapon.effects);
        Audio.Play(weapon.audio.swing);
        VFX.Spawn(weapon.visuals.trail, attacker.pos);
    }
}
```

## Phase 3: Production (Monat 3-6+)

### Content Pipeline
```
LEVEL DESIGN PROCESS
┌─────────────┐   ┌─────────────┐   ┌─────────────┐   ┌─────────────┐
│  Paper      │→  │  Greybox    │→  │  Playtest   │→  │  Art Pass   │
│  Design     │   │  (Blocks)   │   │  (Metrics)  │   │  (Final)    │
└─────────────┘   └─────────────┘   └─────────────┘   └─────────────┘
     30min            2-4h            30min           4-8h
     
METRICS TO TRACK:
- Time to Complete
- Death Locations (Heatmap)
- Path Taken (Branching)
- Resource Usage (HP, Ammo)
- Fun Rating (1-5)
```

### Production Tracking (Notion/Trello/GitHub Projects)
```markdown
## Epic: Forest Biome
### Stories
- [ ] Level 1-1: Tutorial Woods (2d)
- [ ] Level 1-2: Dark Grove (3d)
- [ ] Level 1-3: Ancient Tree Boss (5d)
- [ ] Enemy: Spriggan (2d)
- [ ] Enemy: Thorn Beast (3d)
- [ ] Item: Acorn Grenade (1d)
- [ ] Upgrade: Bark Skin (1d)

### Definition of Ready
- [ ] Design Doc verlinkt
- [ ] Art References im Task
- [ ] Audio References im Task
- [ ] Acceptance Criteria klar

### Definition of Done
- [ ] Code Review passed
- [ ] Playtested (3 Personen)
- [ ] Performance Budget OK
- [ ] L10n Keys eingetragen
- [ ] Build deployed to Test-Branch
```

### Scope Management (The Iron Triangle)
```
          QUALITY
            /\
           /  \
          /    \
    SCOPE-----TIME
    
REGEL: Zwei fixieren, eines flexibel.
INDIE: Quality + Scope fix → Time flexibel (aber Cap!)
```

### Weekly Cadence
```
Montag:    Planning (2h) → Dev
Dienstag:  Dev
Mittwoch:  Dev + Code Review (1h)
Donnerstag: Dev + Playtest (1h)
Freitag:   Build + Retro (1h) → Deploy Testflight/Steam Beta
Wochenende: KEIN CODE (Erholung!)
```

## Phase 4: Polish & Beta (Letzte 4-8 Wochen)

### Polish Checklist (Priorisiert)
```
P0 - MUST HAVE (Blocker für Launch)
☐ Crash-free (0 Crashes in 100h Test)
☐ Save/Load 100% zuverlässig
☐ Alle Plattformen zertifiziert (Steam Deck, Consoles)
☐ Performance: 60fps Min-Spec, 120fps Recommended
☐ Keine Game-Breaking Bugs
☐ Zugänglichkeit: Remap, Colorblind, Difficulty, Text Size

P1 - SHOULD HAVE
☐ Tutorial/Onboarding flüssig (< 3 Min bis Spaß)
☐ UI/UX: Keine toten Enden, klare Feedback
☐ Audio Mix: Musik/SFX/Voice balanciert
☐ Ladezeiten < 3s (SSD), < 10s (HDD)
☐ Controller Support vollständig
☐ Cloud Save funktioniert

P2 - NICE TO HAVE
☐ Photo Mode / Replay System
☐ Speedrun Timer / Ghosts
☐ Mod Support (Workshop)
☐ Twitch Integration
☐ Locales: EN, DE, FR, ES, PT-BR, JA, KO, ZH
```

### Beta Phases
```
Closed Alpha (Freunde/Familie, 10-20 Leute)
  → 2 Wochen → Core Loop, Crashes, Save Bugs

Closed Beta (Discord/Newsletter, 100-500)
  → 4 Wochen → Balance, Progression, Performance, UX

Open Beta / Demo (Steam Next Fest, 1000+)
  → 1 Woche  → Server Load, First 30 Min, Wishlist Conversion
```

### Steam Launch Prep (8 Wochen vor Release)
```
W-8: Steam Page Live (Trailer, Screenshots, Tags, Description)
W-7: Steam Deck Verified Testing
W-6: Press Kit Final (Presskit(), Screenshots, Keys)
W-5: Influencer/Streamer Outreach (Keymailer, Terminals)
W-4: Demo Release (Steam Next Fest oder eigen)
W-3: Launch Trailer Upload, Store Final
W-2: Review Build an Presse (Steamworks Keys)
W-1: Final Build → Release Candidate → Depot
W-0: LAUNCH 🚀
```

## Phase 5: Launch & LiveOps

### Launch Day
- [ ] Build live auf allen Plattformen
- [ ] Social Media Posts geplant (Buffer/Hootsuite)
- [ ] Discord Announcement + Patch Notes Channel
- [ ] Support E-Mail/Discord besetzt (4h nach Launch)
- [ ] Analytics Dashboard überwacht (CCU, Crash Rate, Retention)
- [ ] Hotfix-Prozess bereit (Build → Test → Deploy < 2h)

### Post-Launch Roadmap
```
Woche 1-2:  Hotfixes nur (Crashes, Blocker)
Woche 3-4:  Balance Patches (Daten-getrieben)
Monat 2:    Quality of Life (Community Requests)
Monat 3:    Content Update #1 (Neuer Boss, Items, Mode)
Monat 6:    Major Update / DLC Ankündigung
Jahr 1:     Seasonal Events, Mod Support, Ports
```

### Metrics to Watch
| Metric | Target | Action if Low |
|--------|--------|---------------|
| **Day 1 Retention** | > 40% | Onboarding, Difficulty, Crash Fix |
| **Day 7 Retention** | > 15% | Progression, Content Variety |
| **Day 30 Retention** | > 8% | Endgame, Meta, Social |
| **Playtime (Median)** | > 2h | Pacing, Engagement |
| **Review Score** | > 85% | Bug Fixes, Communication |
| **Refund Rate** | < 5% | Performance, Expectations |

## Solo Dev Survival Guide

### Time Management
```
TIEFARBEIT (4h/Tag, ungestört)
├── 9:00-13:00  Core Dev (Code, Systems, Levels)
└── Kein Discord, Mail, Social Media

FLACHAUFGABEN (1-2h/Tag)
├── 14:00-15:00  E-Mails, Discord, Admin
├── 15:00-16:00  Code Review, Merge, Build
└── 16:00-17:00  Playtest, Notizen, Planung

WOCHENENDE: KOMPLETT FREI (Burnout-Prävention)
```

### Mental Health
- **Realistische Ziele** – "Fertig" > "Perfekt"
- **Öffentliche Accountability** – Devlog wöchentlich (Twitter/YouTube/Discord)
- **Peer Group** – 2-3 andere Devs, wöchentlicher Call
- **Sport/Bewegung** – Täglich 30 Min, nicht verhandelbar
- **Urlaub** – 2 Wochen am Stück, kein Laptop

### Financial Runway
```
KOSTEN (Monatlich)
├── Leben: Miete, Essen, Versicherung
├── Tools: Unity Pro/Unreal/Godot(0), Adobe/Substance, Sound
├── Hardware: PC, Devkits, Testgeräte
├── Marketing: Trailer, Presse, Events, Ads
├── Legal: Firma, Verträge, Steuern
└── Buffer: 30% auf alles oben

RUNWAY = Erspartes / Monatliche Kosten
ZIEL: Runway > Entwicklungszeit × 1.5
```

## Tools & Templates (Starter Kit)

### Repository Structure
```
game-project/
├── .github/workflows/     # CI/CD
├── docs/                  # GDD, Tech Design, Postmortems
├── src/                   # Engine Code
│   ├── core/              # Systems (ECS, Input, Audio, Save)
│   ├── gameplay/          # Weapons, Enemies, Player, Levels
│   ├── ui/                # Menus, HUD, Settings
│   └── tools/             # Editor Tools, Debug
├── data/                  # JSON/CSV (Design Data)
│   ├── weapons/
│   ├── enemies/
│   ├── levels/
│   └── progression/
├── assets/                # Source Art (PSD, Blender, Aseprite)
├── builds/                # Output (gitignored)
├── tests/                 # Unit/Integration Tests
├── tools/                 # Build Scripts, Exporters
├── CLAUDE.md              # AI Instructions
├── README.md
└── LICENSE
```

### Essential Scripts (package.json / Makefile / justfile)
```bash
# justfile
dev:
	unity -batchmode -projectPath . -executeMethod DevBuild.Run

build-windows:
	unity -batchmode -buildTarget StandaloneWindows64 -outputPath builds/win

build-steam:
	steamcmd +login $USER +run_app_build scripts/steam_app_build.vdf +quit

test:
	unity -batchmode -runTests -testResults results.xml

lint:
	dotnet format --verify-no-changes

profile:
	unity -batchmode -profiler-enable -execMethod Profile.Run
```

## Referenzen & Vorlagen

### Templates (Kopieren & Anpassen)
- **GDD Template**: https://github.com/GameDevTemplates/GameDesignDocument
- **Tech Design Doc**: https://github.com/GameDevTemplates/TechnicalDesignDocument
- **Postmortem Template**: https://www.gdcvault.com/play/1024588/Postmortem-Writing
- **Steam Page Checklist**: https://partner.steamgames.com/doc/store/application

### Talks (Pflicht-Schau)
- **"How to Build a Game in 7 Days"** – Mark Brown (Game Maker's Toolkit)
- **"Finishing a Game"** – Rami Ismail (GDC)
- **"Scope Control"** – Tanya Short (Kitfox Games)
- **"Solo Dev Postmortems"** – Thomas Brush, ConcernedApe, Eric Barone

### Communities für Feedback
- r/playmygame (Wöchentlich)
- r/gamedev (Screenshot Saturday)
- Discord: Game Dev League, Indie Devs, Solo Devs
- Steam: Steamworks Dev Forum, Fest Events

### Förderung (DACH)
- **Medienboard Berlin-Brandenburg** – Prototyp, Produktion
- **Filmförderung Hamburg** – Interactive Media
- **Nordmedia** – Games Funding
- **Bavaria Film** – Games Bavaria
- **Bundesweit** – Computerspielförderung des Bundes (BMWK)

---

## Quick Reference Card (Drucken & Aufhängen)

```
╔══════════════════════════════════════════════════════════════╗
║                    GAME FROM ZERO                            ║
╠══════════════════════════════════════════════════════════════╣
║  0. CONCEPT   →  Paper Prototype → One-Pager → Greenlight   ║
║  1. PROTOTYPE →  Greybox → Core Loop → Juice → Vertical Slice║
║  2. VERTICAL  →  Systems solidify → Data-driven → Slice Done ║
║  3. PRODUCTION→  Content Pipeline → Weekly Cadence → Scope  ║
║  4. POLISH    →  P0/P1/P2 → Alpha → Beta → Demo → Gold      ║
║  5. LAUNCH    →  Steam Page → Press → Influencers → 🚀      ║
║  6. LIVEOPS   →  Hotfix → Balance → Content → DLC → Ports   ║
╠══════════════════════════════════════════════════════════════╣
║  GOLDEN RULES                                               ║
║  • Play your game EVERY DAY                                 ║
║  • Cut scope BEFORE you cut quality                         ║
║  • Automate EVERYTHING (Build, Test, Deploy)                ║
║  • Data > Gut Feeling (aber Gut Feeling für Design)         ║
║  • Health > Game (immer)                                    ║
║  • Finish > Perfect                                         ║
╚══════════════════════════════════════════════════════════════╝
```