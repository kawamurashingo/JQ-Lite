# Current v3 candidate performance evidence — 2026-12-15 JST

Measurement tooling: [`a1c30bb`](https://github.com/kawamurashingo/JQ-Lite/commit/a1c30bbca9d94fd009c9bf1a76b2ffe55b9d525e), [PR #964](https://github.com/kawamurashingo/JQ-Lite/pull/964).
Source pins: v2.59 `9b593cdc3c9b624305c0e5515978d861e41a4fa7`; v3 `f7a523ac9812c133e8c2ac688b0d1b532528c042`; jq 1.7.
Hosted run: [49393776485](https://github.com/kawamurashingo/JQ-Lite/actions/runs/49393776485).

Each regular workload used one warmup and ten measured trials per implementation, shuffled order with seed 963.
Every output matched jq as an ordered, typed JSON value, with zero exit and empty stderr.
Wall time includes process launch, GNU time and file output through process exit; Python JSON decoding and comparison are excluded.
RSS is GNU time %M for each CLI process in KiB. Quartiles use the inclusive method.
All three implementations share a host within each job. Separate jobs may use different hardware; do not combine these into an overall score.
The raw files retain exact fixture bytes and hashes, environment, source revisions and file fingerprints, limits, warmups and every sample.
These files preserve the measurements beyond the Actions artifact expiration. This evidence branch is separate from the release candidate.

## Regular wall time

| Target | Query | v2 seconds [Q1, Q3] | v3 seconds [Q1, Q3] | jq seconds [Q1, Q3] | v3/v2 median |
|---|---|---:|---:|---:|---:|
| 1 KiB | extract | 0.0466 [0.0464, 0.0467] | 0.0517 [0.0513, 0.0518] | 0.0025 [0.0024, 0.0025] | 1.111 |
| 1 KiB | filter | 0.0484 [0.0481, 0.0485] | 0.0534 [0.0533, 0.0536] | 0.0026 [0.0026, 0.0027] | 1.104 |
| 1 KiB | sum | 0.0508 [0.0503, 0.0514] | 0.0543 [0.0539, 0.0546] | 0.0027 [0.0026, 0.0027] | 1.068 |
| 1 KiB | sort | 0.0478 [0.0475, 0.0481] | 0.0531 [0.0529, 0.0533] | 0.0027 [0.0026, 0.0027] | 1.109 |
| 1 MiB | extract | 1.1564 [1.1511, 1.1636] | 1.1606 [1.1578, 1.1740] | 0.0315 [0.0313, 0.0317] | 1.004 |
| 1 MiB | filter | 2.3342 [2.3315, 2.3398] | 2.0575 [2.0531, 2.0691] | 0.0582 [0.0579, 0.0585] | 0.881 |
| 1 MiB | sum | 5.1531 [5.1490, 5.1636] | 2.9449 [2.9421, 2.9597] | 0.0444 [0.0440, 0.0446] | 0.571 |
| 1 MiB | sort | 1.6630 [1.6585, 1.6687] | 1.7045 [1.6977, 1.7214] | 0.0866 [0.0858, 0.0870] | 1.025 |
| 10 MiB | extract | 13.6514 [13.5672, 13.7335] | 13.6067 [13.5560, 13.6418] | 0.3494 [0.3486, 0.3510] | 0.997 |
| 10 MiB | filter | 22.8677 [22.8193, 22.9096] | 20.0475 [20.0281, 20.0733] | 0.6104 [0.6074, 0.6142] | 0.877 |
| 10 MiB | sort | 12.8643 [12.8188, 12.8980] | 13.1291 [13.1110, 13.1743] | 0.8486 [0.8080, 0.8667] | 1.021 |

## Regular peak RSS

| Target | Query | v2 median KiB | v3 median KiB | jq median KiB | v3/v2 median |
|---|---|---:|---:|---:|---:|
| 1 KiB | extract | 17,790 | 18,748 | 3,678 | 1.054 |
| 1 KiB | filter | 17,782 | 18,912 | 3,684 | 1.064 |
| 1 KiB | sum | 17,766 | 18,924 | 3,632 | 1.065 |
| 1 KiB | sort | 17,800 | 18,868 | 3,672 | 1.060 |
| 1 MiB | extract | 27,734 | 28,752 | 19,192 | 1.037 |
| 1 MiB | filter | 46,344 | 47,340 | 20,620 | 1.021 |
| 1 MiB | sum | 33,250 | 33,524 | 20,222 | 1.008 |
| 1 MiB | sort | 35,934 | 37,108 | 22,078 | 1.033 |
| 10 MiB | extract | 116,964 | 117,984 | 166,520 | 1.009 |
| 10 MiB | filter | 303,762 | 301,192 | 181,278 | 0.992 |
| 10 MiB | sort | 198,252 | 199,360 | 197,202 | 1.006 |

## Minimal identity query

One warmup and 100 measured launches per implementation, tiny JSON I/O included; GNU time is excluded.

| Implementation | Median ms [Q1, Q3] |
|---|---:|
| v2 | 45.415 [45.141, 45.611] |
| v3 | 50.573 [50.305, 50.831] |
| jq | 1.879 [1.835, 1.918] |

## Bounded 100 MiB extraction diagnostic

Actual input: 109,576,126 bytes. Separate shared host, with full environment in the raw file.
One warmup and one measured trial per implementation, 180-second attempt timeout, 240-second total process budget.
GNU time was unpacked locally; the raw record documents the executable-path adjustment and package hash.
**One trial is diagnostic only; it cannot establish an improvement or dispersion.**

| Implementation | Status | Measured seconds | Peak RSS KiB |
|---|---|---:|---:|
| v2 | passed | 112.703 | 1,008,632 |
| v3 | passed | 114.515 | 1,009,704 |
| jq | passed | 2.654 | 1,639,732 |

## Raw files

- [1024-all.json](1024-all.json) — SHA-256 `f0f0538162d66432eb6ead8212c243e38008457cdb88ab289c501c8d176880a7`
- [1048576-all.json](1048576-all.json) — SHA-256 `22743461dfdbd21c3226dc38ab0fb4e55e9424052efe6975274a0e55f3533cd9`
- [10485760-extract.json](10485760-extract.json) — SHA-256 `933e93b9d722015bc1e6462543e408ba909da8b7272e4e4c57469c41399156f5`
- [10485760-filter.json](10485760-filter.json) — SHA-256 `469dcbbac5ded4d7c313f0a32e19a2a902d16b16c1ff6f493ba079a38f697f43`
- [10485760-sort.json](10485760-sort.json) — SHA-256 `a54faa366fdfd248b00eb9e1f42858a584b8d637af775d8d49846462feaf785b`
- [local-extract-100m.json](local-extract-100m.json) — SHA-256 `784f0ceeaa95e124f3e7c8acec721d5f9860909e6faab0453655b6c4f4aa25fc`
- [provenance.json](provenance.json) — SHA-256 `637f75f64979eb04ee5e6c0fee7d5a69d744ba82add0628bf7239d861d456b46`

Historical package and installation-size evidence and the reproducible protocol are in [v3-performance.md](../../v3-performance.md).
These workload-specific results do not establish that v3 is universally faster or smaller, and do not authorize a release.
