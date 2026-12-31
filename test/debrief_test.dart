import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/debrief.dart';
import 'package:xchangehub/services/growth.dart';

class Coach extends Growth {
  Coach() : super(false);
  final prompts = <String>[];
  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    expect(endpoint, 'mentor');
    expect(body['consent'], true);
    prompts.add(body['text']);
    return {
      'history': [
        {'ask': body['text'], 'answer': 'Feedback ${prompts.length}'},
      ],
    };
  }
}

void main() {
  testWidgets(
    'narrow report shows scores and previous attempt without overflow',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 650));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SkillRadar([1, 2, 3, 4, 5], [1, 1, 2, 4, 4]),
            ),
          ),
        ),
      );
      expect(find.text('Impact'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test('radar only accepts complete scores in range', () {
    expect(ratings('WIN|Good\nSKILLS|1,2,3,4,5'), [1, 2, 3, 4, 5]);
    expect(ratings('SKILLS|0,1,2,3,4'), isNull);
    expect(ratings('GAP|Practice'), isNull);
  });
  testWidgets('Xubi begins with report and accepts a retry', (t) async {
    final h = Coach();
    await t.pumpWidget(
      MaterialApp(home: DebriefCoach(h, 'GAP|Tradeoffs', 'Engineer')),
    );
    await t.pumpAndSettle();
    expect(h.prompts.first, contains('Tradeoffs'));
    expect(find.text('Feedback 1'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'I chose speed');
    await t.tap(find.text('Check my answer'));
    await t.pumpAndSettle();
    expect(h.prompts.last, contains('I chose speed'));
    expect(find.text('Feedback 2'), findsOneWidget);
  });
}
