import '../../core/design_system/light.dart';
import '../../services/roadmap_sync.dart';
import '../../services/growth.dart';
import '../exchange/find_matches_screen.dart';
import 'interview.dart';
import 'learn.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef SkillNode = (String, String);
const tracks = <String, List<SkillNode>>{
  'DevOps engineer': [
    (
      'Linux & networking',
      'Trace a request from DNS to a local service. Explain what changes if the port is closed.',
    ),
    (
      'Containers',
      'Package a small web app and show that it runs from a clean checkout.',
    ),
    (
      'Delivery pipelines',
      'Write a pipeline that stops a release when a test fails. Demonstrate the failed run.',
    ),
    (
      'Reliable releases',
      'Deploy a new version in a sandbox, measure errors and demonstrate a rollback.',
    ),
  ],
  'Product designer': [
    (
      'User research',
      'Interview a peer about booking a study session. Separate observations from assumptions.',
    ),
    (
      'Interaction design',
      'Sketch two booking flows. Explain which steps you removed and why.',
    ),
    (
      'Accessibility',
      'Check your prototype at large text sizes and without relying on colour. Record two fixes.',
    ),
    (
      'Usability study',
      'Ask a peer to book a session without hints. Show what you changed after observing them.',
    ),
  ],
  'Data analyst': [
    (
      'Data quality',
      'Find duplicates, blanks and inconsistent dates in a sample dataset. Record your cleaning rules.',
    ),
    (
      'SQL',
      'Compare weekly active learners by cohort. Check how duplicate rows affect the result.',
    ),
    (
      'Visualisation',
      'Chart retention by cohort. Explain why your axes and denominator are appropriate.',
    ),
    (
      'Decision memo',
      'Combine a query and a chart into one recommendation. Include a limitation and a follow-up test.',
    ),
  ],
};
List<SkillNode> nodesFor(String goal, List weeks) {
  final g = goal.toLowerCase();
  if (g.contains('devops')) return tracks.values.first;
  if (g.contains('product design')) return tracks['Product designer']!;
  if (g.contains('data analy')) return tracks['Data analyst']!;
  return [
    for (final e in const {
      'read': 'Explore',
      'practice': 'Practise',
      'peer': 'Peer review',
      'project': 'Build',
    }.entries)
      (
        e.value,
        weeks
            .map((w) => w[e.key])
            .whereType<String>()
            .where((v) => v.trim().isNotEmpty)
            .toSet()
            .join('\n\n'),
      ),
  ];
}

class SkillMap extends StatefulWidget {
  const SkillMap({
    super.key,
    required this.goal,
    required this.weeks,
    required this.owner,
    required this.ask,
    this.h,
  });
  final Growth? h;
  final String goal, owner;
  final List weeks;
  final ValueChanged<String> ask;
  @override
  State<SkillMap> createState() => _SkillMapState();
}

class _SkillMapState extends State<SkillMap> {
  late final nodes = nodesFor(widget.goal, widget.weeks);
  late final key =
      'skills.v1.${jsonEncode([widget.owner, widget.goal, nodes.map((n) => n.$2).toList()])}';
  late final sync = RoadmapSync(widget.h, widget.owner, key);
  SharedPreferences? db;
  final done = <String>{};
  bool error = false, saving = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      saving = true;
      final prefs = await SharedPreferences.getInstance();
      final marks = await sync.update(prefs);
      if (!mounted) return;
      setState(() {
        db = prefs;
        error = false;
        done
          ..clear()
          ..addAll(marks);
        saving = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          error = true;
          saving = false;
        });
    }
  }

  Future<void> toggle(int i) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final next = await sync.update(
        db!,
        id: '$i',
        value: !done.contains('$i'),
      );
      if (mounted)
        setState(() {
          done
            ..clear()
            ..addAll(next);
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save progress. Please retry.'),
          ),
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> open(int i) async {
    final n = nodes[i];
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(n.$1, style: Theme.of(c).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(n.$2),
              const SizedBox(height: 18),
              const Text('Ask Xubi · Review your prompt before sending'),
              Wrap(
                spacing: 6,
                children: [
                  for (final entry in const {
                    'Explain': 'Explain with one concrete example.',
                    'Hint': 'Give one hint without solving the task.',
                    'Quiz me':
                        'Ask one applied question and wait for my answer.',
                    'Review':
                        'Ask for my work, then review it against clear criteria.',
                  }.entries)
                    ActionChip(
                      label: Text(entry.key),
                      onPressed: () => Navigator.pop(c, entry.value),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.h != null)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final e in const {
                      'peer': 'Find a peer',
                      'mentor': 'Mentor sessions',
                      'mock': 'Mock interview',
                    }.entries)
                      ActionChip(
                        label: Text(e.value),
                        onPressed: () => Navigator.pop(c, e.key),
                      ),
                  ],
                ),
              FilledButton(
                onPressed: db == null || saving
                    ? null
                    : () => Navigator.pop(c, 'toggle'),
                child: Text(
                  done.contains('$i')
                      ? 'Mark for revision'
                      : 'I completed this exercise',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    final h = widget.h;
    if (h != null && ['peer', 'mentor', 'mock'].contains(action)) {
      if (h.owner != widget.owner) return;
      final skill =
          const {
            'Containers': 'Docker',
            'Delivery pipelines': 'Git',
            'Interaction design': 'Figma',
            'Linux & networking': 'Linux',
            'User research': 'UI/UX Design',
            'Visualisation': 'Data Analysis',
          }[n.$1] ??
          (['Explore', 'Practise', 'Peer review', 'Build'].contains(n.$1)
              ? widget.goal
              : n.$1);
      if (action == 'mentor') {
        final sessions = h.catalog.where((e) => e['kind'] == 'mentor').toList();
        final words = '$skill ${widget.goal} ${n.$1}'
            .toLowerCase()
            .split(RegExp(r'[^a-z0-9]+'))
            .where((w) => w.length > 2);
        bool matches(Data l) => words.any(
          (w) => '${l["title"]} ${l["details"]}'.toLowerCase().contains(w),
        );
        await showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Mentors · ${n.$1}',
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                if (!sessions.any(matches))
                  const Text('No matching sessions right now.'),
                for (final l in sessions.where(matches)) Learn(h).listing(c, l),
                if (sessions.any((l) => !matches(l)))
                  const Text('Other mentor sessions'),
                for (final l in sessions.where((l) => !matches(l)))
                  Learn(h).listing(c, l),
              ],
            ),
          ),
        );
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => action == 'peer'
                ? FindMatchesScreen(initialSkill: skill)
                : Interview(h, goal: widget.goal, topic: n.$1),
          ),
        );
      }
      return;
    }
    if (action == 'toggle') {
      await toggle(i);
      return;
    }
    final prompt =
        'Goal: ${widget.goal}. Topic: ${n.$1}. $action Exercise: ${n.$2}';
    widget.ask(String.fromCharCodes(prompt.runes.take(900)));
  }

  Widget node(int i) {
    final complete = done.contains('$i');
    final color = [
      const Color(0xffbfcaff),
      const Color(0xffffd778),
      const Color(0xffffbbae),
      const Color(0xffb2e8ff),
    ][i];
    return Material(
      color: complete ? const Color(0xff9be7c2) : color,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(i),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(
                complete
                    ? Icons.check_circle
                    : [
                        Icons.explore,
                        Icons.bolt,
                        Icons.hub,
                        Icons.emoji_events,
                      ][i],
                color: Colors.black87,
                semanticLabel: complete ? 'Completed' : 'Exercise ${i + 1}',
              ),
              const SizedBox(height: 6),
              Text(
                nodes[i].$1,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Skill map')),
    body: AmbientLight(child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.goal, style: Theme.of(c).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            '${done.length} of 4 exercises · ${saving ? "Syncing…" : sync.label}',
          ),
          if (!sync.local)
            TextButton.icon(
              onPressed: saving
                  ? null
                  : () {
                      setState(() => saving = true);
                      load();
                    },
              icon: const Icon(Icons.sync),
              label: const Text('Refresh progress'),
            ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: done.length / 4,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
          if (error)
            TextButton(
              onPressed: load,
              child: const Text('Retry loading progress'),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'Start at the top. Take the two middle topics in either order, then combine them in the final project.',
            ),
          ),
          node(0),
          const _Fork(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: node(1)),
              const SizedBox(width: 12),
              Expanded(child: node(2)),
            ],
          ),
          const RotatedBox(quarterTurns: 2, child: _Fork()),
          node(3),
          const SizedBox(height: 18),
          Text(
            done.length == 4
                ? 'All four complete. Ask Xubi to review your final project.'
                : 'Tap a topic for an exercise, a hint or a quiz. These checkmarks are for your own tracking.',
          ),
        ],
      ),
    )),
  );
}

class _Fork extends StatelessWidget {
  const _Fork();
  @override
  Widget build(BuildContext c) => SizedBox(
    height: 42,
    child: CustomPaint(painter: _Branches(Theme.of(c).colorScheme.primary)),
  );
}

class _Branches extends CustomPainter {
  _Branches(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (final x in [s.width * .25 - 3, s.width * .75 + 3]) {
      c.drawPath(
        Path()
          ..moveTo(s.width / 2, 0)
          ..cubicTo(s.width / 2, 32, x, 10, x, s.height),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Branches old) => old.color != color;
}
