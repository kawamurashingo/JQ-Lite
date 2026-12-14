# On-demand engine loading — 2026-12-15 JST

Implementation: [PR #967](https://github.com/kawamurashingo/JQ-Lite/pull/967), exact head `f840c88b24d916df3ba763a624e3a665934ec118`.
Before: `f7a523ac9812c133e8c2ac688b0d1b532528c042`. After: the #967 head above. These are v3-before/v3-after results, separate from the v2/v3 baseline.

The change defers the runtime until the first query, the parser/evaluator until a non-identity query, and general filters/builtins until they are needed. The documented exception hierarchy is still available on import. Public method signatures, dependencies and query semantics are retained.

## Method

One warmup and 100 wall-time samples per startup case, interleaving before/after in seeded shuffled order on the same shared host. Ten separate peak-RSS samples follow each case. Wall timing excludes GNU time, Python JSON decoding and comparison; GNU time %M measures RSS in KiB. All commands exit zero, emit no stderr and produce the expected typed JSON result.
The import and constructor probes print a tiny JSON null so they use the same output verifier as CLI probes. RSS-phase timings are not pooled with unwrapped timings. Environment, limits, source revisions, runtime file hashes, tool hashes and every sample are in the raw JSON.

Reproducer: [profile-startup.py](profile-startup.py), using benchmark helpers from `23b22b5c4b0a610c35ad9ce9635fd86fa16be567`.

```sh
python3 profile-startup.py \
  --before-root /path/to/f7a523a --after-root /path/to/f840c88 \
  --harness-root /path/to/23b22b5 --time-executable /usr/bin/time \
  --output local-startup-profile.json
```

## Startup wall time

| Case | Before ms [Q1, Q3] | After ms [Q1, Q3] | Median change |
|---|---:|---:|---:|
| import | 47.340 [44.727, 54.188] | 14.615 [13.807, 16.259] | -69.1% |
| construct | 52.468 [47.888, 58.571] | 16.369 [14.506, 18.031] | -68.8% |
| identity | 66.064 [61.925, 72.698] | 56.998 [53.437, 60.755] | -13.7% |
| field | 62.396 [59.013, 67.064] | 54.383 [52.796, 58.572] | -12.8% |
| builtin | 62.011 [60.081, 65.606] | 63.467 [61.217, 68.953] | +2.3% |

The benefit is concentrated in import, construction, identity and simple named paths. The tiny builtin probe still loads the full engine and measured a 2.3% higher median; this change is not a general throughput optimization.

## Startup peak RSS

| Case | Before median KiB | After median KiB |
|---|---:|---:|
| import | 12,800 | 5,760 |
| construct | 12,800 | 5,760 |
| identity | 16,000 | 14,464 |
| field | 16,000 | 14,720 |
| builtin | 16,000 | 16,000 |

## Filter throughput control

Exact original 1 MiB target fixture: 1,095,754 bytes; query `[.[] | select(.id > 10)]`. One warmup and ten measured trials per implementation; all outputs matched jq 1.7 in order and JSON types with empty stderr. No peak-RSS measurement in this phase.

| Implementation | Median seconds [Q1, Q3] |
|---|---:|
| before | 2.1526 [2.1215, 2.1717] |
| after | 2.1716 [2.1480, 2.1940] |
| jq | 0.0540 [0.0531, 0.0591] |

The after median is 0.9% higher in this control, with overlapping quartile ranges. No throughput improvement is claimed. Do not generalize from this one host or combine these samples with earlier CI runs.

## Size and validation

Runtime source (library modules plus CLI) is 416,035 bytes before and 416,238 after (+203 bytes, +0.049%). No overall source-size reduction is claimed.

Local warning-strict full suite: **312 files / 9,362 tests passed**. A fresh-interpreter regression covers loading stages, public exception availability, first-call input errors, named fields, builtins, variable isolation and error recovery. Two internal tests now import their private dependencies explicitly; assertions are unchanged.

[Perl matrix](https://github.com/kawamurashingo/JQ-Lite/actions/runs/49407598529), [jq differential](https://github.com/kawamurashingo/JQ-Lite/actions/runs/49407598428), [package/install](https://github.com/kawamurashingo/JQ-Lite/actions/runs/49407598430). All three linked exact-head PR workflows passed. The exact-head automatic code review completed with no findings.

## Raw files

- [local-startup-profile.json](local-startup-profile.json) — SHA-256 `d0c39d98d3e5b4f5d4238886f50b62c007751ee46ebd0fb94751dcc35c53e259`
- [profile-startup.py](profile-startup.py) — SHA-256 `886ecdc90def90bbb74afffd2e6fa47dfb9b947dfaae32ddcc48deec6415780c`
