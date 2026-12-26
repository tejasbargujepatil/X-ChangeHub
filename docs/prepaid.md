# Premium checkout rollout

The dashboard and Learning Hub show the plan without enabling charges. Premium lasts 30 days and never renews automatically. Supabase subscriptions control access. A verified Firebase identity maps to one Supabase profile. Keep Studio overrides unset for the Flutter web client.

1. Apply the prepaid migration before deploying the learning function. Leave sales disabled during rollout. The original admin test checkout stays separate.
2. Configure a single quantity, India-only Google Play one-time product `premium_30_days` at ₹299 for `com.xchangehub.xchangehub`. Disable discounts and multi-quantity. Use a dedicated Android Publisher service account with purchase verification and consumption access. Store its base64 JSON only in Supabase as `XCH_PLAY_CREDENTIAL`. License tester receipts do not activate production memberships.
3. Configure Razorpay automatic capture. Store the live key pair only in Supabase as `XCH_WEB_KEY_ID` and `XCH_WEB_KEY_SECRET`. Never reuse test keys. Allow the checkout script and frames in the web deployment policy. The public key is returned with a server-created order.
4. Before launch, verify provider flows in isolation, including pending purchases, interrupted checkout, replay, account switching, cancellation, failed capture and expiry. Implement and validate refund and chargeback reconciliation before enabling sales.
5. When approved, build Flutter with `--dart-define=XCH_PREPAID=true` and enable each channel separately via `XCH_PLAY_SALES` or `XCH_WEB_SALES` set to true. Web order creation also requires the operations checkout switch. Disable sales and deactivate the Play product to stop new sales. Keep verification credentials for outstanding purchases.
6. Check purchases re-queries unconsumed Play purchases or the five latest web orders. Server verification and the unique receipt transaction precede Play consumption. Review older unresolved orders manually. No automatic refund processing is included.
