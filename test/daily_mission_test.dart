import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/daily_mission.dart';
import 'package:xchangehub/screens/growth/referrals.dart';

void main() {
  test('Activity types count once even out of order', () {
    expect(DailyMission.progress(['visit', 'exchange', 'exchange']), [
      false,
      false,
      true,
    ]);
    expect(DailyMission.progress(['lesson', 'challenge-1', 'challenge-2']), [
      false,
      true,
      false,
    ]);
    expect(DailyMission.progress(['visit', 'referral']), [false, false, false]);
  });
  test('Campus invitation links reject ambiguous and malformed codes', () {
    const code = 'A123456789BC';
    final uri = Uri.parse(inviteUrl(code));
    expect(uri.host, 'app.xchangehub.in');
    expect(inviteCode(uri), code);
    expect(inviteCode(Uri.parse('$uri&invite=$code')), isNull);
    expect(inviteCode(Uri.parse(inviteUrl('oops'))), isNull);
  });
  testWidgets('Xubi suggests only unfinished steps on narrow screens', (
    tester,
  ) async {
    int selected = -1;
    Future<void> render(List<String> done) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 280,
                child: DailyMission(
                  daily: {
                    'date': '2026-12-28',
                    'done': done,
                    'week': [true, true, true, false, true, true, false],
                  },
                  skills: ['Python'],
                  open: (i) => selected = i,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    await render(['exchange']);
    expect(find.textContaining('1 of 3'), findsOneWidget);
    await tester.tap(find.text('Play quiz'));
    expect(selected, 0);
    await render(['quiz']);
    await tester.tap(find.text('Try a challenge'));
    expect(selected, 1);
    await render(['quiz', 'lesson']);
    expect(find.textContaining('Python'), findsOneWidget);
    await tester.tap(find.text('Find a peer'));
    expect(selected, 2);
    await render(['quiz', 'challenge-4', 'exchange']);
    expect(find.text('Three wins today!'), findsOneWidget);
    expect(find.text('Play quiz'), findsNothing);
  });
}
