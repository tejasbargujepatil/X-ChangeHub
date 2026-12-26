import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/dashboard_banner.dart';
import 'package:xchangehub/screens/growth/sponsor.dart';
import 'package:xchangehub/services/growth.dart';

void main() {
  testWidgets('only active confirmed free Home mounts a test banner', (
    t,
  ) async {
    var requests = 0;
    const channel = 'plugins.flutter.io/google_mobile_ads/ump';
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(channel, (data) async {
      requests++;
      return const StandardMethodCodec().encodeErrorEnvelope(
        code: '1',
        message: 'Offline',
      );
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));
    final h = Growth(false)..loaded = true;
    Future<void> render(bool active, bool? premium) async {
      h.data = {'premium': premium};
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SponsorSlot(h, active: active)),
        ),
      );
    }

    expect(DashboardBanner.unit, endsWith('/6300978111'));
    await render(false, false);
    expect(find.byType(DashboardBanner), findsNothing);
    await render(true, null);
    expect(find.byType(DashboardBanner), findsNothing);
    expect(requests, 0);
    await render(true, false);
    await t.pump();
    expect(requests, greaterThan(0));
    expect(find.byType(DashboardBanner), findsOneWidget);
    await render(true, true);
    expect(find.byType(DashboardBanner), findsNothing);
  }, skip: !const bool.fromEnvironment('XCH_ADMOB'));
}
