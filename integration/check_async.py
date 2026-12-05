#!/usr/bin/env python3
"""Build and check async delivery, drop accounting, ordering and sink isolation."""
from pathlib import Path
import re
import subprocess
import tempfile

def check_records(path):
    lines = path.read_text().splitlines()
    last = [-1] * 4
    delivered = dropped = 0
    for line in lines:
        record = re.fullmatch(r'level=info msg=line producer=(\d+) index=(\d+)', line)
        if record:
            producer, index = map(int, record.groups())
            assert 0 <= producer < 4 and last[producer] < index < 25000, line
            last[producer] = index
            delivered += 1
        else:
            warning = re.fullmatch(r'level=warn msg="quill dropped records" dropped=(\d+)', line)
            assert warning, line
            dropped += int(warning.group(1))
    assert delivered + dropped == 100000, (delivered, dropped)
    return dropped


root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-async-") as temp:
    work = Path(temp)
    binary = work / "async-test"
    subprocess.run(["goose", "build", str(root / "integration/async_concurrency.goose"), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], cwd=work, check=True)
    assert check_records(work / "lossless.log") == 0
    dropped = check_records(work / "saturated.log")
    assert dropped > 0
    assert (work / "quill-async-b.tmp").read_text() == "level=info msg=separate\n" * 2
    print(f"Verified 100,000 lossless records and accounted for {dropped} drops with a four-slot queue.")
