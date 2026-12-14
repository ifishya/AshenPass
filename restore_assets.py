"""Restore the CC0 dependencies for a source checkout. The Windows build runs offline."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
from urllib.request import Request, urlopen

BASE = Path(__file__).resolve().parent
def restore(entry):
    name, (digest, url) = entry
    file = (BASE / name).resolve()
    if BASE / 'art' not in file.parents or not url.startswith("https://dl.polyhaven.org/"):
        raise ValueError(name)
    if file.exists() and hashlib.sha256(file.read_bytes()).hexdigest() == digest:
        return
    for i in range(3):
        try:
            with urlopen(Request(url, headers={"User-Agent":"AshenPassGame/0.1 (Godot 4)"}), timeout=60) as response:
                data = response.read()
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError("SHA256 mismatch: " + name)
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(data)
            print("OK", name, flush=True)
            return
        except Exception:
            if i == 2:
                raise
if __name__ == "__main__":
    files = json.loads((BASE / 'assets.json').read_text(encoding="utf8"))
    with ThreadPoolExecutor(5) as jobs:
        list(jobs.map(restore, files.items()))
    print("Verified",len(files),"files")
