"""Check an exported binary, not the editor or the development project."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

with tempfile.TemporaryDirectory(prefix="chronodeck-export-") as directory:
    root = Path(directory)
    log = root / "game.log"
    env = dict(os.environ, XDG_DATA_HOME=str(root / "xdg"), APPDATA=str(root / "appdata"))
    result = subprocess.run([*sys.argv[1:], "--headless", "--log-file", str(log),
                             "--", "--verify-export"], env=env, timeout=90,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding="utf-8", errors="replace")
    text = result.stdout
    if log.exists():
        text += "\n" + log.read_text(encoding="utf-8", errors="replace")
    print(text)
    errors = [line for line in text.splitlines()
              if re.search(r"(?:^|\s)(?:SCRIPT ERROR|ERROR|FATAL):", line)]
    for line in dict.fromkeys(errors):
        print("::error::" + line)
    if result.returncode or errors or "EXPORT-SMOKE OK" not in text:
        sys.exit("Der Export hat den Starttest nicht bestanden.")
