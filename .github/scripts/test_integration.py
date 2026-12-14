"""Startet das Spiel und zwei getrennte Prozesse pro Multiplayer-Modus."""
import base64
import os
from pathlib import Path
import re
import socket
import ssl
import subprocess
import sys
import tempfile
import time

ERRORS = re.compile(r"(?:^|\s)(?:SCRIPT ERROR|ERROR|FATAL):", re.M)
GODOT = str(Path(sys.argv[1]).resolve())
TUNNEL = "--tunnel" in sys.argv[2:]
TLS = "--tls" in sys.argv[2:]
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


def diagnose_public_endpoint(code):
    """Normal WebSocket handshake, independent of Godot's client implementation."""
    hostname = f"{code}.trycloudflare.com"
    try:
        key = base64.b64encode(os.urandom(16)).decode("ascii")
        with socket.create_connection((hostname, 443), timeout=5) as tcp:
            with ssl.create_default_context().wrap_socket(tcp, server_hostname=hostname) as tls:
                tls.sendall((f"GET / HTTP/1.1\r\nHost: {hostname}\r\n"
                             "Upgrade: websocket\r\nConnection: Upgrade\r\n"
                             f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode("ascii"))
                with tls.makefile("rb") as response:
                    status_line = response.readline(256).split()
                status = status_line[1].decode("ascii") if len(status_line) >= 2 else "keine Antwort"
                if not status.isdigit():
                    status = "keine gültige HTTP-Antwort"
                print(f"::notice::Öffentliche WebSocket-Probe: {status}", flush=True)
    except (OSError, ValueError) as failure:
        detail = str(failure).replace(hostname, "[Raumcode]")
        print(f"::notice::Öffentliche WebSocket-Probe: {type(failure).__name__}: {detail}", flush=True)


def run(mode):
    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        processes = []
        relay = None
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
                if TUNNEL:
                    diagnose_public_endpoint(port)
                if TLS:
                    cert, key = tmp / "cert.pem", tmp / "key.pem"
                    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                                    "-days", "1", "-subj", "/CN=localhost",
                                    "-addext", "subjectAltName=DNS:localhost", "-out", str(cert),
                                    "-keyout", str(key)], check=True, capture_output=True)
                    relay_ready = tmp / "relay-port"
                    relay = subprocess.Popen([sys.executable, str(Path(__file__).with_name("tls_relay.py")),
                                              port, str(cert), str(key), str(relay_ready)])
                    deadline = time.monotonic() + 5
                    while not relay_ready.exists() and relay.poll() is None and time.monotonic() < deadline:
                        time.sleep(0.05)
                    if not relay_ready.exists():
                        raise RuntimeError("Lokaler TLS-Relay wurde nicht bereit")
                    port = relay_ready.read_text().strip()
                    processes.append(launch(tmp, "guest", "guest", mode, port, str(cert)))
                else:
                    processes.append(launch(tmp, "guest", "guest", mode, port, *BACKEND))
            for proc, _ in reversed(processes):
                proc.wait(timeout=65 if TUNNEL else 30)
        finally:
            if relay is not None:
                relay.terminate()
                relay.wait(timeout=5)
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


modes = (("coop", "vs") if TUNNEL or TLS else ("solo",) if GRAPHICAL else ("solo", "reject", "coop", "vs"))
results = []
for mode in modes:
    try:
        results.append(run(mode))
    except (RuntimeError, subprocess.TimeoutExpired) as failure:
        print(f"::error::{mode}: {failure}")
        results.append(False)
sys.exit(0 if all(results) else 1)
