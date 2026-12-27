import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/screens/growth/practice.dart';

void main() {
  testWidgets(
    'Placement sprint keeps five steps separate from quick practice',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      Future<void> open(bool placement) async {
        await t.pumpWidget(
          MaterialApp(
            home: Practice(
              'member',
              placement: placement,
              key: ValueKey(placement),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await open(true);
      await t.enterText(find.byType(TextField).first, 'Cloud engineer');
      for (var i = 0; i < 5; i++) {
        await t.enterText(
          find.byType(TextField).last,
          'Evidence for my application step $i',
        );
        final next = find.text(
          i == 4 ? 'Finish and review' : 'Save and continue',
        );
        await t.ensureVisible(next);
        await t.pumpAndSettle();
        await t.tap(next);
        await t.pumpAndSettle();
      }
      expect(find.text('Practice complete'), findsOneWidget);
      await open(false);
      expect(find.text('Explain it simply'), findsOneWidget);
      await open(true);
      expect(find.text('Practice complete'), findsOneWidget);
    },
  );
  testWidgets('partner rounds resume privately and require a reflection', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    Future<void> open(String uid) async {
      await t.pumpWidget(
        MaterialApp(
          home: Practice(
            uid,
            key: ValueKey(uid),
            exchange: 'exchange',
            skill: 'Dart',
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await open('learner');
    await t.tap(find.text('Show hint'));
    await t.pumpAndSettle();
    expect(find.text('Start with an everyday comparison.'), findsOneWidget);
    await t.tap(find.text('Hide hint'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save and continue'));
    await t.pumpAndSettle();
    expect(find.textContaining('at least 10'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'An example using a Dart list');
    await t.tap(find.text('Save and continue'));
    await t.pumpAndSettle();
    expect(find.text('Swap roles'), findsOneWidget);
    await open('peer');
    expect(find.text('Teach your partner'), findsOneWidget);
    await open('learner');
    expect(find.text('Swap roles'), findsOneWidget);
  });
}
