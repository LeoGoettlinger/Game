#!/usr/bin/env python3
"""Validiert alle JSON-Daten und referenzierten Assets (läuft ohne Godot)."""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "ChronoDeck"))
errors = []

def load(name):
    with open(os.path.join(ROOT, "data", name)) as f:
        return json.load(f)

cards = load("cards.json")
counts = load("content_counts.json")
expected_cards = int(counts["cards"])
if len(cards) != expected_cards:
    errors.append(f"Erwartete {expected_cards} Karten (content_counts.json), gefunden: {len(cards)}")
known_kinds = {"damage", "damage_per_fragment", "damage_block", "block", "heal", "draw",
               "energy", "fragment", "self_damage", "status", "repeat_last"}
known_statuses = {"strength", "vulnerable", "weak", "poison", "thorns", "regen", "stun"}
for cid, c in cards.items():
    for key in ("name", "cost", "type", "archetype", "text", "effects"):
        if key not in c:
            errors.append(f"Karte {cid}: fehlt {key}")
    for fx in c.get("effects", []):
        if fx.get("kind") not in known_kinds:
            errors.append(f"Karte {cid}: unbekannter Effekt {fx.get('kind')}")
        if fx.get("kind") == "status" and fx.get("status") not in known_statuses:
            errors.append(f"Karte {cid}: unbekannter Status {fx.get('status')}")
    up = c.get("upgrade", {})
    for fx in up.get("effects", []):
        if fx.get("kind") not in known_kinds:
            errors.append(f"Karte {cid} (Upgrade): unbekannter Effekt {fx.get('kind')}")

enemies = load("enemies.json")
expected_enemies = int(counts["enemies"])
if len(enemies) != expected_enemies:
    errors.append(f"Erwartete {expected_enemies} Gegner (content_counts.json), gefunden: {len(enemies)}")
for eid, e in enemies.items():
    sprite = os.path.join(ROOT, "assets", "textures", f"enemy_{e['sprite']}.png")
    if not os.path.exists(sprite):
        errors.append(f"Gegner {eid}: Sprite fehlt ({sprite})")
    if len(e.get("moves", [])) < 2:
        errors.append(f"Gegner {eid}: weniger als 2 Züge")

relics = load("relics.json")
expected_relics = int(counts["relics"])
if len(relics) != expected_relics:
    errors.append(f"Erwartete {expected_relics} Relikte (content_counts.json), gefunden: {len(relics)}")
for rid, r in relics.items():
    icon = os.path.join(ROOT, "assets", "textures", f"icon_{r['icon']}.png")
    if not os.path.exists(icon):
        errors.append(f"Relikt {rid}: Icon fehlt ({icon})")

events = load("events.json")
expected_events = int(counts["events"])
if len(events) != expected_events:
    errors.append(f"Erwartete {expected_events} Ereignisse (content_counts.json), gefunden: {len(events)}")

meta = load("meta.json")
expected_trees = int(counts["meta_trees"])
if len(meta.get("trees", [])) != expected_trees:
    errors.append(f"Erwartete {expected_trees} Meta-Bäume (content_counts.json)")

for category, entries in [("Ereignis", events.values()), ("Meta-Baum", meta.get("trees", []))]:
    for entry in entries:
        if not os.path.isfile(os.path.join(ROOT, "assets", "textures", f"icon_{entry.get('icon', '')}.png")):
            errors.append(f"{category}: Fehlendes Icon {entry.get('icon')!r}")

# Prüft dass alle in GDScript referenzierten Texturpfade existieren (einfache Regex-Suche)
referenced = set()
for dirpath, _, files in os.walk(os.path.join(ROOT, "scripts")):
    for f in files:
        if f.endswith(".gd"):
            src = open(os.path.join(dirpath, f), encoding="utf-8").read()
            for m in re.finditer(r'res://(assets/textures/[a-z_]+\.png)', src):
                referenced.add(m.group(1))
            for m in re.finditer(r'res://assets/textures/([a-z_]+)\.png', src):
                referenced.add("assets/textures/%s.png" % m.group(1))
for rel in sorted(referenced):
    if not os.path.exists(os.path.join(ROOT, rel)):
        errors.append(f"Referenziertes Asset fehlt: {rel}")

if errors:
    print("VALIDIERUNG FEHLGESCHLAGEN:")
    for e in errors:
        print(" -", e)
    sys.exit(1)
print(f"Validierung OK: {len(cards)} Karten, {len(enemies)} Gegner, {len(relics)} Relikte, {len(events)} Ereignisse, {len(meta.get('trees', []))} Meta-Bäume")
