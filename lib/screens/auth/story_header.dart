import 'package:flutter/material.dart';
import '../xubi_tour.dart';

class StoryHeader extends StatelessWidget {
  const StoryHeader(this.page, this.name, this.goal, {super.key});
  final int page;
  final String name, goal;
  @override
  Widget build(BuildContext context) {
    final lines = [
      (
        'Meet Xubi',
        'I’m Xubi, your guide. A future study partner is looking for you. What should I call you?',
      ),
      (
        'Your first quest',
        'Hi $name! Imagine it’s a month from now. What new skill would you love to show a friend?',
      ),
      (
        'Your turn to teach',
        'Someone can help you with $goal. What could you show them in return? Even a small skill counts.',
      ),
      (
        'Your introduction',
        'Here’s how your study partner will meet you. Edit your public profile before we go.',
      ),
      (
        'Ready for your first swap?',
        'Your profile is ready, $name. Add your private sign-in details to join XChangeHub.',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (int i = 0; i < 5; i++)
              Expanded(
                child: Container(
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i <= page
                        ? const Color(0xff7453ec)
                        : Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: Container(
            key: ValueKey(page),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const [
                Color(0xffdcd6ff),
                Color(0xffb6f2e2),
                Color(0xffffd6ba),
                Color(0xffffe190),
                Color(0xffc7e5ff),
              ][page],
              borderRadius: BorderRadius.circular(28),
            ),
            child: DefaultTextStyle(
              style: const TextStyle(
                color: Color(0xff211b40),
                fontSize: 16,
                height: 1.35,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'CHAPTER 0${page + 1} / 05',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 1.3,
                          ),
                        ),
                      ),
                      CustomPaint(
                        size: const Size.square(92),
                        painter: XubiPainter(page),
                      ),
                    ],
                  ),
                  Text(
                    lines[page].$1,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(lines[page].$2),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
