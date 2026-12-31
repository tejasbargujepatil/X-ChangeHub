import 'dart:async';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'growth.dart';
import 'pay_stub.dart' if (dart.library.js_interop) 'pay_web.dart';

class Prepaid extends ChangeNotifier {
  Prepaid(this.h);
  final Growth h;
  static const product = 'premium_30_days';
  static const enabled =
      bool.fromEnvironment('XCH_PREPAID', defaultValue: kReleaseMode) &&
      useSupabaseHub &&
      !testRelease;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool? playPackage;

  static ProductDetails? verifiedPlan(List<ProductDetails> products) {
    if (products.length != 1) return null;
    final p = products.single;
    if (p.id != product ||
        p.currencyCode != 'INR' ||
        p.rawPrice != premiumPaise / 100)
      return null;
    return p;
  }

  String get unavailableReason {
    if (android && playPackage == false)
      return 'This test APK cannot use Google Play checkout. Use the official XChangeHub build from Google Play when available.';
    if (!enabled || (!android && !kIsWeb))
      return 'Checkout is unavailable in this build.';
    if (android && playPackage == null)
      return 'Checking Google Play compatibility…';
    if (h.data['billingVerified'] == false)
      return 'Verify your email and sign in again to continue.';
    if (!h.loaded || h.data['billingAccount'] is! String)
      return 'Refresh to check your membership.';
    if (!h.plans.any(isPremiumPlan))
      return 'The 30-day plan is unavailable. Refresh to check again.';
    return kIsWeb
        ? 'Web payments are not yet enabled.'
        : 'Google Play payments are not yet enabled.';
  }

  bool get available =>
      enabled &&
      !h.demo &&
      !h.guest &&
      !h.premium &&
      h.error == null &&
      h.data['billingVerified'] == true &&
      h.data['billingAccount'] is String &&
      h.plans.any(isPremiumPlan) &&
      ((android && playPackage == true) || kIsWeb) &&
      h.data['billing']?[kIsWeb ? 'web' : 'play'] == true;
  StreamSubscription<List<PurchaseDetails>>? sub;
  bool busy = false, closed = false;
  String? status;
  void update(String? value, {bool working = false}) {
    status = value;
    busy = working;
    if (!closed) notifyListeners();
  }

  Future<void> listen() async {
    if (sub != null || !android || h.guest || h.demo) return;
    try {
      playPackage =
          (await PackageInfo.fromPlatform()).packageName ==
          'com.xchangehub.xchangehub';
    } catch (_) {
      playPackage = false;
    }
    if (closed) return;
    notifyListeners();
    if (!enabled || playPackage != true || sub != null) return;
    sub = InAppPurchase.instance.purchaseStream.listen((items) async {
      for (final p in items.where((e) => e.productID == product)) {
        switch (p.status) {
          case PurchaseStatus.pending:
            update('Payment pending. Check again before buying.');
            break;
          case PurchaseStatus.error:
            update('Google Play could not process this purchase.');
            break;
          case PurchaseStatus.canceled:
            update('Checkout cancelled.');
            break;
          default:
            await run(() async {
              // The server consumes the one-time product only after committing the receipt.
              await h.request('prepaid', {
                'op': 'play',
                'token': p.verificationData.serverVerificationData,
              });
              await refresh();
            });
        }
      }
    }, onError: (_) => update('Google Play is unavailable.'));
  }

  Future<void> refresh() async {
    await h.load();
    update(
      h.premium
          ? 'Premium active.'
          : 'No active plan confirmed. If charged, check again before buying.',
    );
  }

  Future<void> run(Future<void> Function() action) async {
    update('Checking payment…', working: true);
    try {
      await action();
    } catch (_) {
      update('Could not confirm payment. Check purchases before trying again.');
    } finally {
      if (busy) update(null);
    }
  }

  Future<void> check() async {
    if (busy || closed) return;
    await run(() async {
      if (enabled && kIsWeb && h.data['billing']?['web'] == true)
        await h.request('prepaid', {'op': 'sync'});
      if (enabled && android && playPackage == true)
        await InAppPurchase.instance.restorePurchases();
      await refresh();
    });
  }

  Future<void> buy() async {
    if (!available || busy || closed) return;
    await run(() async {
      final account = h.data['billingAccount'];
      if (kIsWeb) {
        final order = await h.request('prepaid', {'op': 'order'});
        if (closed || !available || account != h.data['billingAccount']) {
          update('Membership changed. Refresh before buying.');
          return;
        }
        if (!await openPayment(order['key'], order['id'])) {
          update('Checkout closed.');
          return;
        }
        await h.request('prepaid', {'op': 'sync'});
        await refresh();
      } else {
        final store = InAppPurchase.instance;
        ProductDetails? plan;
        try {
          if (!await store.isAvailable().timeout(const Duration(seconds: 10))) {
            update(
              'Google Play is unavailable. Sign in to the Play Store and retry.',
            );
            return;
          }
          final result = await store
              .queryProductDetails({product})
              .timeout(const Duration(seconds: 15));
          if (result.error == null && !result.notFoundIDs.contains(product)) {
            plan = verifiedPlan(result.productDetails);
          }
        } catch (_) {
          update(
            'Could not check the Google Play price. No payment was started.',
          );
          return;
        }
        if (closed) return;
        if (plan == null) {
          update(
            'Google Play did not offer the ₹499 plan. Check your Play account and app version. No payment was started.',
          );
          return;
        }
        if (!available || account != h.data['billingAccount']) {
          update('Membership changed. Refresh before buying.');
          return;
        }
        if (!await store.buyConsumable(
          purchaseParam: PurchaseParam(
            productDetails: plan,
            applicationUserName: account,
          ),
          autoConsume: false,
        ))
          throw StateError('Checkout unavailable');
      }
    });
  }

  @override
  void dispose() {
    closed = true;
    sub?.cancel();
    super.dispose();
  }
}
