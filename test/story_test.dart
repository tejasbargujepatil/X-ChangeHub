import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/auth/register_screen.dart';
import 'package:xchangehub/screens/growth/membership.dart';
import 'package:xchangehub/services/growth.dart';

class _Member extends Growth {
  _Member() : super(false);
  @override
  bool get demo => false;
}

void main() {
  testWidgets(
    'The signup story builds a profile and keeps edits through navigation',
    (t) async {
      await t.binding.setSurfaceSize(const Size(340, 680));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: RegisterScreen()));
      Future<void> tap(String s) async {
        final f = find.text(s);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.enterText(find.byType(TextField), 'Asha Patil');
      await tap('Start my story');
      await tap('Choose my next step');
      expect(find.textContaining('Pick a skill'), findsOneWidget);
      await tap('Python');
      await tap('Choose my next step');
      await t.enterText(find.byType(TextField), 'Marathi');
      await tap('Preview my profile');
      expect(find.text('asha_patil'), findsOneWidget);
      expect(
        find.text('I’m learning Python. I can help you with Marathi.'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField).first, 'My own words');
      await tap('Looks good');
      expect(find.text('Create Account'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('My own words'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Get Premium opens the plan for a free member', (t) async {
    final h = _Member()..loaded = true;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PlanCard(h))));
    await t.tap(find.text('Get Premium'));
    await t.pumpAndSettle();
    expect(find.text('₹499 / 30 days'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
