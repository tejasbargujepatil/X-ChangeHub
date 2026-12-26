# Android Home banner

XChangeHub Android is registered as unpublished in AdMob. Free Dashboard Banner is the only Google placement. It replaces the existing house promotion when enabled. No banner is requested for guests, demo, unknown entitlement, errors or Premium. The 320 × 50 banner needs 320 logical pixels inside the dashboard margins.

Use `--dart-define=XCH_ADMOB=true` for Google test ads. Without this flag the existing sponsor slot remains. For live traffic also supply `--dart-define=XCH_LIVE_ADS=true` on a release build. Do not interact with live ads for testing.

Before rollout

1. Complete AdMob payment setup. Link the public Play listing and verify readiness. Publish web/app-ads.txt on the developer website specified in Play. Verify the URL returns the exact file as plain text and check AdMob verification.
2. Configure applicable consent messages in Privacy & messaging. Review target age, Play ads declaration, advertising ID, Data safety and the public privacy policy before distribution.
3. Run flutter test --dart-define=XCH_ADMOB=true test/dashboard_banner_test.dart. Check the test creative, consent and privacy controls on Android, including narrow screens, rotation, dismissal, other tabs and a Premium upgrade.
4. Review docs/prepaid.md separately. AdMob payment setup does not activate Play purchases.
