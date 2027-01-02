import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/screens/growth/interview_voice.dart';
import 'package:xchangehub/screens/growth/interview.dart';

void main() {
  test('prompt echo is removed without losing an overlapping answer', () {
    expect(withoutPromptEcho('Why this team?', 'why this team?'), isEmpty);
    expect(
      withoutPromptEcho('Why this team?', 'this team I like design'),
      'I like design',
    );
    expect(withoutPromptEcho('आप क्या करेंगे?', 'आप क्या करेंगे'), isEmpty);
    expect(
      withoutPromptEcho('Why this team?', 'I chose this team'),
      'I chose this team',
    );
  });
  testWidgets(
    'live mic rejects echo, interrupts pending speech, reviews and pauses',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = t.binding.defaultBinaryMessenger;
      const speaker = MethodChannel('flutter_tts');
      const mic = MethodChannel('plugin.csdcorp.com/speech_to_text');
      final calls = <String>[];
      late Completer<int> playback;
      messenger.setMockMethodCallHandler(speaker, (c) async {
        calls.add(c.method);
        if (c.method == 'speak') return playback.future;
        return 1;
      });
      messenger.setMockMethodCallHandler(mic, (c) async {
        calls.add(c.method);
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(speaker, null);
        messenger.setMockMethodCallHandler(mic, null);
      });
      final answer = TextEditingController();
      addTearDown(answer.dispose);
      var sent = 0;
      for (final pause in [false, true]) {
        calls.clear();
        playback = Completer<int>();
        answer.clear();
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: VoiceTurn(
                  key: ValueKey(pause),
                  handsFree: true,
                  allowOverlap: true,
                  question: 'Explain a decision',
                  answer: answer,
                  busy: false,
                  onType: () {},
                  onSubmit: () => sent++,
                ),
              ),
            ),
          ),
        );
        await t.pump();
        expect(calls.indexOf('listen'), greaterThanOrEqualTo(0));
        expect(calls.indexOf('speak'), greaterThan(calls.indexOf('listen')));
        Future<void> partial(String words, [int kind = 0]) async {
          await messenger.handlePlatformMessage(
            mic.name,
            mic.codec.encodeMethodCall(
              MethodCall(
                'textRecognition',
                '{"alternates":[{"recognizedWords":"$words","confidence":0.97}],"resultType":$kind}',
              ),
            ),
            (_) {},
          );
          await t.pump();
        }

        if (!pause) {
          await partial('Repeat the question', 2);
          playback.complete(0);
          playback = Completer<int>();
          await t.pump(const Duration(milliseconds: 450));
          await t.pump();
          expect(calls.where((e) => e == 'speak').length, 2);
          expect(sent, 0);
        }
        await partial('Explain a decision');
        expect(answer.text, isEmpty);
        expect(calls.last, 'speak');
        await partial('I compared');
        expect(calls.last, 'stop');
        expect(answer.text, 'I compared');
        playback.complete(0);
        await t.pump();
        await messenger.handlePlatformMessage(
          mic.name,
          mic.codec.encodeMethodCall(
            const MethodCall(
              'textRecognition',
              '{"alternates":[{"recognizedWords":"I compared two options","confidence":0.97}],"resultType":2}',
            ),
          ),
          (_) {},
        );
        await t.pump();
        expect(find.text('Sending in 2…'), findsOneWidget);
        if (pause) await t.tap(find.text('Pause hands-free call'));
        for (int i = 0; i < 5; i++) {
          await t.pump(const Duration(seconds: 1));
        }
        expect(sent, 1);
        if (pause) expect(find.text('Resume call'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    },
  );

  testWidgets('voice never submits a transcript without confirmation', (
    t,
  ) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final messenger = t.binding.defaultBinaryMessenger;
    const channel = MethodChannel('flutter_tts');
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final answer = TextEditingController();
    addTearDown(answer.dispose);
    var sent = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VoiceTurn(
              question: 'Describe your work',
              answer: answer,
              busy: false,
              onType: () {},
              onSubmit: () => sent = true,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Describe your work'), findsOneWidget);
    expect(calls, contains('speak'));
    answer.text = 'I tested a change';
    await t.pumpAndSettle();
    expect(sent, false);
    await t.ensureVisible(find.text('Send answer'));
    await t.tap(find.text('Send answer'));
    expect(sent, true);
  });
  testWidgets(
    'report opens targeted coaching and keeps raw feedback when incomplete',
    (t) async {
      var opened = false;
      Future<void> load(String text) => t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: InterviewReport(text, onCoach: () => opened = true),
            ),
          ),
        ),
      );
      await load(
        'WIN|Specific example\nGAP|Missing impact\nFIX|Explain outcome\nDRILL|Try again',
      );
      for (final title in [
        'What went well',
        'What was missing',
        'How to improve',
        'Try this next',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      await t.ensureVisible(find.text('Improve with Xubi'));
      await t.tap(find.text('Improve with Xubi'));
      expect(opened, true);
      await load('Some feedback');
      expect(find.text('Some feedback'), findsOneWidget);
    },
  );
  testWidgets(
    'manual dictation joins consecutive Android segments until stopped',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = t.binding.defaultBinaryMessenger;
      const speaker = MethodChannel('flutter_tts');
      const mic = MethodChannel('plugin.csdcorp.com/speech_to_text');
      messenger.setMockMethodCallHandler(speaker, (c) async => 1);
      messenger.setMockMethodCallHandler(mic, (c) async => true);
      addTearDown(() {
        messenger.setMockMethodCallHandler(speaker, null);
        messenger.setMockMethodCallHandler(mic, null);
      });
      final answer = TextEditingController();
      addTearDown(answer.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: VoiceTurn(
                question: 'What happened?',
                answer: answer,
                onType: () {},
                onSubmit: () => fail('manual submit only'),
                busy: false,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Speak answer'));
      await t.pump();
      for (final words in ['I started', 'then I finished']) {
        await messenger.handlePlatformMessage(
          mic.name,
          mic.codec.encodeMethodCall(
            MethodCall(
              'textRecognition',
              '{"alternates":[{"recognizedWords":"$words","confidence":0.99}],"resultType":2}',
            ),
          ),
          (_) {},
        );
        await t.pump();
        if (words == 'I started')
          await t.pump(const Duration(milliseconds: 400));
      }
      expect(answer.text, 'I started then I finished');
      await t.ensureVisible(find.text('Finish answer'));
      await t.tap(find.text('Finish answer'));
      await t.pump();
      expect(find.text('Finish answer'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    },
  );
  testWidgets(
    'speaker mode reads the whole question before mic and reopens on silence',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = t.binding.defaultBinaryMessenger;
      const speaker = MethodChannel('flutter_tts'),
          mic = MethodChannel('plugin.csdcorp.com/speech_to_text');
      final speech = Completer<int>();
      var listens = 0;
      final utterances = <String>[];
      String? voice;
      messenger.setMockMethodCallHandler(speaker, (c) async {
        if (c.method == 'getVoices')
          return [
            for (final v in ['online', 'normal', 'high'])
              {
                'name': v,
                'locale': 'en-US',
                'quality': v == 'online' ? 'very high' : v,
                'network_required': v == 'online' ? '1' : '0',
              },
          ];
        if (c.method == 'setVoice') voice = c.arguments['name'];
        if (c.method == 'speak') {
          utterances.add(c.arguments.toString());
          return speech.future;
        }
        return 1;
      });
      messenger.setMockMethodCallHandler(mic, (c) async {
        if (c.method == 'listen') listens++;
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(speaker, null);
        messenger.setMockMethodCallHandler(mic, null);
      });
      final answer = TextEditingController();
      addTearDown(answer.dispose);
      const question = 'Good example. What did you learn?';
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: VoiceTurn(
                question: question,
                answer: answer,
                busy: false,
                handsFree: true,
                onType: () {},
                onSubmit: () => fail('no answer'),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      expect(voice, 'high');
      expect(utterances.single, contains(question));
      expect(listens, 0);
      speech.complete(1);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(listens, 1);
      await messenger.handlePlatformMessage(
        mic.name,
        mic.codec.encodeMethodCall(
          const MethodCall(
            'notifyError',
            '{"errorMsg":"error_speech_timeout","permanent":false}',
          ),
        ),
        (_) {},
      );
      await t.pump(const Duration(milliseconds: 600));
      expect(listens, 2);
      Future<void> say(String words) async {
        await messenger.handlePlatformMessage(
          mic.name,
          mic.codec.encodeMethodCall(
            MethodCall(
              'textRecognition',
              '{"alternates":[{"recognizedWords":"$words","confidence":0.99}],"resultType":2}',
            ),
          ),
          (_) {},
        );
        await t.pump();
      }

      await say('I picked SQL because');
      await t.pump(const Duration(milliseconds: 500));
      expect(listens, 3);
      await say('we needed transactions');
      expect(answer.text, 'I picked SQL because we needed transactions');
      await t.ensureVisible(find.text('Keep talking'));
      await t.tap(find.text('Keep talking'));
      await t.pump();
      expect(listens, 4);
      await say('start over');
      await t.pump(const Duration(milliseconds: 500));
      expect(answer.text, isEmpty);
      expect(listens, 5);
      await t.tap(find.text('Pause hands-free call'));
      await t.pump(const Duration(seconds: 2));
      expect(listens, 5);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    },
  );
}
