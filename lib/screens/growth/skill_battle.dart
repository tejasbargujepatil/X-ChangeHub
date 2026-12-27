import 'package:flutter/material.dart';
import '../xubi_tour.dart';

class SkillBattle extends StatefulWidget {
  const SkillBattle({super.key});
  @override
  State<SkillBattle> createState() => _Battle();
}

class _Battle extends State<SkillBattle> {
  static const questions = [
    (
      'A page takes 8 seconds to load. What should you do first?',
      'Measure which step is slow',
      'Rewrite every screen',
      'A trace separates slow requests from slow rendering.',
    ),
    (
      'Your script fails for one input. What helps most?',
      'Save the smallest failing example',
      'Delete the input',
      'A repeatable example lets you check the fix.',
    ),
    (
      'A teammate says the instructions are confusing. How do you help?',
      'Ask them to show where they got stuck',
      'Read the same instructions faster',
      'Find the missing step before explaining it.',
    ),
    (
      'How can you tell if a peer understands a new idea?',
      'Ask for an example in their own words',
      'Ask whether they were listening',
      'A new example shows whether they can apply the idea.',
    ),
    (
      'Two teams have different class sizes. How do you compare attendance?',
      'Compare percentages',
      'Compare head counts',
      'A proportion accounts for different group sizes.',
    ),
    (
      'One survey response is unusually high. Which value is less affected?',
      'Median',
      'Mean',
      'The middle position is less sensitive to one extreme value.',
    ),
    (
      'A chart uses only red and green to show outcomes. What improves it?',
      'Add text or symbols',
      'Make the colours brighter',
      'Labels make the meaning independent of colour.',
    ),
    (
      'A form loses work when a field is invalid. What should change?',
      'Keep the draft and mark the field',
      'Reset the entire form',
      'Preserving valid answers reduces repeat work.',
    ),
  ];
  final scores = [0, 0];
  late List<int> order;
  late List<bool> flips;
  int round = 0;
  bool? correct;
  bool handoff = true;
  @override
  void initState() {
    super.initState();
    reset();
  }

  void reset() {
    final pairs = [0, 1, 2, 3]..shuffle();
    order = [
      for (final p in pairs.take(3)) ...([2 * p, 2 * p + 1]..shuffle()),
    ];
    flips = [true, false, true, false, true, false]..shuffle();
    scores.fillRange(0, 2, 0);
    round = 0;
    handoff = true;
    correct = null;
  }

  @override
  Widget build(BuildContext context) {
    final end = round == order.length;
    final team = round % 2;
    final name = team == 0 ? 'Mint' : 'Peach';
    final q = questions[order[end ? 0 : round]];
    final colour = team == 0
        ? const Color(0xffa3f2d6)
        : const Color(0xffffc4aa);
    return Scaffold(
      appBar: AppBar(title: const Text('Skill battle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            LinearProgressIndicator(
              value: (round + (correct == null ? 0 : 1)) / order.length,
            ),
            const SizedBox(height: 22),
            Center(
              child: Text(
                'Mint  ${scores.first}    •    ${scores.last}  Peach',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                color: colour,
              ),
              padding: const EdgeInsets.all(24),
              child: DefaultTextStyle(
                style: const TextStyle(
                  color: Color(0xff1a1643),
                  fontSize: 18,
                  height: 1.35,
                ),
                child: Column(
                  children: [
                    CustomPaint(
                      size: const Size.square(104),
                      painter: XubiPainter(round),
                    ),
                    Text(
                      end
                          ? (scores.first == scores.last
                                ? 'A perfect draw!'
                                : '${scores.first > scores.last ? "Mint" : "Peach"} wins!')
                          : 'Team $name  ·  ${round + 1} / 6',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 23,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      end
                          ? 'Swap one idea you learned. These scores stay in this round.'
                          : handoff
                          ? (round == 0
                                ? 'Two players or two campus teams. Take turns on one phone. One point per correct answer. Mint goes first.'
                                : 'Pass the phone to Team $name.')
                          : q.$1,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (end)
              FilledButton(
                onPressed: () => setState(reset),
                child: const Text('Play again'),
              )
            else if (handoff)
              FilledButton(
                onPressed: () => setState(() => handoff = false),
                child: Text('Ready, Team $name'),
              )
            else if (correct == null)
              for (final right in [flips[round], !flips[round]])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton(
                    onPressed: () {
                      if (correct != null) return;
                      setState(() {
                        correct = right;
                        if (right) scores[team]++;
                      });
                    },
                    child: Text(
                      right ? q.$2 : q.$3,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
            else ...[
              Text(
                correct! ? 'Nice work! +1' : 'Try this approach',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text('${q.$2}. ${q.$4}'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => setState(() {
                  round++;
                  handoff = true;
                  correct = null;
                }),
                child: Text(round == 5 ? 'See results' : 'Next turn'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
