# Complete v2/v3 comparison retry — 2026-12-15 JST

[PR #964](https://github.com/kawamurashingo/JQ-Lite/pull/964), exact tooling head `23b22b5c4b0a610c35ad9ce9635fd86fa16be567`.
Source pins: v2.59 `9b593cdc3c9b624305c0e5515978d861e41a4fa7`; v3 `f7a523ac9812c133e8c2ac688b0d1b532528c042`; jq 1.7.
[Hosted run 49406453299](https://github.com/kawamurashingo/JQ-Lite/actions/runs/49406453299): **all six benchmark jobs passed**.

This is a fresh same-host comparison within each job. Each implementation completed one warmup and ten accepted measured trials for every query; startup has one warmup and 100 measured launches. All accepted commands exited zero, emitted no stderr and matched jq as ordered, typed JSON.
Large-input limits are 120 seconds per attempt and 1,320 process seconds per implementation, including warmup. The job bound is 75 minutes. The fixture bytes, source pins, queries, ten samples, seeded shuffle and correctness checks match the earlier protocol; time limits were increased.
The [old incomplete run](../2026-12-15-f7a523a/README.md) is retained. Its v2 10 MiB aggregation samples are not pooled with this retry. Separate jobs can use different hardware, so do not combine rows into an overall score. Wall time excludes Python JSON decoding and comparison; RSS is GNU time %M in KiB.

The startup-loading implementation in [PR #967](https://github.com/kawamurashingo/JQ-Lite/pull/967) has a [separate before/after profile](../2026-12-15-f840c88/README.md). It is not the v3 source pin measured in this table.

## Wall time

| Target | Query | v2 seconds [Q1, Q3] | v3 seconds [Q1, Q3] | jq seconds [Q1, Q3] | v3/v2 |
|---|---|---:|---:|---:|---:|
| 1 KiB | extract | 0.0421 [0.0410, 0.0432] | 0.0460 [0.0450, 0.0464] | 0.0028 [0.0027, 0.0029] | 1.093 |
| 1 KiB | filter | 0.0428 [0.0423, 0.0441] | 0.0470 [0.0468, 0.0477] | 0.0029 [0.0027, 0.0031] | 1.100 |
| 1 KiB | sum | 0.0473 [0.0458, 0.0481] | 0.0491 [0.0484, 0.0500] | 0.0030 [0.0029, 0.0031] | 1.037 |
| 1 KiB | sort | 0.0432 [0.0423, 0.0435] | 0.0476 [0.0470, 0.0485] | 0.0029 [0.0028, 0.0030] | 1.101 |
| 1 MiB | extract | 0.8801 [0.8770, 0.8816] | 0.8857 [0.8834, 0.8882] | 0.0244 [0.0241, 0.0249] | 1.006 |
| 1 MiB | filter | 1.7955 [1.7907, 1.7976] | 1.5872 [1.5840, 1.5919] | 0.0477 [0.0473, 0.0480] | 0.884 |
| 1 MiB | sum | 3.9829 [3.9774, 3.9870] | 2.2445 [2.2388, 2.2683] | 0.0352 [0.0346, 0.0363] | 0.564 |
| 1 MiB | sort | 1.2588 [1.2569, 1.2616] | 1.2869 [1.2854, 1.2896] | 0.0665 [0.0651, 0.0669] | 1.022 |
| 10 MiB | extract | 10.6665 [10.6584, 10.6971] | 10.6766 [10.6430, 10.6957] | 0.2848 [0.2837, 0.2867] | 1.001 |
| 10 MiB | filter | 29.2521 [29.1828, 29.3814] | 25.6868 [25.5470, 25.8671] | 0.6719 [0.6711, 0.6749] | 0.878 |
| 10 MiB | sort | 12.8352 [12.8013, 12.9118] | 13.1139 [13.0964, 13.1568] | 0.8800 [0.8504, 0.9081] | 1.022 |
| 10 MiB | sum | 39.8524 [39.8064, 39.9095] | 22.0874 [22.0217, 22.2389] | 0.3382 [0.3265, 0.3529] | 0.554 |

## Peak RSS

| Target | Query | v2 median KiB | v3 median KiB | jq median KiB |
|---|---|---:|---:|---:|
| 1 KiB | extract | 17,768 | 18,804 | 3,690 |
| 1 KiB | filter | 17,770 | 18,882 | 3,668 |
| 1 KiB | sum | 17,772 | 18,932 | 3,658 |
| 1 KiB | sort | 17,804 | 18,932 | 3,704 |
| 1 MiB | extract | 27,724 | 28,718 | 19,208 |
| 1 MiB | filter | 46,270 | 47,228 | 20,590 |
| 1 MiB | sum | 33,274 | 33,402 | 20,232 |
| 1 MiB | sort | 35,926 | 37,100 | 22,064 |
| 10 MiB | extract | 117,014 | 117,978 | 166,632 |
| 10 MiB | filter | 303,704 | 301,098 | 181,148 |
| 10 MiB | sort | 198,302 | 199,356 | 197,212 |
| 10 MiB | sum | 171,980 | 161,586 | 175,086 |

## Minimal identity startup

| Implementation | Median ms [Q1, Q3] |
|---|---:|
| v2 | 40.860 [39.602, 42.119] |
| v3 | 44.940 [43.503, 46.843] |
| jq | 2.117 [2.020, 2.231] |

These results are workload-specific. Improvements in selected filters/aggregation do not establish universal speed or lightness; tiny-input startup and source size remain tradeoffs. Runtime source and installation-size scopes are distinct.

## Raw data and provenance

- [1024-all.json](1024-all.json) — SHA-256 `c575b91c281006ef7d4c79bf6e9aca4d64723bbc08cb7f746f883c5525a1aa4b`
- [1048576-all.json](1048576-all.json) — SHA-256 `54e72f713e455e0884843edb2b9cec5292b6c88d104d83cf3a0e4ad017f62b5f`
- [10485760-extract.json](10485760-extract.json) — SHA-256 `2cb78e24ab722d86db0d744f77079882646a79c1efc1d72ae92c55100e0e05eb`
- [10485760-filter.json](10485760-filter.json) — SHA-256 `ea580550fd09e31492501a3a80aa328673a2d41d6a70f542ba0e16e51da51b5f`
- [10485760-sort.json](10485760-sort.json) — SHA-256 `98e3a46edcace38dbf54de9288cdb40f49e61402306511f6e620917305b3da6c`
- [10485760-sum.json](10485760-sum.json) — SHA-256 `ce09afafcdcee2a3261e02ed6b433cb4b08493ffb61f983834816ae4055169a7`
- [provenance.json](provenance.json) — SHA-256 `7b9217a9bf8a8f1912012ee4dd13f0879ee1b42f95407f2ca5f85814d21321ce`

The ZIP digests were checked against the Actions artifact metadata before extracting these original JSON files. The files preserve environment, runtime fingerprints, exact fixtures, limits, warmups and every sample beyond artifact expiry.
