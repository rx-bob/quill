#!/usr/bin/env python3
"""Verify async ratchet state follows queue order across producer threads."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-ratchet-") as temp:
    work = Path(temp)
    binary = work / "ratchet"
    subprocess.run(["goose", "build", str(root / "integration/ratchet.goose"), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], cwd=work, check=True)
    lines = (work / "ratchet-test.tmp").read_text().splitlines()
    assert lines == [
        "INFO   abcdefghijklmnopqrstuvwxyz123456789",
        "INFO   short" + " " * 30 + "value=1",
    ], lines
    print("async ratchet: fieldless producer sets width for another producer")
