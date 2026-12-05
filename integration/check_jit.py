#!/usr/bin/env python3
from pathlib import Path
import subprocess
root = Path(__file__).resolve().parents[1]
r = subprocess.run(["goose", "run", str(root / "integration/jit_fallback.goose")], capture_output=True, text=True, check=True)
assert r.stderr.count("quill: async mode needs a built program; logging synchronously") == 1, r.stderr
assert "first" in r.stdout and "second" in r.stdout, r.stdout
print("jit fallback: one notice for two loggers")
