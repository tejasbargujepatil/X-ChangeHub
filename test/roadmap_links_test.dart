import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/screens/growth/skill_map.dart';
import 'package:xchangehub/screens/exchange/find_matches_screen.dart';
import 'roadmap_sync_test.dart' show Cloud;

void main() {
  testWidgets(
    'container topic opens matching peers, mentorship and technical interview',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final h = Cloud();
      await t.pumpWidget(
        MaterialApp(
          home: SkillMap(
            h: h,
            owner: 'a',
            goal: 'DevOps engineer',
            weeks: const [],
            ask: (_) {},
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String title) async {
        final item = find.text(title).last;
        await t.ensureVisible(item);
        await t.pumpAndSettle();
        await t.tap(item);
        await t.pumpAndSettle();
      }

      await tap('Containers');
      await tap('Find a peer');
      expect(
        t
            .widget<FindMatchesScreen>(find.byType(FindMatchesScreen))
            .initialSkill,
        'Docker',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap('Containers');
      await tap('Mentor sessions');
      expect(find.text('Mentors · Containers'), findsOneWidget);
      Navigator.pop(t.element(find.text('Mentors · Containers')));
      await t.pumpAndSettle();
      await tap('Containers');
      await tap('Mock interview');
      expect(find.text('DevOps engineer'), findsOneWidget);
      expect(
        t
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Technical'))
            .selected,
        true,
      );
    },
  );
}
