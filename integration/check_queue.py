"""Exercise the native queue's byte and record bounds using tiny deterministic limits."""
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-queue-") as directory:
    for source in sorted((root / "test/native").glob("*_test.c")):
        binary = Path(directory) / source.stem
        subprocess.run([os.environ.get("CC", "cc"), "-std=gnu11", "-Wall", "-Wextra", "-Werror",
                        "-pthread", source, "-o", binary], check=True)
        subprocess.run([binary], check=True)
        print(f"Passed {source.stem}")
