import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/campus.dart';

void main() {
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
