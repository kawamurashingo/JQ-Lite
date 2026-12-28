#!/usr/bin/env python3
"""Measure the jq-lite child on Linux; no generated input file or SSH."""
import argparse
import hashlib
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parent.parent
ROW = b'{"id":1,"pad":"' + b'x' * (4096 - len(b'{"id":1,"pad":""}\n')) + b'"}\n'
assert len(ROW) == 4096
CHUNK = ROW * 256


def alarm_expired(_signum, _frame):
    raise TimeoutError("measurement exceeded the per-case timeout")


def measure(mib, timeout, perl):
    rows = mib * 256
    with tempfile.TemporaryFile() as stdout, tempfile.TemporaryFile() as stderr:
        start = time.monotonic()
        child = subprocess.Popen(
            [perl, str(ROOT / "bin/jq-lite"), "--json-lines", "--use", "JSON::PP", "-c", ".id"],
            stdin=subprocess.PIPE, stdout=stdout, stderr=stderr,
        )
        signal.alarm(timeout)
        try:
            for _ in range(mib):
                child.stdin.write(CHUNK)
            child.stdin.close()
            _, status, usage = os.wait4(child.pid, 0)
            child.returncode = os.waitstatus_to_exitcode(status)
        finally:
            signal.alarm(0)
            if child.returncode is None:
                child.kill()
                child.wait()
            if not child.stdin.closed:
                try:
                    child.stdin.close()
                except BrokenPipeError:
                    pass
        elapsed = time.monotonic() - start
        stderr.seek(0)
        error = stderr.read()
        if child.returncode != 0 or error:
            raise RuntimeError(f"exit={child.returncode}, stderr={error[:4096]!r}")
        stdout.seek(0)
        remaining = rows
        sha = hashlib.sha256()
        while remaining:
            count = min(remaining, 32768)
            expected = b"1\n" * count
            data = stdout.read(len(expected))
            if data != expected:
                raise RuntimeError("unexpected output or missing records")
            sha.update(data)
            remaining -= count
        if stdout.read(1):
            raise RuntimeError("extra output")
        print(f"{mib} MiB | {rows} records | {rows*2} output bytes | "
              f"RSS {usage.ru_maxrss} KiB | {elapsed:.2f} s | SHA-256 {sha.hexdigest()}",
              flush=True)
        if usage.ru_maxrss > 30 * 1024:
            raise RuntimeError("peak RSS exceeded 30 MiB on this host")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mib", nargs="+", type=int, choices=[10, 100, 1024, 10240],
                        default=[10, 100])
    parser.add_argument("--timeout", type=int, default=7200, help="seconds per case")
    parser.add_argument("--perl", default="perl")
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("--timeout must be positive")
    if not os.sys.platform.startswith("linux"):
        parser.error("Linux is required for ru_maxrss in KiB")
    signal.signal(signal.SIGALRM, alarm_expired)
    for mib in args.mib:
        measure(mib, args.timeout, args.perl)


if __name__ == "__main__":
    main()
