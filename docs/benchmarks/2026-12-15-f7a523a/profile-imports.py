"""Isolate bare Perl launch from JQ::Lite import, on the same host and interpreter."""
import argparse
import datetime
import json
from pathlib import Path
import platform
import random
import statistics
import subprocess
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--v2-root', type=Path, required=True)
parser.add_argument('--v3-root', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
commands = {'bare': ['perl', '-e', '0']}
sources = {}
for name, root in (('v2', args.v2_root.resolve()), ('v3', args.v3_root.resolve())):
    commands[name] = ['perl', '-I' + str(root / 'lib'), '-MJQ::Lite', '-e', '0']
    sources[name] = subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD']).decode().strip()
    assert not subprocess.check_output(['git', '-C', str(root), 'status', '--porcelain', '--', 'lib', 'bin'])
samples = {name: [] for name in commands}
rng = random.Random(963)
for trial in range(101):
    order = list(commands)
    rng.shuffle(order)
    for name in order:
        start = time.perf_counter()
        process = subprocess.run(commands[name], capture_output=True, timeout=10)
        elapsed = (time.perf_counter() - start) * 1000
        assert process.returncode == 0 and not process.stdout and not process.stderr
        if trial:
            samples[name].append(elapsed)
records = {}
for name, values in samples.items():
    quartiles = statistics.quantiles(values, n=4, method='inclusive')
    records[name] = {'median_ms': statistics.median(values), 'q1_ms': quartiles[0],
                     'q3_ms': quartiles[2], 'raw_ms': values}
report = {'schema_version': 1, 'measured_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(),
          'platform': platform.platform(), 'python': platform.python_version(),
          'perl': subprocess.check_output(['perl', '-V']).decode(),
          'sources': sources, 'commands': commands,
          'protocol': 'One warmup and 100 launches per command; shuffled order, seed 963. Wall time includes launch through capture/exit; empty output is required. Separate shared host from CI; no RSS measurement.',
          'results': records}
args.output.write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({name: {key: value for key, value in record.items() if key != 'raw_ms'}
                  for name, record in records.items()}))
