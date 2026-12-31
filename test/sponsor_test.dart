import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/sponsor.dart';
import 'package:xchangehub/services/growth.dart';

class _Member extends Growth {
  _Member() : super(false);
  @override
  bool get demo => false;
}

void main() {
  testWidgets('one dismissible placement only for confirmed free accounts', (
    t,
  ) async {
    final h = _Member();
    Future<void> render() =>
        t.pumpWidget(MaterialApp(home: Scaffold(body: SponsorSlot(h))));
    await render();
    expect(find.byTooltip('Dismiss ad'), findsNothing);
    h.loaded = true;
    h.data = {'premium': true};
    await render();
    expect(find.byTooltip('Dismiss ad'), findsNothing);
    h.data = {'premium': false};
    await render();
    expect(find.text('Ad · XChangeHub'), findsOneWidget);
    h.data['sponsor'] = {
      'brand': 'Partner',
      'url': 'https://example.org',
      'headline': 'Workshop',
    };
    await render();
    expect(find.text('Sponsored · Partner'), findsOneWidget);
    await t.tap(find.byTooltip('Dismiss ad'));
    await t.pumpAndSettle();
    expect(find.text('Workshop'), findsNothing);
  });
}
