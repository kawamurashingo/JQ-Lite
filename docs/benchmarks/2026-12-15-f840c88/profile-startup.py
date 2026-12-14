"""Paired startup and filter measurements using the #964 correctness helpers."""
import argparse
import datetime
import hashlib
import importlib.util
import json
from pathlib import Path
import random
import statistics
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--before-root', type=Path, required=True)
parser.add_argument('--after-root', type=Path, required=True)
parser.add_argument('--harness-root', type=Path, required=True)
parser.add_argument('--time-executable', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
harness = args.harness_root.resolve() / 'ci/v3-performance-baseline.py'
spec = importlib.util.spec_from_file_location('baseline', harness)
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)
roots = {'before': args.before_root.resolve(), 'after': args.after_root.resolve()}
commands = {name: ['perl', '-I' + str(root / 'lib'), str(root / 'bin/jq-lite')]
            for name, root in roots.items()}
commands['jq'] = ['jq']
report = {
    'schema_version': 1, 'status': 'running',
    'started_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'environment': bench.environment(commands, roots),
    'harness_revision': bench.optional_command(['git', '-C', str(args.harness_root), 'rev-parse', 'HEAD']),
    'harness_sha256': bench.file_sha256(harness),
    'profile_sha256': bench.file_sha256(Path(__file__)),
    'gnu_time': bench.optional_command([str(args.time_executable), '--version']),
    'gnu_time_sha256': bench.file_sha256(args.time_executable),
    'protocol': 'Each startup case: one warmup, 100 wall trials without GNU time, then ten separate peak-RSS trials. Filter: one warmup and ten trials. Order shuffled per round, seed 963. Wall excludes Python JSON decoding/verification. RSS is GNU time %M in KiB; its wall samples are not pooled with unwrapped timings.',
    'startup': {},
}
bench.save(report, args.output)
try:
    assert report['environment']['jq'] == 'jq-1.7'
    assert all(item['runtime_diff'] == '' for item in report['environment']['implementations'].values())
    rng = random.Random(963)
    with tempfile.TemporaryDirectory(prefix='jq-lite-startup-') as temporary:
        directory = Path(temporary)
        for case, text, query, expected in (
            ('import', 'null', None, None),
            ('construct', 'null', None, None),
            ('identity', 'null', '.', None),
            ('field', '{"a":1}', '.a', 1),
            ('builtin', '[1,2,3]', 'length', 3),
        ):
            fixture = directory / 'input.json'
            fixture.write_text(text + '\n')
            selected = {}
            for name, root in roots.items():
                if query is None:
                    code = ('JQ::Lite->new; ' if case == 'construct' else '') + 'print q(null)'
                    selected[name] = ['perl', '-I' + str(root / 'lib'), '-MJQ::Lite', '-e', code]
                else:
                    selected[name] = commands[name] + ['-c', query]
            records = {name: {'raw_wall': [], 'raw_rss_kib': []} for name in roots}
            for trial in range(101):
                order = list(roots)
                rng.shuffle(order)
                for name in order:
                    actual, sample = bench.measure(selected[name], fixture, directory, 10, rss=False)
                    assert bench.same_json(actual, expected), (case, name, actual)
                    if trial:
                        records[name]['raw_wall'].append(sample)
            for trial in range(10):
                order = list(roots)
                rng.shuffle(order)
                for name in order:
                    rss_file = directory / 'peak-rss'
                    command = [str(args.time_executable), '-f', '%M', '-o', str(rss_file), *selected[name]]
                    actual, _ = bench.measure(command, fixture, directory, 10, rss=False)
                    assert bench.same_json(actual, expected), (case, name, actual)
                    records[name]['raw_rss_kib'].append(int(rss_file.read_text().strip()))
            for record in records.values():
                record['wall_ms'] = bench.summary(record['raw_wall'], 'wall_ms')
                record['peak_rss_kib'] = bench.summary([{'rss': value} for value in record['raw_rss_kib']], 'rss')
            report['startup'][case] = records
            bench.save(report, args.output)
            print(json.dumps({'case': case, 'medians_ms': {name: rec['wall_ms']['median'] for name, rec in records.items()}}), flush=True)
        fixture = bench.fixture_file(directory, 1048576)
        report['filter_fixture'] = {'bytes': fixture.stat().st_size, 'sha256': bench.file_sha256(fixture)}
        def progress(records):
            report['filter'] = records
            bench.save(report, args.output)
        report['filter'] = bench.run_workload(commands, fixture, directory, '[.[] | select(.id > 10)]',
                                               10, 30, 330, random.Random(963), False, progress)
        assert all(item['status'] == 'passed' for item in report['filter'].values())
    report['status'] = 'passed'
except Exception as error:
    report['status'] = 'failed'
    report['error'] = repr(error)
    raise
finally:
    report['finished_utc'] = datetime.datetime.now(datetime.timezone.utc).isoformat()
    bench.save(report, args.output)
