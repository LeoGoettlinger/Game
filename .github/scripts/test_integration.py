"""Startet das Spiel und zwei getrennte Prozesse pro Multiplayer-Modus."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

ERRORS = re.compile(r"(?:^|\s)(?:SCRIPT ERROR|ERROR|FATAL):", re.M)
GODOT = str(Path(sys.argv[1]).resolve())
TUNNEL = "--tunnel" in sys.argv[2:]
BACKEND = ["tunnel"] if TUNNEL else []
GRAPHICAL = "--graphical" in sys.argv[2:]
BASE = [GODOT, *([] if GRAPHICAL else ["--headless"]), "--path", "ChronoDeck", "res://tests/smoke.tscn"]


def launch(tmp, name, *args):
    env = dict(os.environ, XDG_DATA_HOME=str(tmp / name))
    log = tmp / f"{name}.log"
    with log.open("wb") as stream:
        process = subprocess.Popen(BASE + ["--", *args], env=env, stdout=stream,
                                   stderr=subprocess.STDOUT)
    return process, log


def run(mode):
    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        processes = []
        try:
            if mode == "solo":
                processes.append(launch(tmp, "solo"))
            else:
                ready = tmp / "port"
                processes.append(launch(tmp, "host", "host", mode, str(ready), *BACKEND))
                deadline = time.monotonic() + (47 if TUNNEL else 10)
                port = ""
                while time.monotonic() < deadline and processes[0][0].poll() is None:
                    if ready.exists():
                        port = ready.read_text().strip()
                        if port:
                            break
                    time.sleep(0.05)
                if not (re.fullmatch(r"[a-z0-9-]{1,63}", port) if TUNNEL else port.isdigit()):
                    raise RuntimeError(f"{mode}: Host hat keinen Port gemeldet")
                processes.append(launch(tmp, "guest", "guest", mode, port, *BACKEND))
            for proc, _ in reversed(processes):
                proc.wait(timeout=65 if TUNNEL else 30)
        finally:
            for proc, log in processes:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
                text = log.read_text(errors="replace")
                text = re.sub(r"[a-z0-9-]+\.trycloudflare\.com", "[Raumcode].trycloudflare.com", text)
                text = re.sub(r"(?i)\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b", "[ID]", text)
                print(f"--- {mode}: {log.stem} (Exit {proc.returncode}) ---\n{text}")
                for line in text.splitlines():
                    if line.startswith(("✗", "Gast-Verbindungsdiagnose:")) or ERRORS.search(line):
                        print(f"::error::{mode}/{log.stem}: {line}")
        return all(proc.returncode == 0 and not ERRORS.search(log.read_text(errors="replace"))
                   for proc, log in processes)


modes = (("coop", "vs") if TUNNEL else ("solo",) if GRAPHICAL else ("solo", "reject", "coop", "vs"))
results = []
for mode in modes:
    try:
        results.append(run(mode))
    except (RuntimeError, subprocess.TimeoutExpired) as failure:
        print(f"::error::{mode}: {failure}")
        results.append(False)
sys.exit(0 if all(results) else 1)
