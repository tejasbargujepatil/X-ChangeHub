import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../xubi_tour.dart';

class DailyMission extends StatelessWidget {
  const DailyMission({
    super.key,
    required this.daily,
    required this.skills,
    required this.open,
  });
  final Map<String, dynamic> daily;
  final List<String> skills;
  final ValueChanged<int> open;

  // A rolling practice run allows a single rest day between active days.
  static int flexibleRun(List week) {
    var days = 0, gaps = 0;
    for (final active in week.reversed.take(7)) {
      if (active == true) {
        days++;
      } else if (++gaps > 1) {
        break;
      }
    }
    return days;
  }

  static List<bool> progress(Iterable sources) {
    final done = sources.whereType<String>().toSet();
    return [
      done.contains('quiz'),
      done.any((s) => s == 'lesson' || s.startsWith('challenge-')),
      done.contains('exchange'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final sources = daily['done'];
    final day = DateTime.tryParse('${daily['date']}');
    if (sources is! List || day == null) return const SizedBox.shrink();
    final steps = progress(sources);
    final completed = steps.where((x) => x).length;
    final i = completed == 3 ? 3 : steps.indexOf(false);
    final week = daily['week'];
    final count = week is List ? week.where((x) => x == true).length : 0;
    final options = skills
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final seed =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        86400000;
    final topic = options.isEmpty
        ? 'a skill you love'
        : options[seed % options.length];
    final prompt = [
      'Teach me one thing about $topic without using jargon. Then we swap roles.',
      'What mistake do beginners make with $topic? Let’s each show a way to fix it.',
      'Let’s each find a real example of $topic on campus and compare notes.',
      'Give me a tiny problem about $topic. I’ll talk through my solution, then it’s your turn.',
    ][seed % 4];
    final titles = [
      'One question to warm up',
      'Quiz solved! Try it in practice',
      'Teach it to remember it',
      'Three wins today!',
    ];
    final descriptions = [
      'Start small. A correct answer earns 5 points.',
      'Solve a new challenge or complete a guided lesson.',
      'Complete a skill exchange. Try this opener: “$prompt”',
      'You practised and helped a peer. Take a break or invite a friend for tomorrow.',
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xff23204b),
        borderRadius: BorderRadius.circular(26),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, height: 1.35, fontSize: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CustomPaint(
                  size: const Size.square(58),
                  painter: XubiPainter(i),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'XUBI   /   TODAY   ·   $completed of 3',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff9bf5da),
                        ),
                      ),
                      Text(
                        titles[i],
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: List.generate(
                3,
                (j) => Expanded(
                  child: Container(
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: steps[j]
                          ? const Color(0xff9bf5da)
                          : Colors.white24,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(descriptions[i]),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (i < 3)
                  FilledButton(
                    onPressed: () => open(i),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xff9bf5da),
                      foregroundColor: const Color(0xff23204b),
                    ),
                    child: Text(
                      ['Play quiz', 'Try a challenge', 'Find a peer'][i],
                    ),
                  ),
                Builder(
                  builder: (c) => TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: const Text('Invite a study buddy'),
                    onPressed: () async {
                      final box = c.findRenderObject() as RenderBox;
                      try {
                        await Share.share(
                          '$prompt\nJoin me on XChangeHub https://app.xchangehub.in',
                          sharePositionOrigin:
                              box.localToGlobal(Offset.zero) & box.size,
                        );
                      } catch (_) {
                        if (!c.mounted) return;
                        ScaffoldMessenger.of(c).showSnackBar(
                          const SnackBar(
                            content: Text('Could not open sharing. Try again.'),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            if (week is List &&
                flexibleRun(week) > (daily['streak'] ?? 0) &&
                flexibleRun(week) > 1)
              Text(
                'Rest day used · ${flexibleRun(week)} practice days connected this week',
                style: const TextStyle(color: Color(0xff9bf5da)),
              ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (count / 5).clamp(0.0, 1.0),
              color: const Color(0xff9bf5da),
            ),
            const SizedBox(height: 8),
            Text(
              count >= 5
                  ? '★  Five-day club  ·  $count active days in the last 7'
                  : '$count of the last 7 days active  ·  Aim for 5. Rest days are fine.',
              style: const TextStyle(fontSize: 13, color: Color(0xffd1ccec)),
            ),
          ],
        ),
      ),
    );
  }
}
