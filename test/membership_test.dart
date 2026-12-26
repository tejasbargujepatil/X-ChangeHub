import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/learn.dart';
import 'package:xchangehub/screens/growth/membership.dart';
import 'package:xchangehub/services/growth.dart';

class Member extends Growth {
  Member() : super(false);
  @override
  bool get demo => false;
  String uid = 'first';
  @override
  String get owner => uid;
  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    if (uid != 'first') throw HubError('offline');
    return {
      'premium': true,
      'uid': uid,
      'expires': DateTime.now()
          .add(const Duration(days: 30))
          .millisecondsSinceEpoch,
    };
  }
}

void main() {
  test(
    'local app ID cannot offer Play purchases even with server sales enabled',
    () {
      final h = Member()
        ..loaded = true
        ..data = {
          'billingVerified': true,
          'billingAccount': 'member',
          'billing': {'play': true},
        }
        ..plans = [
          {'id': 'premium', 'days': 30, 'amount': 29900},
        ];
      h.billing.playPackage = false;
      expect(h.billing.available, isFalse);
      expect(h.billing.unavailableReason, contains('test APK'));
      h.billing.playPackage = true;
      if (const bool.fromEnvironment('XCH_PREPAID') && !testRelease)
        expect(h.billing.available, isTrue);
      h.data['billing']['play'] = false;
      expect(h.billing.available, isFalse);
      h.dispose();
    },
  );

  test('account changes clear access even if refresh fails', () async {
    final h = Member();
    await h.load();
    expect(h.premium, isTrue);
    h.uid = 'second';
    await h.load();
    expect(h.premium, isFalse);
    expect(h.data, isEmpty);
    h.dispose();
  });
  testWidgets(
    'a free learner can compare a locked benefit without starting checkout',
    (t) async {
      await t.binding.setSurfaceSize(const Size(340, 690));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final h = Member()..loaded = true;
      await t.pumpWidget(MaterialApp(home: Learn(h)));
      expect(find.text('Free plan · Upgrade'), findsOneWidget);
      final locked = find.text('Premium · Career Studio');
      await t.ensureVisible(locked);
      await t.pumpAndSettle();
      await t.tap(locked);
      await t.pumpAndSettle();
      expect(find.text('₹299 / 30 days'), findsOneWidget);
      expect(find.text(h.billing.unavailableReason), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('active member sees expiry instead of a second checkout', (
    t,
  ) async {
    final h = Member();
    await h.load();
    await t.pumpWidget(MaterialApp(home: Membership(h)));
    expect(find.textContaining('Expires '), findsOneWidget);
    expect(find.textContaining('Buy Premium'), findsNothing);
    h.dispose();
  });
}
