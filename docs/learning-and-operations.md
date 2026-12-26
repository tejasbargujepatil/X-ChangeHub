# Learning and operations rollout

## Learning loop

Free and Premium members can open Quick practice from Learning Hub or Partner practice from an active exchange. Each person explains one idea, tries a variation, then identifies a gap. Partners use the same prompts and talk over their existing call or in person. Round progress is independent. Notes are stored in app preferences on the device by account and exchange. They are not encrypted separately. Avoid sensitive information. Only saved steps resume. Copying puts the whole recap on the device clipboard.

These are self-assessments without points or automatic grades. Use the existing graded quiz and challenges to test mastery. For a pilot, compare round completion, seven-day return, and completed exchanges with a baseline. Collect aggregate counts only after privacy review. A future shared round should require both participants to opt in before sending answers.

## Release sequence

1. Rehearse all migrations on staging, including the earlier prepaid migration. The new default changes the prior 1,000 Premium allowance to 5,000. Other custom values are preserved. Verify the operations policy and test the eight-hour boundary. A 9,000 weekly cap still applies.
2. Configure a dedicated Firestore service account in the correct Firebase project with only document read, create and update privileges needed for the mirror. Set XCH_MODERATION_CREDENTIAL in Supabase secrets to the base64 encoded service account JSON. Do not reuse the push credential. Review IAM scope before deployment.
3. Deploy Firestore rules and staff, learning, my-profile and mobile-push functions together. Rules read a private control document and can add Firestore reads. Test with two nonstaff pilot accounts, including an already signed-in device. Verify that user actions are denied during restriction and restored at expiry. Soft deletion keeps records for restoration. It does not erase identity, revoke all existing sessions, purge cached data or stop an already issued RTC grant. A separate data erasure process is needed for privacy requests.
4. Cross-store writes are not atomic. If Firestore sync fails, retry from Members and verify both systems. Recheck this after any timeout. Restoring an account leaves independent call-report suspensions intact. Deleting a session with bookings or payments is blocked.
5. Keep sales disabled per prepaid.md. Do not release until the staging checks above pass.

## Monitoring

Run `sh monitoring/init.sh` then `docker compose -f monitoring/compose.yaml up -d`. Local Grafana is on port 3100 with username admin and initial password in monitoring/runtime/grafana. Prometheus is on port 9090. Both bind to loopback. Keep runtime files out of source control and backups shared with others.

Deploy metrics with gateway JWT verification disabled only for that function. It checks a separate bearer secret on every request. Set XCH_METRICS_TOKEN to the contents of monitoring/runtime/scrape through secure provisioning. Replace runtime/targets.json with a file like `[{"targets":["PROJECT.supabase.co"]}]` using your own trusted project hostname. Recreate Prometheus after replacing mounted files. Verify up{job="xchangehub"} is 1 and exercise staging traffic. Until configured the missing-target alert is expected. The dashboard covers instrumented Edge traffic for the last five completed minutes and database size and connections. It does not cover direct Firebase traffic or RTC media quality.

The alerts are local. For production, use an always-on host, protected access, persistent backups and an Alertmanager receiver with an on-call owner. Test alert delivery before relying on it. Stop locally with `docker compose -f monitoring/compose.yaml down`.

The Trivy workflow checks repository dependencies, configuration and both pinned container images on pull requests, main pushes and Mondays. Review findings before merging. Update pinned digests after testing patches. The workflow needs GitHub Actions enabled.

## Referrals and startup

Both tiers can share a code from Learning Hub. A verified newer account can redeem once in its first seven days after winning a skill challenge. The inviter must be an older member. Each receives 25 learning points, with no cash or membership credit. The points are included in daily activity. Referral abuse by multiple accounts still needs operational review.

The home screen creates tabs on first use and keeps them alive for later visits. The startup access function checks staff and moderation state in a single database call. Benchmark cold start and tab switching on target phones before claiming a latency improvement.

## Local health checks

Start Docker Desktop before opening the local dashboards. Check http://localhost:9090/targets for both jobs. In Prometheus query `up`, `xch_connections` or `sum(xch_requests_5m)`. The graph page starts without a query. In Grafana open /d/xch-platform and choose the last 15 minutes. Empty latency is expected during periods without completed requests. The local stack cannot collect samples while this computer sleeps.
