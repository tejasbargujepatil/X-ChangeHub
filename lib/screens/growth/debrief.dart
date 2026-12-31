import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/growth.dart';

List<int>? ratings(String report) {
  final match = RegExp(
    r'^SKILLS\|([1-5](?:,[1-5]){4})\s*$',
    multiLine: true,
  ).firstMatch(report);
  return match?.group(1)?.split(',').map(int.parse).toList();
}

class SkillRadar extends StatelessWidget {
  const SkillRadar(this.values, this.previous, {super.key});
  final List<int> values;
  final List<int>? previous;
  static const axes = [
    'Relevance',
    'Clarity',
    'Evidence',
    'Reasoning',
    'Impact',
  ];
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xff181932),
      borderRadius: BorderRadius.circular(24),
    ),
    child: DefaultTextStyle(
      style: const TextStyle(color: Colors.white, fontSize: 14),
      child: Column(
        children: [
          const Text(
            'Interview snapshot',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SizedBox.square(
            dimension: 230,
            child: CustomPaint(painter: _Radar(values, previous)),
          ),
          Text(
            previous == null
                ? 'AI estimate · 1 emerging to 5 strong'
                : 'Mint · This round    Gold · Last round',
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text('${i + 1}   '),
                  Expanded(child: Text(axes[i])),
                  if (previous != null) Text('${previous![i]} → '),
                  Text('${values[i]}/5'),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Radar extends CustomPainter {
  _Radar(this.values, this.previous);
  final List<int> values;
  final List<int>? previous;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    Offset point(int i, num r) =>
        center +
        Offset.fromDirection(
          math.pi * (2 * i / 5 - .5),
          r * s.shortestSide * .078,
        );
    void ring(List<int> data, Color color, bool fill) {
      final p = Path()
        ..addPolygon([for (int i = 0; i < 5; i++) point(i, data[i])], true);
      if (fill) c.drawPath(p, Paint()..color = color.withValues(alpha: .22));
      c.drawPath(
        p,
        Paint()
          ..color = color
          ..strokeWidth = fill ? 2.5 : 1
          ..style = PaintingStyle.stroke,
      );
    }

    for (int j = 1; j <= 5; j++) {
      ring(List.filled(5, j), Colors.white24, false);
    }
    if (previous != null) ring(previous!, const Color(0xffffbe67), true);
    ring(values, const Color(0xff68f2da), true);
    for (int i = 0; i < 5; i++) {
      c.drawCircle(point(i, values[i]), 4, Paint()..color = Colors.white);
      final label = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(c, point(i, 5.85) - label.size.center(Offset.zero));
    }
  }

  @override
  bool shouldRepaint(_Radar old) =>
      values != old.values || previous != old.previous;
}

class DebriefCoach extends StatefulWidget {
  const DebriefCoach(this.h, this.report, this.role, {super.key});
  final Growth h;
  final String role, report;
  @override
  State<DebriefCoach> createState() => _Coach();
}

class _Coach extends State<DebriefCoach> {
  final input = TextEditingController();
  final messages = <String>[];
  String? error;
  bool waiting = false;
  @override
  void initState() {
    super.initState();
    send();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final draft = input.text.trim();
    if (waiting || messages.isNotEmpty && draft.isEmpty) return;
    final ask = messages.isEmpty
        ? 'Give one worked example for my biggest gap and ask me to retry.'
        : 'Compare my retry to the drill. Explain what improved and give one correction. Retry: $draft';
    final prompt =
        'Interview coaching for ${widget.role}. $ask Feedback: ${String.fromCharCodes(widget.report.runes.take(750))}';
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      final result = await widget.h.request('mentor', {
        'kind': 'chat',
        'debrief': true,
        'consent': true,
        'text': prompt,
      });
      if (!mounted) return;
      final history = List<Data>.from(result['history'] ?? []);
      final reply =
          history.lastWhere((e) => e['ask'] == prompt.trim())['answer']
              as String;
      if (reply.trim().isEmpty) throw const FormatException();
      if (draft.isNotEmpty) messages.add(draft);
      messages.add(reply);
      input.clear();
    } catch (e) {
      error = e is HubError
          ? e.message
          : 'Could not load feedback. Your report is still available.';
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Improve with Xubi')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (int i = 0; i < messages.length; i++)
            Card(
              child: ListTile(
                title: Text(i.isEven ? 'Xubi' : 'Your retry'),
                subtitle: SelectableText(messages[i]),
              ),
            ),
          if (waiting) const LinearProgressIndicator(),
          if (messages.isNotEmpty)
            TextField(
              controller: input,
              enabled: !waiting,
              minLines: 3,
              maxLines: 6,
              maxLength: 600,
              decoration: const InputDecoration(
                labelText: 'Try your answer again',
              ),
            ),
          if (error != null) Text(error!),
          if (!waiting)
            FilledButton(
              onPressed: send,
              child: Text(error == null ? 'Check my answer' : 'Try again'),
            ),
        ],
      ),
    ),
  );
}
