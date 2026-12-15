# Framewell 1.0.0 and MacShot 4.4.0

On one Apple silicon Mac, the two processing engines produced matching output checks for all 12 shared tasks. The median of the 12 relative changes in processing time was +0.52% for Framewell. The largest absolute difference between task medians was 0.64 ms.

| Median time | MacShot | Framewell |
| --- | ---: | ---: |
| PNG, 2560 × 1600 | 47.87 ms | 47.80 ms |
| PNG, 3840 × 2160 | 93.80 ms | 93.95 ms |
| JPEG, 85% quality | 11.58 ms | 11.64 ms |
| Stitch eight frames | 116.72 ms | 117.36 ms |
| Encode 18 GIF frames | 8.36 ms | 8.30 ms |
| Save with history full at factory settings | 64.31 ms | 65.13 ms |

After 55 synthetic screenshots, MacShot retained 10 images using 9.12 MiB. Framewell retained 50 using 45.59 MiB. At a limit of 10 both used 9.12 MiB.

## Scope

The processing tests used optimized arm64 source builds on macOS 27.2.1 with Xcode 27.2. Each shared task had 36 measured repetitions per build across 12 balanced blocks, for 864 observations. Full-history measurements were separate. The packaged apps were checked manually for opening an image and entering crop mode. Live capture, recording, Vision OCR, startup, idle memory and battery use remain unmeasured.

Both builds passed 381 shared checks. Two screen-dependent tests skipped and one history assertion failed on both. The simulated disk-full error left a zero-byte index but no phantom entry. Both recovered on retry. Framewell passed 10 additional library tests. See [earlier development test results](../../Verification.md) for unresolved issues outside the comparison.

[Shared timings](shared-summary.csv) · [Library and history timings](additional-summary.csv) · [Test results](test-results.csv) · [Interactive report](report.html)

Open the local copy of `report.html` in a browser to switch between median and 95th-percentile results.
