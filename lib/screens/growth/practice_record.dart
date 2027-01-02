import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/growth.dart';
import 'debrief.dart';

class Snapshot {
  final List<int> scores;
  final DateTime date;
  Snapshot(this.scores, this.date);
  int get weak => scores.indexOf(scores.reduce((a, b) => a < b ? a : b));
  String get skill => SkillRadar.axes[weak];
  String get drill => const [
    'Answer the question directly before sharing your example.',
    'Explain your last project in two short sentences.',
    'Back up one claim with a specific example.',
    'Compare two solutions and explain why you chose one.',
    'Describe what changed after your work and how you checked it.',
  ][weak];
}

class PracticeRecord {
  static String key(String uid) => 'interview.scores.v1.$uid';
  static Future<List<Snapshot>> read(String uid) async {
    try {
      final items =
          (await SharedPreferences.getInstance()).getStringList(key(uid)) ?? [];
      return [
        for (final line in items.take(10))
          if (parse(line) case final Snapshot item) item,
      ];
    } catch (_) {
      return [];
    }
  }

  static Snapshot? parse(String line) {
    try {
      final row = jsonDecode(line);
      final scores = List<int>.from(row['s']);
      if (scores.length != 5 || scores.any((v) => v < 1 || v > 5)) return null;
      return Snapshot(scores, DateTime.parse(row['d']).toLocal());
    } catch (_) {
      return null;
    }
  }

  static Future<bool> save(String uid, String report) async {
    final s = ratings(report);
    if (s == null) return false;
    try {
      final p = await SharedPreferences.getInstance();
      return await p.setStringList(key(uid), [
        jsonEncode({'s': s, 'd': DateTime.now().toUtc().toIso8601String()}),
        ...(p.getStringList(key(uid)) ?? []).take(9),
      ]);
    } catch (_) {
      return false;
    }
  }
}

class StudyTip extends StatefulWidget {
  const StudyTip(this.uid, this.h, {super.key, this.full = false});
  final String uid;
  final Growth h;
  final bool full;
  @override
  State<StudyTip> createState() => _StudyTip();
}

class _StudyTip extends State<StudyTip> {
  late Future<List<Snapshot>> records = PracticeRecord.read(widget.uid);
  void refresh() {
    if (mounted) setState(() => records = PracticeRecord.read(widget.uid));
  }

  @override
  void initState() {
    super.initState();
    widget.h.addListener(refresh);
  }

  @override
  void dispose() {
    widget.h.removeListener(refresh);
    super.dispose();
  }

  @override
  void didUpdateWidget(StudyTip old) {
    super.didUpdateWidget(old);
    if (widget.h != old.h) {
      old.h.removeListener(refresh);
      widget.h.addListener(refresh);
    }
    if (widget.uid != old.uid || widget.h != old.h)
      records = PracticeRecord.read(widget.uid);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Snapshot>>(
    key: ValueKey(widget.uid),
    future: records,
    builder: (c, s) {
      if (!s.hasData)
        return widget.full
            ? const LinearProgressIndicator()
            : const SizedBox.shrink();
      final list = s.data!;
      if (list.isEmpty)
        return widget.full
            ? const Text('Finish a scored interview to see your progress here.')
            : const SizedBox.shrink();
      final latest = list.first;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Xubi recommends · ${latest.skill}',
                    style: Theme.of(c).textTheme.titleMedium,
                  ),
                  Text(latest.drill),
                  FilledButton.icon(
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Practise with Xubi'),
                    onPressed: () {
                      if (widget.h.owner != widget.uid) return;
                      Navigator.push(
                        c,
                        MaterialPageRoute(
                          builder: (_) => DebriefCoach(
                            widget.h,
                            'Focus on ${latest.skill}. ${latest.drill}',
                            'interview practice',
                          ),
                        ),
                      );
                    },
                  ),
                  const Text(
                    'Uses AI tokens. Starts with your practice focus.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          if (widget.full) ...[
            const Text(
              'Last 10 scored rounds on this device. No recordings or transcripts saved here.',
            ),
            for (final (i, item) in list.indexed)
              ExpansionTile(
                title: Text(DateFormat('d MMM y · HH:mm').format(item.date)),
                subtitle: Text('Focus · ${item.skill}'),
                initiallyExpanded: i == 0,
                children: [
                  SkillRadar(
                    item.scores,
                    i + 1 < list.length ? list[i + 1].scores : null,
                  ),
                ],
              ),
            TextButton(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: c,
                  builder: (d) => AlertDialog(
                    title: const Text('Clear scores on this device?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );
                if (confirm == true && mounted) {
                  await (await SharedPreferences.getInstance()).remove(
                    PracticeRecord.key(widget.uid),
                  );
                  if (mounted)
                    setState(() => records = PracticeRecord.read(widget.uid));
                }
              },
              child: const Text('Clear score history'),
            ),
          ],
        ],
      );
    },
  );
}
