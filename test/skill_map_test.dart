import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/screens/growth/skill_map.dart';

void main() {
  test('custom goals reuse the personal weekly plan', () {
    expect(
      nodesFor('Writer', [
        {'project': 'Publish a story'},
      ]).last.$2,
      'Publish a story',
    );
  });
  testWidgets(
    'topic help carries context and completion survives reopening per learner',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      String prompt = '';
      Future<void> load(String user) async {
        await t.pumpWidget(
          MaterialApp(
            home: SkillMap(
              key: ValueKey(user),
              owner: user,
              goal: 'DevOps engineer',
              weeks: const [],
              ask: (p) => prompt = p,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> tap(String text) async {
        await t.ensureVisible(find.text(text).last);
        await t.tap(find.text(text).last);
        await t.pumpAndSettle();
      }

      await load('a');
      await tap('Containers');
      await tap('Hint');
      expect(prompt, contains('DevOps engineer'));
      expect(prompt, contains('Containers'));
      await tap('Containers');
      await tap('I completed this exercise');
      await load('b');
      expect(find.textContaining('0 of 4'), findsOneWidget);
      await load('a');
      expect(find.textContaining('1 of 4'), findsOneWidget);
    },
  );
}
