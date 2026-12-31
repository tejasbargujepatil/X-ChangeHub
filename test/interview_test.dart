import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/services/growth.dart';
import 'package:xchangehub/screens/growth/interview.dart';

class MockHub extends Growth {
  MockHub() : super(false);
  bool failNext = false;
  bool unverified = true;
  @override
  Future<bool> checkInterviewEmail({required bool send}) async {
    unverified = false;
    return true;
  }

  final turns = <Data>[];
  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    expect(endpoint, 'interview');
    if (unverified) throw VerificationNeeded();
    if (failNext) {
      failNext = false;
      return {};
    }
    turns.add(body);
    return {
      'text': 'Question ${turns.length}',
      'left': 1000 - turns.length * 200,
    };
  }
}

void main() {
  test('resume text is editable and unsupported content is rejected', () {
    PlatformFile file(String name) => PlatformFile(
      name: name,
      size: 6,
      bytes: Uint8List.fromList(utf8.encode(' Skills ')),
    );
    expect(resumeText(file('cv.txt')), 'Skills');
    expect(() => resumeText(file('cv.docx')), throwsA(anything));
  });
  testWidgets('candidate consents before four answers and final review', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = MockHub();
    await tester.pumpWidget(MaterialApp(home: Interview(h)));
    await tester.tap(find.text('Type'));
    await tester.pumpAndSettle();
    for (int i = 0; i < 5; i++) {
      await tester.enterText(find.byType(TextField).at(i), 'field $i');
    }
    await tester.tap(find.text('Technical'));
    await tester.tap(find.text('Start mock'));
    await tester.pumpAndSettle();
    expect(h.turns, isEmpty);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start mock'));
    await tester.pumpAndSettle();
    expect(h.turns, isEmpty);
    await tester.tap(find.text('Refresh verification'));
    await tester.pumpAndSettle();
    expect(h.turns, isEmpty);
    await tester.tap(find.text('Start mock'));
    await tester.pumpAndSettle();
    expect(h.turns.single['round'], 'Technical');
    expect(h.turns.single['resume'], 'field 4');
    for (int i = 0; i < 4; i++) {
      await tester.enterText(find.byType(TextField), 'My answer');
      if (i == 3) {
        h.failNext = true;
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(find.text('My answer'), findsOneWidget);
        expect(
          find.text('No question or feedback received. Retry this turn.'),
          findsOneWidget,
        );
      }
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }
    expect(h.turns.length, 5);
    expect(find.text('Your debrief'), findsOneWidget);
    await tester.tap(find.text('Retry with this feedback'));
    await tester.pumpAndSettle();
    expect(find.text('Focus for this mock'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, false);
    expect(h.turns.length, 5);
  });
}
