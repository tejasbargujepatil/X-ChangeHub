import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/skill_battle.dart';

void main() {
  testWidgets('Battle alternates teams, locks answers and resets scores', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: SkillBattle()));
    for (var i = 0; i < 6; i++) {
      final ready = find.text('Ready, Team ${i.isEven ? "Mint" : "Peach"}');
      await t.ensureVisible(ready);
      await t.tap(ready);
      await t.pumpAndSettle();
      final answer = find.byType(OutlinedButton).first;
      await t.ensureVisible(answer);
      await t.tap(answer);
      await t.pumpAndSettle();
      expect(find.byType(OutlinedButton), findsNothing);
      final next = find.text(i == 5 ? 'See results' : 'Next turn');
      await t.ensureVisible(next);
      await t.tap(next);
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Play again'));
    await t.pumpAndSettle();
    expect(find.text('Mint  0    •    0  Peach'), findsOneWidget);
  });
}
