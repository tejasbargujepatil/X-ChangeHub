import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/referrals.dart';
import 'package:xchangehub/services/growth.dart';

class ReferralAccount extends Growth {
  ReferralAccount() : super(false);
  int refreshes = 0;
  @override
  Future<void> load() async {
    refreshes++;
  }

  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    expect(endpoint, 'invite');
    final claimed = body['code'] == 'ABCDEF123456';
    return {
      'code': '123456ABCDEF',
      'count': 0,
      'eligible': !claimed,
      'claimed': claimed,
    };
  }
}

void main() {
  testWidgets('a confirmed referral refreshes points and hides redemption', (
    t,
  ) async {
    final account = ReferralAccount();
    await t.pumpWidget(MaterialApp(home: Referrals(account)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'abcdef123456');
    await t.ensureVisible(find.text('Claim points'));
    await t.tap(find.text('Claim points'));
    await t.pumpAndSettle();
    expect(account.refreshes, 1);
    expect(find.text('You both earned 25 points!'), findsOneWidget);
    expect(find.text('Claim points'), findsNothing);
  });
}
