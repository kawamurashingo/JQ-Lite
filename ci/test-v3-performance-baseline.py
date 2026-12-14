#!/usr/bin/env python3
"""Tests for correctness and failure reporting in the development benchmark."""

import importlib.util
import io
import json
from pathlib import Path
import random
import subprocess
import sys
import tempfile
import time
import unittest


spec = importlib.util.spec_from_file_location("baseline", Path(__file__).with_name("v3-performance-baseline.py"))
baseline = importlib.util.module_from_spec(spec)
spec.loader.exec_module(baseline)


class BenchmarkTests(unittest.TestCase):
    def test_json_type_and_order_verification(self):
        for left, right in (({"a": [True]}, {"a": [1]}),
                            ({"a": {"b": False}}, {"a": {"b": 0}}),
                            ([1, 2], [2, 1]), ([None], [])):
            self.assertFalse(baseline.same_json(left, right))
        self.assertTrue(baseline.same_json({"a": 1, "b": True}, {"b": True, "a": 1.0}))

    def test_rejects_warnings_failure_and_invalid_json(self):
        for code, output, diagnostics in ((0, b"null", b"warning"), (1, b"null", b""),
                                          (0, b"NaN", b""), (0, b"null\nnull", b"")):
            with self.subTest(output=output, diagnostics=diagnostics):
                with self.assertRaises(ValueError):
                    baseline.checked_output(subprocess.CompletedProcess([], code, output, diagnostics))

    def test_fixture_preserves_original_bytes(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            target = 1048576
            row = {"id": 123, "value": 7, "name": "example"}
            original = json.dumps([dict(row, id=i % 1000)
                                   for i in range(max(1, target // len(json.dumps(row))))])
            fixture = baseline.fixture_file(directory, target)
            self.assertEqual(fixture.read_bytes(), original.encode())
            self.assertEqual(fixture.stat().st_size, 1095754)

    def test_timeout_also_stops_descendant(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            marker = directory / "descendant-survived"
            descendant = "import time,pathlib; time.sleep(0.7); pathlib.Path(" + repr(str(marker)) + ").touch()"
            parent = "import subprocess,sys,time; subprocess.Popen([sys.executable,'-c'," + repr(descendant) + "]); time.sleep(10)"
            with self.assertRaises(subprocess.TimeoutExpired):
                baseline.process_group([sys.executable, "-c", parent], subprocess.DEVNULL,
                                       subprocess.DEVNULL, io.BytesIO(), 0.2)
            time.sleep(0.8)
            self.assertFalse(marker.exists())

    def test_failure_keeps_other_implementations_and_partial_samples(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            fixture = directory / "null.json"
            fixture.write_bytes(b"null\n")
            counter = directory / "counter"
            # v2 passes its warmup and first trial, then emits stderr on trial 2.
            code = ("import pathlib,sys; p=pathlib.Path(" + repr(str(counter)) + "); "
                    "n=int(p.read_text()) if p.exists() else 0; p.write_text(str(n+1)); "
                    "print('null'); sys.stderr.write('warning' if n==2 else '')")
            good = [sys.executable, "-c", "print('null')"]
            commands = {"v2": [sys.executable, "-c", code], "v3": good, "jq": good}
            output = directory / "result.json"
            def progress(records):
                baseline.save({"implementations": records}, output)
            records = baseline.run_workload(commands, fixture, directory, ".", 3, 5, 10,
                                            random.Random(963), False, progress)
            self.assertEqual(records["v2"]["status"], "failed")
            self.assertEqual(records["v2"]["completed_trials"], 1)
            self.assertIn("warning", records["v2"]["error"])
            self.assertNotIn("wall_ms", records["v2"])
            self.assertEqual(records["v3"]["status"], "passed")
            self.assertEqual(records["jq"]["completed_trials"], 3)
            persisted = json.loads(output.read_text())["implementations"]
            self.assertEqual(len(persisted["v2"]["samples"]), 1)
            self.assertEqual(persisted["v2"]["status"], "failed")


if __name__ == "__main__":
    unittest.main()
