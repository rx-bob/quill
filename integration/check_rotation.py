#!/usr/bin/env python3
"""Check rotated files preserve whole async records and account for drops."""
from pathlib import Path
import re
import subprocess
import tempfile
root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-rotation-") as temp:
    work = Path(temp)
    binary = work / "rotation-test"
    subprocess.run(["goose", "build", str(root / "integration/rotation_concurrency.goose"), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], cwd=work, check=True)
    files = sorted(work.glob("rotation.log*"), key=lambda p: int(p.suffix[1:]) if p.suffix[1:].isdigit() else 0, reverse=True)
    assert len(files) > 1 and len(files) <= 61
    last = [-1] * 4
    delivered = dropped = 0
    for path in files:
        data = path.read_bytes()
        assert len(data) <= 4096 and data.endswith(b"\n"), path
        for line in data.decode().splitlines():
            record = re.fullmatch(r'level=info msg=line producer=(\d+) index=(\d+)', line)
            if record:
                producer, index = map(int, record.groups())
                assert 0 <= producer < 4 and last[producer] < index < 1000, line
                last[producer] = index
                delivered += 1
            else:
                warning = re.fullmatch(r'level=warn msg="quill dropped records" dropped=(\d+)', line)
                assert warning, line
                dropped += int(warning.group(1))
    assert delivered + dropped == 4000, (delivered, dropped)
    print(f"rotation: {len(files)} files, {delivered} records, {dropped} drops; lines intact")
