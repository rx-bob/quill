"""Build the example and verify terminal selection, level filtering and concurrent writes."""
import os
import pty
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def build(work, source, *flags):
    binary = work / Path(source).stem
    subprocess.run(["goose", "build", *flags, "-o", binary, ROOT / source], check=True)
    return binary


def terminal_lines(binary, work, env):
    master, slave = pty.openpty()
    try:
        process = subprocess.Popen([binary], cwd=work, stdout=slave, env=env)
    finally:
        os.close(slave)
    data = bytearray()
    try:
        while True:
            try:
                chunk = os.read(master, 8192)
            except OSError as error:
                if error.errno == 5:  # Linux signals EOF on a pty with EIO.
                    break
                raise
            if not chunk:
                break
            data.extend(chunk)
    finally:
        os.close(master)
    assert process.wait() == 0
    return bytes(data).splitlines()


with tempfile.TemporaryDirectory(prefix="quill-direct-") as directory:
    work = Path(directory)
    example = build(work, "examples/server.goose")
    lines = subprocess.check_output([example], cwd=work).splitlines()
    assert len(lines) == 5 and all(line.startswith(b"time=") for line in lines), lines
    assert b'req_id=9f2a1c retry_in=5s' in lines[2]
    assert b'entries=4096 region=eu-west' in lines[4]
    env = os.environ.copy()
    env.pop("NO_COLOR", None)
    assert b"\x1b[32mINFO " in terminal_lines(example, work, env)[0]
    plain = terminal_lines(example, work, {**env, "NO_COLOR": "1"})
    assert all(b"\x1b" not in line for line in plain)
    example = build(work, "examples/server.goose", "-D", "QUILL_MIN_LEVEL=3")
    filtered = subprocess.check_output([example], cwd=work).splitlines()
    assert len(filtered) == 2 and b"level=warn" in filtered[0] and b"level=error" in filtered[1]

    direct = build(work, "integration/direct.goose")
    counts = [0] * 8
    for line in subprocess.check_output([direct], cwd=work).splitlines():
        record = re.fullmatch(rb"INFO   line +producer=([0-7]) seq=(\d+)", line)
        assert record, line
        producer, seq = map(int, record.groups())
        assert counts[producer] == seq, line
        counts[producer] += 1
    assert counts == [10000] * 8, counts

    file_writer = build(work, "integration/file_concurrency.goose")
    subprocess.run([file_writer], cwd=work, check=True)
    assert (work / "quill-concurrent.tmp").read_bytes() == b"INFO   line\n" * 80000
    child = build(work, "integration/context_thread.goose")
    assert re.fullmatch(rb"ERROR  worker +req_id=9f2a1c\n", subprocess.check_output([child], cwd=work))
    print("Verified terminal selection, compile-time floor, child context and 160,000 concurrent writes.")
