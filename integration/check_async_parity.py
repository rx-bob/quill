#!/usr/bin/env python3
from pathlib import Path
import subprocess
import tempfile
root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-parity-") as temp:
    binary = Path(temp) / "parity"
    subprocess.run(["goose", "build", str(root / "integration/async_parity.goose"), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], cwd=temp, check=True)
    assert (Path(temp) / "direct.tmp").read_bytes() == (Path(temp) / "async.tmp").read_bytes()
    print("async/direct parity: pretty, logfmt, json")
