import 'practice_record.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'debrief.dart';
import 'interview_voice.dart';
import '../../core/design_system/light.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import '../../services/growth.dart';

String resumeText(PlatformFile file) {
  final bytes = file.bytes;
  if (bytes == null || bytes.length > 2000000) throw const FormatException();
  String result;
  if (file.extension?.toLowerCase() == 'txt') {
    result = utf8.decode(bytes);
  } else {
    final doc = ZipDecoder().decodeBytes(bytes).findFile('word/document.xml');
    if (doc == null || doc.size > 2000000) throw const FormatException();
    result = XmlDocument.parse(
      utf8.decode(doc.content),
    ).findAllElements('w:p').map((p) => p.innerText).join('\n');
  }
  if (result.trim().isEmpty) throw const FormatException();
  return result.trim();
}

bool humanInterview(Data item) =>
    item['kind'] == 'mentor' &&
    item['title'].toString().toLowerCase().startsWith('interview:');

class Interview extends StatefulWidget {
  const Interview(this.h, {super.key, this.slot, this.goal, this.topic});
  final String? goal, topic;
  final Growth h;
  final Data? slot;
  @override
  State<Interview> createState() => _InterviewState();
}

class _InterviewState extends State<Interview> {
  static const labels = [
    'Company',
    'Role you want',
    'Experience',
    'Current role or student',
    'Résumé or project (optional)',
  ];
  final fields = List.generate(5, (_) => TextEditingController());
  String? previousReport;
  bool headset = false;
  DateTime? passEnd;
  @override
  void initState() {
    super.initState();
    if (widget.topic != null) {
      fields[1].text = String.fromCharCodes(
        (widget.goal ?? '').runes.take(100),
      );
      fields[4].text = 'Practice focus: ${widget.topic}';
      round = 'Technical';
    }
  }

  bool voice = true, handsFree = true;
  final scroll = ScrollController();
  bool advanced = false;
  final answer = TextEditingController();
  final history = <String>[];
  String round = 'Phone screening', notice = '';
  bool busy = false, consent = false;
  int? remaining;
  @override
  void dispose() {
    scroll.dispose();
    for (final f in [...fields, answer]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'docx'],
        withData: true,
      );
      if (result == null || !mounted) return;
      final text = resumeText(result.files.single);
      fields.last.text = String.fromCharCodes(text.runes.take(5000));
      setState(() {
        consent = false;
        notice = text.length > fields.last.text.length
            ? 'Only the first 5,000 characters were imported. Review before sending.'
            : '';
      });
    } catch (_) {
      if (mounted)
        setState(
          () => notice =
              'Choose a TXT or DOCX under 2 MB, or paste your résumé below.',
        );
    }
  }

  bool needsVerification = false;
  Future<void> verify(bool send) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final verified = await widget.h.checkInterviewEmail(send: send);
      if (!mounted) return;
      needsVerification = !verified;
      notice = verified
          ? 'Email verified. Retry your interview turn.'
          : send
          ? 'Check your inbox, then refresh verification.'
          : 'Email still unverified. Open the link in your inbox first.';
    } on HubError catch (e) {
      notice = e.message;
    } catch (_) {
      notice = 'Could not check verification. Wait a moment and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> run(String op) async {
    if (busy) return;
    final v = fields.map((f) => f.text.trim()).toList();
    final input = answer.text.trim();
    final sending = op == 'practice' || op == 'share';
    if (sending &&
        (v.take(4).any((s) => s.length > 100) || input.length > 1800)) {
      setState(
        () => notice =
            'Use up to 100 characters per profile field and 1,800 per answer.',
      );
      return;
    }
    if (sending &&
        (!consent ||
            v.take(4).any((s) => s.isEmpty) ||
            v.last.length > 5000 ||
            history.isNotEmpty && input.isEmpty)) {
      setState(
        () =>
            notice = 'Check the required fields and consent before continuing.',
      );
      return;
    }
    setState(() {
      busy = true;
      needsVerification = false;
      notice = '';
    });
    try {
      final result = await widget.h.request('interview', {
        'op': op,
        if (widget.slot != null) 'id': widget.slot!['id'],
        if (sending) 'consent': true,
        if (op == 'share')
          'brief': [
            round,
            for (int i = 0; i < 5; i++) '${labels[i]}: ${v[i]}',
          ].join('\n'),
        if (op == 'practice') ...{
          'advanced': advanced,
          'activate': advanced && history.isEmpty,
          'company': v[0],
          'role': v[1],
          if (widget.topic != null) 'focus': widget.topic,
          if (previousReport != null) 'previousReport': previousReport,
          'experience': v[2],
          'designation': v[3],
          'resume': v[4],
          'round': round,
          'history': [...history, if (history.isNotEmpty) input],
        },
      });
      if (!mounted) return;
      if (op == 'practice') {
        if (result['expired'] == true) {
          notice = 'Your hour has ended. Start a new mock to use another pass.';
          return;
        }
        if (result['upgrade'] == true) {
          notice =
              'Advanced case practice requires a separate add-on. Sales are not open yet. Choose standard practice to continue.';
          return;
        }
        if (result['limit'] == true) {
          notice = 'Daily practice used. Come back at midnight IST.';
          remaining = 0;
          return;
        }
        final text = result['text'];
        if (text is! String || text.trim().isEmpty) {
          throw HubError('No question or feedback received. Retry this turn.');
        }
        if (history.isNotEmpty) history.add(input);
        history.add(text);
        final uid = widget.h.data['uid'];
        if (history.length == 9 &&
            uid is String &&
            uid.isNotEmpty &&
            ratings(text) != null) {
          final saved = await PracticeRecord.save(uid, text);
          if (!mounted) return;
          if (!saved)
            notice =
                'Could not save scores on this device. You can copy the report.';
          widget.h.changed();
        }
        if (scroll.hasClients) scroll.jumpTo(0);
        answer.clear();
        remaining = result['left'];
        passEnd = DateTime.tryParse(result['passEnd'] ?? '')?.toLocal();
      } else {
        notice = switch (op) {
          'read' =>
            result['brief'] ?? 'No active résumé shared for this booking.',
          'remove' => 'Access revoked.',
          _ => 'Shared with your booked interviewer.',
        };
      }
    } on VerificationNeeded catch (e) {
      needsVerification = true;
      notice = e.message;
    } on HubError catch (e) {
      notice = e.message;
    } catch (_) {
      notice = 'Could not connect. Your draft is still here.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    final host = slot?['hosting'] == true;
    final done = history.length == 9;
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (slot == null &&
              widget.h.data['uid'] is String &&
              (history.isEmpty || done))
            IconButton(
              tooltip: 'Score history',
              icon: const Icon(Icons.history),
              onPressed: busy
                  ? null
                  : () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: const Text('Interview progress'),
                            ),
                            body: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                StudyTip(
                                  widget.h.data['uid'],
                                  widget.h,
                                  full: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      widget.h.changed();
                    },
            ),
        ],
        title: Text(slot == null ? 'Interview studio' : 'Interview brief'),
      ),
      body: AmbientLight(
        child: SafeArea(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot?['title'] ??
                            (done
                                ? 'Your debrief'
                                : history.isEmpty
                                ? 'Pick your round'
                                : '$round · ${(history.length + 1) ~/ 2}/4'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      if (slot == null && history.isEmpty)
                        Text(
                          widget.h.premium
                              ? 'Unlimited standard mocks · 4 questions each'
                              : '${remaining ?? "Up to 1,000"} tokens · 200/turn · Resets midnight IST',
                        ),
                      if (advanced && passEnd != null)
                        Text(
                          'Advanced access until ${TimeOfDay.fromDateTime(passEnd!).format(context)}',
                        ),
                      if (history.isNotEmpty)
                        LinearProgressIndicator(
                          value: done ? 1 : (history.length ~/ 2) / 4,
                        ),
                    ],
                  ),
                ),
              ),
              if (host)
                FilledButton(
                  onPressed: busy ? null : () => run('read'),
                  child: const Text('View candidate brief'),
                )
              else ...[
                if (history.isEmpty) ...[
                  if (previousReport != null)
                    Card(
                      child: ListTile(
                        title: const Text('Focus for this mock'),
                        subtitle: Text(previousReport!),
                        trailing: IconButton(
                          tooltip: 'Remove feedback',
                          onPressed: busy
                              ? null
                              : () => setState(() => previousReport = null),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ),
                  if (slot == null) ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final mode in ['Live call', 'Voice', 'Type'])
                          ChoiceChip(
                            showCheckmark: false,
                            avatar: Icon(
                              mode == 'Live call'
                                  ? Icons.phone_in_talk
                                  : mode == 'Voice'
                                  ? Icons.mic
                                  : Icons.keyboard,
                              size: 18,
                            ),
                            label: Text(mode),
                            selected:
                                mode ==
                                (handsFree
                                    ? 'Live call'
                                    : voice
                                    ? 'Voice'
                                    : 'Type'),
                            onSelected: busy
                                ? null
                                : (_) => setState(() {
                                    headset = false;
                                    handsFree = mode == 'Live call';
                                    voice = mode != 'Type';
                                    consent = false;
                                  }),
                          ),
                      ],
                    ),
                    if (voice)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          handsFree
                              ? headset
                                    ? 'Mic on during questions. Answers send after 2 seconds. Speech may be processed online.'
                                    : 'Mic opens after each question. Answers send after 2 seconds. Speech may be processed online.'
                              : 'Speak across pauses. Tap Finish answer, then send. Speech may be processed online.',
                        ),
                      ),
                  ],
                  if (slot == null && handsFree)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Interrupt with headphones'),
                      value: headset,
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              headset = v;
                              consent = false;
                            }),
                    ),
                  if (slot == null && widget.h.premium)
                    SwitchListTile(
                      title: const Text('Advanced case simulation'),
                      subtitle: const Text(
                        '60 continuous minutes from the first request. Starting uses one available pass if none is active.',
                      ),
                      value: advanced,
                      onChanged: busy
                          ? null
                          : (x) => setState(() => advanced = x),
                    ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final r in [
                        'Phone screening',
                        'HR',
                        'Technical',
                        'Manager',
                        'Founder',
                      ])
                        ChoiceChip(
                          label: Text(r),
                          selected: round == r,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => round = r),
                        ),
                    ],
                  ),
                  for (int i = 0; i < 5; i++) ...[
                    if (i == 4)
                      OutlinedButton.icon(
                        onPressed: busy ? null : pick,
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Import résumé · TXT / DOCX'),
                      ),
                    TextField(
                      controller: fields[i],
                      enabled: !busy,
                      maxLength: i == 4 ? 5000 : 100,
                      minLines: i == 4 ? 4 : 1,
                      maxLines: i == 4 ? 8 : 1,
                      decoration: InputDecoration(labelText: labels[i]),
                    ),
                  ],
                  const Text('Remove private details before sharing.'),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consent,
                    onChanged: busy
                        ? null
                        : (x) => setState(() => consent = x == true),
                    title: Text(
                      slot == null
                          ? 'Send my profile, answers and any selected feedback to the AI provider for this mock.'
                          : 'Share with this booked interviewer for up to 7 days or until the session ends, whichever comes first.',
                    ),
                  ),
                ] else ...[
                  if (done) ...[
                    InterviewReport(
                      history.last,
                      previous: previousReport,
                      onCoach: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DebriefCoach(
                            widget.h,
                            history.last,
                            '${fields[1].text} $round',
                          ),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.replay),
                      label: const Text('Retry with this feedback'),
                      onPressed: () {
                        setState(() {
                          previousReport = history.last;
                          history.clear();

                          consent = false;
                          notice = '';
                          advanced = false;
                        });
                        if (scroll.hasClients) scroll.jumpTo(0);
                      },
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy report'),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: history.last),
                        );
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Report copied')),
                          );
                      },
                    ),
                  ] else if (voice)
                    VoiceTurn(
                      key: ValueKey(history.length),
                      handsFree: handsFree,
                      allowOverlap: headset,
                      question: history.last,
                      answer: answer,
                      busy: busy,
                      onType: () => setState(() {
                        voice = false;
                        handsFree = false;
                      }),
                      onSubmit: () => run('practice'),
                    )
                  else ...[
                    SelectableText(
                      history.last,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.mic),
                      label: const Text('Use voice'),
                      onPressed: busy
                          ? null
                          : () => setState(() => voice = true),
                    ),
                    TextField(
                      controller: answer,
                      enabled: !busy,
                      minLines: 4,
                      maxLines: 8,
                      maxLength: 1500,
                      decoration: const InputDecoration(
                        labelText: 'Your answer',
                      ),
                    ),
                  ],
                  if (history.length > 1) const Text('Earlier turns'),
                  for (int i = 0; i < history.length - 1; i++)
                    ExpansionTile(
                      title: Text(
                        i.isEven ? 'Question ${i ~/ 2 + 1}' : 'Your answer',
                      ),
                      children: [SelectableText(history[i])],
                    ),
                ],
                if (done)
                  FilledButton(
                    onPressed: () => setState(() {
                      history.clear();

                      previousReport = null;
                      notice = '';
                      consent = false;
                    }),
                    child: const Text('Practise another round'),
                  )
                else if (history.isEmpty || !voice)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => run(slot == null ? 'practice' : 'share'),
                    child: Text(
                      slot != null
                          ? 'Share brief'
                          : history.isEmpty
                          ? handsFree
                                ? 'Start live call'
                                : 'Start mock'
                          : history.length == 7
                          ? 'Get final review'
                          : 'Submit answer',
                    ),
                  ),
                if (slot != null)
                  TextButton(
                    onPressed: busy ? null : () => run('remove'),
                    child: const Text('Revoke access'),
                  ),
              ],
              if (history.isNotEmpty && !done && !busy)
                TextButton(
                  onPressed: () => setState(() {
                    history.clear();

                    answer.clear();
                    consent = false;
                    notice = '';
                    advanced = false;
                  }),
                  child: const Text('End mock without report'),
                ),
              if (busy) const LinearProgressIndicator(),
              if (notice.isNotEmpty)
                Semantics(liveRegion: true, child: SelectableText(notice)),
              if (needsVerification) ...[
                OutlinedButton(
                  onPressed: busy ? null : () => verify(true),
                  child: const Text('Send verification email'),
                ),
                TextButton(
                  onPressed: busy ? null : () => verify(false),
                  child: const Text('Refresh verification'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class InterviewReport extends StatelessWidget {
  const InterviewReport(
    this.report, {
    super.key,
    required this.onCoach,
    this.previous,
  });
  final String? previous;
  final String report;
  final VoidCallback onCoach;
  @override
  Widget build(BuildContext context) {
    const labels = {
      'WIN': 'What went well',
      'GAP': 'What was missing',
      'FIX': 'How to improve',
      'DRILL': 'Try this next',
    };
    final parts = <String, String>{};
    for (final line in report.split('\n')) {
      final i = line.indexOf('|');
      if (i < 0) continue;
      final key = line.substring(0, i).trim().toUpperCase();
      if (labels.containsKey(key) && line.substring(i + 1).trim().isNotEmpty)
        parts[key] = line.substring(i + 1).trim();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Based on your answers · No voice or accent scoring'),
        if (ratings(report) case final scores?)
          SkillRadar(scores, ratings(previous ?? '')),
        if (parts.length != 4)
          SelectableText(report)
        else
          for (final e in labels.entries)
            Card(
              child: ListTile(
                leading: Icon(
                  const {
                    'WIN': Icons.check_circle_outline,
                    'GAP': Icons.search,
                    'FIX': Icons.lightbulb_outline,
                    'DRILL': Icons.repeat,
                  }[e.key],
                ),
                title: Text(e.value),
                subtitle: SelectableText(parts[e.key]!),
              ),
            ),
        OutlinedButton.icon(
          onPressed: onCoach,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Improve with Xubi'),
        ),
        const Text(
          'Coaching shares and saves your report and uses mentor tokens.',
        ),
      ],
    );
  }
}
