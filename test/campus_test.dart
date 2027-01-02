import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/campus.dart';

void main() {
  testWidgets(
    'team relay uses shared days, tied ranks and refreshes after practice',
    (t) async {
      var calls = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Campus((args) async {
            calls++;
            return {
              'mine': 'South',
              'days': 2,
              'leaders': [
                {'title': 'North', 'score': 9},
                {'title': 'South', 'score': 9},
              ],
            };
          }, practice: (_) => const Scaffold(appBar: null, body: BackButton())),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Rank 1  ·  9 / 10 team days'), findsOneWidget);
      final action = find.text('Take a team challenge');
      await t.ensureVisible(action);
      await t.tap(action);
      await t.pumpAndSettle();
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(calls, 2);
    },
  );
  testWidgets('Campus requires a valid invitation and confirms leaving', (
    t,
  ) async {
    final ops = <String>[];
    await t.pumpWidget(
      MaterialApp(
        home: Campus((args) async {
          ops.add(args['op']);
          if (args['op'] == 'join') expect(args['code'], 'ABCD12345678');
          return {
            'mine': args['op'] == 'join' ? 'Test campus' : null,
            'days': 1,
            'leaders': [],
          };
        }),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Join campus'));
    await t.pumpAndSettle();
    expect(ops, ['board']);
    await t.enterText(find.byType(TextField), 'abcd12345678');
    await t.tap(find.text('Join campus'));
    await t.pumpAndSettle();
    expect(find.text('Test campus'), findsOneWidget);
    await t.tap(find.text('Leave campus'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stay'));
    await t.pumpAndSettle();
    expect(ops, ['board', 'join']);
    await t.tap(find.text('Leave campus'));
    await t.pumpAndSettle();
    await t.tap(find.text('Leave'));
    await t.pumpAndSettle();
    expect(ops, ['board', 'join', 'leave']);
  });
}
