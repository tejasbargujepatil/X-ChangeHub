import "../../core/design_system/light.dart";
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

// Speech recognition can transcribe the device's own loudspeaker. Remove
// contiguous prompt fragments only during playback and its acoustic tail.
String withoutPromptEcho(String prompt, String heard) {
  final words = RegExp(r"[\p{L}\p{M}\p{N}]+", unicode: true);
  final q = words.allMatches(prompt.toLowerCase()).map((m) => m[0]!).toList();
  final input = words.allMatches(heard).toList();
  if (input.isEmpty) return '';
  int longest = 0;
  for (int i = 0; i < q.length; i++) {
    int j = 0;
    while (i + j < q.length &&
        j < input.length &&
        q[i + j] == input[j][0]!.toLowerCase()) {
      j++;
    }
    if (j > longest) longest = j;
  }
  if (longest == input.length) return '';
  return longest >= 2
      ? heard.substring(input[longest].start).trim()
      : heard.trim();
}

class VoiceTurn extends StatefulWidget {
  const VoiceTurn({
    super.key,
    required this.question,
    required this.answer,
    required this.onType,
    required this.onSubmit,
    required this.busy,
    this.handsFree = false,
    this.playbackOnly = false,
    this.submitLabel = 'Send answer',
    this.onLocalSave,
  });
  final String question;
  final TextEditingController answer;
  final VoidCallback onType, onSubmit;
  final bool busy, handsFree, playbackOnly;
  final String submitLabel;
  final VoidCallback? onLocalSave;

  @override
  State<VoiceTurn> createState() => _VoiceTurnState();
}

class _VoiceTurnState extends State<VoiceTurn>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final tts = FlutterTts();
  final speech = SpeechToText();
  bool speaking = false, listening = false, foreground = true;
  int generation = 0, playback = 0;
  bool interrupted = false, paused = false;
  int restarts = 0;
  bool dictating = false, finalizing = false;
  Timer? restart;
  DateTime? until;
  int emptySegments = 0;
  void endDictation() {
    dictating = false;
    restart?.cancel();
  }

  void continueDictation() {
    if (!dictating || !canTalk) return;
    if (DateTime.now().isAfter(until!) ||
        emptySegments >= 4 ||
        widget.answer.text.length >= 1500) {
      setState(() {
        endDictation();
        hint = 'Recording paused. Review your answer or tap the mic.';
      });
      return;
    }
    final id = generation;
    restart?.cancel();
    restart = Timer(const Duration(milliseconds: 300), () {
      if (id == generation && canTalk && dictating && !listening)
        record(resuming: true);
    });
  }

  Future<void> tuneVoice() async {
    try {
      final voices = await tts.getVoices.timeout(const Duration(seconds: 2));
      if (!mounted || !speaking) return;
      if (voices is List) {
        final locale = Localizations.localeOf(context).toLanguageTag();
        final language = RegExp(r'[ऀ-ॿ]').hasMatch(widget.question)
            ? (locale.startsWith('mr') ? 'mr' : 'hi')
            : 'en';
        final available = voices
            .whereType<Map>()
            .where(
              (v) =>
                  v['locale'].toString().startsWith(language) &&
                  v['name'] is String &&
                  v['network_required'].toString() != 'true' &&
                  !v['name'].toString().contains('network'),
            )
            .toList();
        int rank(Map v) =>
            (v['locale'] == locale ? 1000 : 0) +
            (int.tryParse(v['quality'].toString()) ?? 0);
        available.sort((a, b) => rank(b).compareTo(rank(a)));
        if (available.isNotEmpty) {
          final v = available.first;
          await tts.setVoice({'name': v['name'], 'locale': v['locale']});
        }
      }
      await tts.setSpeechRate(.48);
    } catch (_) {
      /* Use the device default when voice metadata is unavailable. */
    }
  }

  void interrupt() {
    if (!speaking) return;
    playback++;
    speaking = false;
    interrupted = true;
    tts.stop().catchError((_) => 0);
    if (mounted) setState(() {});
  }

  String hint = '';
  Timer? timer;
  int countdown = 0;
  bool get canTalk =>
      mounted &&
      foreground &&
      !paused &&
      !widget.busy &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  void pauseCall() {
    stop();
    setState(() {
      paused = true;
      hint = 'Paused · Your draft is here.';
    });
  }

  void resumeCall() {
    setState(() {
      paused = false;
      hint = '';
    });
    if (widget.answer.text.isEmpty) {
      play();
    } else {
      record();
    }
  }

  void review(String transcript) {
    if (!canTalk || !widget.handsFree || transcript.trim().isEmpty) return;
    final id = generation;
    setState(() => countdown = 2);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || generation != id) {
        t.cancel();
        return;
      }
      if (!canTalk || !widget.handsFree || widget.answer.text != transcript) {
        t.cancel();
        setState(() => countdown = 0);
        return;
      }
      setState(() => countdown--);
      if (countdown == 0) {
        t.cancel();
        widget.onSubmit();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (canTalk) play();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground && state != AppLifecycleState.inactive) {
      if (widget.handsFree) paused = true;
      stop();
      if (mounted) setState(() {});
    }
  }

  void stop() {
    finalizing = false;
    endDictation();
    playback++;
    generation++;
    timer?.cancel();
    countdown = 0;
    speaking = false;
    listening = false;
    tts.stop().catchError((_) => 0);
    if (speech.isAvailable) {
      speech.errorListener = null;
      speech.statusListener = null;
      unawaited(speech.cancel().catchError((_) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }

  Future<void> play() async {
    if (!canTalk || listening || speaking) return;
    final id = ++playback;
    final live = widget.handsFree && widget.answer.text.isEmpty;
    setState(() {
      interrupted = false;
      restarts = 0;
      speaking = true;
      hint = '';
    });
    try {
      await tts.awaitSpeakCompletion(true).timeout(const Duration(seconds: 6));
      if (!canTalk || playback != id) return;
      await tuneVoice().timeout(const Duration(seconds: 3), onTimeout: () {});
      if (!canTalk || playback != id) return;
      // Arm recognition before output so the first syllables aren't lost.
      if (live) await record(overlap: true);
      if (!canTalk || playback != id) return;
      final phrases = widget.question
          .replaceAll(RegExp(r'[*#_]'), '')
          .split(RegExp(r'(?<=[.!?।])\s+'));
      for (final phrase in phrases) {
        if (!canTalk || playback != id) return;
        if (phrase.trim().isEmpty) continue;
        await tts
            .setPitch(phrase.trim().endsWith('?') ? 1.03 : .99)
            .timeout(const Duration(seconds: 2), onTimeout: () => 0)
            .catchError((_) => 0);
        if (!canTalk || playback != id) return;
        final result = await tts
            .speak(phrase.trim())
            .timeout(const Duration(seconds: 60));
        if (result != 1) throw StateError('speaker');
        if (phrase != phrases.last)
          await Future<void>.delayed(const Duration(milliseconds: 260));
      }
    } catch (_) {
      if (mounted && playback == id) {
        tts.stop().catchError((_) => 0);
        hint = 'Audio unavailable. Read the question below.';
      }
    } finally {
      if (mounted && playback == id) {
        setState(() => speaking = false);
        // Some Android recognizers end on silence before playback finishes.
        if (live &&
            !listening &&
            hint.isEmpty &&
            canTalk &&
            widget.answer.text.isEmpty) {
          unawaited(record());
        }
      }
    }
  }

  void finish([String message = '']) {
    if (!mounted || !listening) return;
    timer?.cancel();
    setState(() {
      listening = false;
      finalizing = false;
      hint = message;
      generation++;
    });
  }

  void silence() {
    finish();
    if (dictating) {
      emptySegments++;
      continueDictation();
      return;
    }
    if (!speaking ||
        !widget.handsFree ||
        restarts >= 3 ||
        widget.answer.text.isNotEmpty)
      return;
    final id = playback;
    final turn = generation;
    restarts++;
    timer = Timer(const Duration(milliseconds: 350), () {
      if (mounted &&
          playback == id &&
          generation == turn &&
          speaking &&
          !listening &&
          canTalk)
        record(overlap: true);
    });
  }

  Future<void> record({bool overlap = false, bool resuming = false}) async {
    if (!canTalk) return;
    if (dictating && !resuming) {
      setState(endDictation);
      if (!listening) return;
    }
    if (listening) {
      if (finalizing) return;
      setState(() => finalizing = true);
      final stopping = generation;
      try {
        await speech.stop().timeout(const Duration(seconds: 4));
      } catch (_) {
        if (mounted && generation == stopping)
          finish('Check your transcript before continuing.');
      }
      if (!mounted || generation != stopping) return;
      timer?.cancel();
      if (mounted && listening)
        timer = Timer(const Duration(seconds: 2), () => finish());
      return;
    }
    final id = ++generation;
    final prefix = widget.answer.text.trim();
    if (!widget.handsFree && !resuming) {
      dictating = true;
      emptySegments = 0;
      until = DateTime.now().add(const Duration(minutes: 3));
    }
    setState(() {
      listening = true;
      hint = '';
    });
    try {
      final ok = await speech.initialize().timeout(const Duration(seconds: 30));
      if (!mounted || id != generation) return;
      if (!foreground) {
        endDictation();
        finish('Tap the mic again when ready.');
        return;
      }
      if (!ok) throw StateError('microphone');
      speech.errorListener = (error) {
        if (generation != id) return;
        if (dictating &&
            [
              'error_no_match',
              'error_speech_timeout',
            ].contains(error.errorMsg)) {
          silence();
          return;
        }
        endDictation();
        if (speaking && overlap && !error.permanent) {
          silence();
        } else {
          finish('Tap the mic to retry or type your answer.');
        }
      };
      speech.statusListener = (s) {
        if (generation == id && s == 'done') silence();
      };
      timer?.cancel();
      timer = Timer(const Duration(seconds: 95), () {
        if (mounted && generation == id && listening) {
          stop();
          setState(
            () => hint = 'Recording stopped. Check your answer or try again.',
          );
        }
      });
      await speech.listen(
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(seconds: 90),
          pauseFor: const Duration(seconds: 5),
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (r) {
          if (!mounted || id != generation || !listening) return;
          if (!canTalk) {
            stop();
            return;
          }
          final words = overlap
              ? withoutPromptEcho(widget.question, r.recognizedWords)
              : r.recognizedWords.trim();
          if (words.isEmpty) {
            if (r.finalResult) silence();
            return;
          }
          if (speaking) interrupt();
          if (widget.handsFree && r.finalResult) {
            final command = words
                .toLowerCase()
                .replaceAll(RegExp(r'[^a-z ]'), '')
                .trim();
            if (const {
              'pause',
              'pause call',
              'pause interview',
              'hold on',
              'stop listening',
            }.contains(command)) {
              widget.answer.text = prefix;
              pauseCall();
              return;
            }
            if (const {
              'repeat',
              'repeat please',
              'repeat the question',
              'please repeat',
              'can you repeat that',
              'say that again',
            }.contains(command)) {
              widget.answer.text = prefix;
              finish();
              final turn = generation;
              timer = Timer(const Duration(milliseconds: 400), () {
                if (mounted &&
                    generation == turn &&
                    canTalk &&
                    widget.handsFree)
                  play();
              });
              return;
            }
          }
          final value = [prefix, words].where((e) => e.isNotEmpty).join(' ');
          widget.answer.text = String.fromCharCodes(value.runes.take(1500));
          if (r.finalResult) {
            final complete =
                value == widget.answer.text &&
                r.recognizedWords.trim().isNotEmpty;
            finish(complete ? '' : 'Check the transcript before sending.');
            if (dictating) {
              emptySegments = 0;
              continueDictation();
            } else if (complete)
              review(value);
          }
        },
      );
    } catch (_) {
      if (mounted && id == generation) {
        endDictation();
        finish('Allow microphone and speech access or use typing.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final active = speaking || listening || dictating || countdown > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CallGlass(
          speaking: speaking,
          listening: listening,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: listening
                      ? const Color(0xff90efd3)
                      : const Color(0xffccc2ff),
                  child: Icon(
                    listening
                        ? Icons.mic
                        : speaking
                        ? Icons.graphic_eq
                        : Icons.headset_mic,
                    size: 36,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  countdown > 0
                      ? 'Sending in $countdown…'
                      : finalizing
                      ? 'Finishing transcript…'
                      : widget.busy
                      ? 'Reviewing your answer…'
                      : speaking
                      ? listening
                            ? 'Interrupt anytime'
                            : 'Xubi is speaking'
                      : listening || dictating
                      ? interrupted
                            ? 'Go ahead…'
                            : 'Listening…'
                      : paused
                      ? 'Paused'
                      : widget.playbackOnly
                      ? 'Feedback'
                      : 'Your turn',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    IconButton.filledTonal(
                      tooltip: speaking ? 'Stop playback' : 'Repeat question',
                      onPressed:
                          paused ||
                              countdown > 0 ||
                              ((listening || dictating) && !speaking) ||
                              widget.busy
                          ? null
                          : () {
                              if (speaking) {
                                interrupt();
                              } else {
                                play();
                              }
                            },
                      icon: Icon(speaking ? Icons.stop : Icons.replay),
                    ),
                    if (!widget.playbackOnly)
                      IconButton.filledTonal(
                        tooltip: listening || dictating
                            ? 'Finish speaking'
                            : 'Speak answer',
                        onPressed:
                            paused || countdown > 0 || speaking || widget.busy
                            ? null
                            : record,
                        icon: Icon(
                          listening || dictating
                              ? Icons.stop_circle
                              : Icons.mic,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (widget.handsFree)
          OutlinedButton.icon(
            onPressed: widget.busy
                ? null
                : paused
                ? resumeCall
                : pauseCall,
            icon: Icon(
              paused ? Icons.play_circle_outline : Icons.pause_circle_outline,
            ),
            label: Text(paused ? 'Resume call' : 'Pause hands-free call'),
          ),
        if (widget.handsFree && hint.isEmpty)
          ExpansionTile(
            title: const Text('Question transcript'),
            children: [SelectableText(widget.question)],
          )
        else
          SelectableText(
            widget.question,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (dictating)
          FilledButton.icon(
            onPressed: record,
            icon: const Icon(Icons.stop_circle),
            label: const Text('Finish answer'),
          ),
        if (hint.isNotEmpty) Text(hint),
        if (!widget.playbackOnly)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.answer,
            builder: (c, v, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    v.text.isEmpty
                        ? paused
                              ? 'Mic off'
                              : listening && widget.handsFree
                              ? 'Mic on · Say “repeat” or “pause”'
                              : listening || dictating
                              ? 'Mic on'
                              : 'Tap the mic to answer.'
                        : v.text,
                  ),
                ),
                if (!widget.handsFree || v.text.isNotEmpty && countdown == 0)
                  FilledButton.icon(
                    onPressed: active || widget.busy || v.text.trim().isEmpty
                        ? null
                        : widget.onSubmit,
                    icon: const Icon(Icons.send),
                    label: Text(widget.submitLabel),
                  ),
                if (widget.onLocalSave != null && v.text.trim().isNotEmpty)
                  OutlinedButton(
                    onPressed: active || widget.busy
                        ? null
                        : widget.onLocalSave,
                    child: const Text('Save without AI'),
                  ),
                TextButton(
                  onPressed: widget.busy
                      ? null
                      : () {
                          stop();
                          widget.onType();
                        },
                  child: const Text('Edit or type'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
