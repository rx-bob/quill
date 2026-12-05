"""Hold back the pipe reader until a four-slot async producer has finished."""
import json
from pathlib import Path
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="quill-overload-") as directory:
    work = Path(directory)
    binary = work / "overload"
    subprocess.run(["goose", "build", "-o", binary, root / "integration/overload.goose"], check=True)
    with subprocess.Popen([binary], cwd=work, stdout=subprocess.PIPE) as producer:
        try:
            deadline = time.monotonic() + 15
            while not (work / "produced").exists():
                assert producer.poll() is None, "producer exited before logging finished"
                assert time.monotonic() < deadline, "producer waited for the reader"
                time.sleep(0.01)
            stdout, _ = producer.communicate(timeout=15)
        finally:
            if producer.poll() is None:
                producer.kill()
        assert producer.returncode == 0
    delivered = dropped = 0
    last = -1
    for line in stdout.splitlines():
        record = json.loads(line)
        if record["msg"] == "load":
            assert record["level"] == "info" and last < record["seq"] < 100000
            last = record["seq"]
            delivered += 1
        else:
            assert record["level"] == "warn" and record["msg"] == "quill dropped records"
            assert record["dropped"] > 0
            dropped += record["dropped"]
    assert delivered > 0 and dropped > 0 and delivered + dropped == 100000, (delivered, dropped)
    print(f"Overload: {delivered} delivered and {dropped} reported dropped before close returned.")
