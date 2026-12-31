# Campus pilot checks

The synthetic harness uses 10,000 generated profiles in a temporary local PostgreSQL cluster and a loopback Deno server. It exercises the learning handler for community and support reads. It replaces hosted identity and REST transport with fixtures and local SQL. It excludes mobile networks, cold Edge starts, AI inference, payment providers, Firestore, push and Agora. These numbers cannot predict hosted capacity.

Run bash tools/staging/run.sh for a burst and RAMP_HTTP=1 bash tools/staging/run.sh for a gradual ramp. RESTORE_ONLY=1 exercises the migrations and cold restore separately. Use a local PostgreSQL bin directory via PG_BIN and a Deno executable via DENO_BIN. Run as an unprivileged local user.

## Results on 27 December 2026

| Concurrent workers | Ramp requests/s | Ramp p95 | Burst p95 |
|---|---:|---:|---:|
| 100 | 10,287 | 17.46 ms | 40.66 ms |
| 500 | 12,837 | 45.73 ms | 90.13 ms |
| 1,000 | 7,646 | 207.38 ms | Aborted after 66 connection resets |

Each measured ramp step lasted about ten seconds after warmup. The ramp had no HTTP failures. Monitoring accounted for all 835,153 requests including warmup. The burst used no warmup. It failed at 1,000 so no successful throughput claim applies there. Investigate socket admission limits on an isolated hosted environment before promoting campus-wide access.

The synthetic cold restore verified profiles, identity links, access restrictions, receipts, campus enrolment, single-day scoring and minimum team size. It does not validate recoverability of the production database.

## Release gates

- Check build 28 from the Play testing track on an affected phone. Verify version code and Play installer before interpreting crash logs.
- Verify ad consent, ad ID declarations and live unit eligibility before enabling live inventory.
- Validate the India ₹499 Play product and verified web capture, refunds, cancellation, duplicates and account binding. Keep real charges off while these checks are pending.
- Test interactive video with at least two physical devices and compare network and buffer measurements. No measured latency reduction is claimed.
- Confirm the incident delivery channel and test an alert with a designated recipient before relying on notifications.
