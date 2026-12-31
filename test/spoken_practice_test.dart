import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/screens/growth/practice.dart';
import 'package:xchangehub/services/growth.dart';

class Tutor extends Growth {
  Tutor() : super(false);
  @override
  String get owner => 'ada';
  final asks = <String>[];
  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    expect(endpoint, 'mentor');
    expect(body['consent'], true);
    asks.add(body['text']);
    return {
      'history': [
        {
          'ask': asks.last,
          'answer': 'Good use of a loop. How would you check for ties?',
        },
      ],
    };
  }
}

void main() {
  testWidgets(
    'no keyboard needed to hear a question, answer, hear Xubi, and save',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = t.binding.defaultBinaryMessenger;
      const speaker = MethodChannel('flutter_tts'),
          mic = MethodChannel('plugin.csdcorp.com/speech_to_text');
      final spoken = <String>[];
      messenger.setMockMethodCallHandler(speaker, (call) async {
        if (call.method == 'speak') spoken.add(call.arguments.toString());
        return 1;
      });
      messenger.setMockMethodCallHandler(mic, (call) async => true);
      addTearDown(() {
        messenger.setMockMethodCallHandler(speaker, null);
        messenger.setMockMethodCallHandler(mic, null);
      });
      final h = Tutor();
      await t.pumpWidget(MaterialApp(home: Practice('ada', hub: h)));
      await t.pumpAndSettle();
      await t.tap(find.text('Python'));
      await t.pumpAndSettle();
      expect(spoken.join(), contains('count votes'));
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.byTooltip('Speak answer'));
      await t.pump();
      await messenger.handlePlatformMessage(
        mic.name,
        mic.codec.encodeMethodCall(
          const MethodCall(
            'textRecognition',
            '{"alternates":[{"recognizedWords":"I loop over votes","confidence":0.98}],"resultType":2}',
          ),
        ),
        (_) {},
      );
      await t.pump();
      Future<void> tap(String s) async {
        await t.ensureVisible(find.text(s));
        await t.pumpAndSettle();
        await t.tap(find.text(s));
        await t.pumpAndSettle();
      }

      await tap('Finish answer');
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(h.asks, isEmpty);
      await tap('Ask Xubi');
      await t.pump(const Duration(milliseconds: 400));
      expect(h.asks.single, contains('I loop over votes'));
      expect(spoken.join(), contains('check for ties'));
      await tap('Save answer');
      expect(find.textContaining('1 of 3'), findsOneWidget);
      expect(h.asks.length, 1);
    },
  );
  testWidgets(
    'old job prep progress opens separately and local save skips AI',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'placement.v1.ada': ['Developer', 'Built a calculator'],
      });
      final h = Tutor();
      await t.pumpWidget(MaterialApp(home: Practice('ada', hub: h)));
      await t.pumpAndSettle();
      await t.tap(find.text('Job prep'));
      await t.pumpAndSettle();
      expect(find.text('Built a calculator'), findsNothing);
      await t.tap(find.text('Continue with text'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Test zero');
      await t.ensureVisible(find.text('Save without AI'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save without AI'));
      await t.pumpAndSettle();
      expect(h.asks, isEmpty);
      expect(
        (await SharedPreferences.getInstance()).getStringList(
          'placement.v1.ada',
        ),
        ['Developer', 'Built a calculator', 'Test zero'],
      );
    },
  );
}
