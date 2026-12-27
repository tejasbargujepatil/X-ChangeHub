import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Practice extends StatefulWidget {
  const Practice(
    this.uid, {
    this.exchange,
    this.placement = false,
    this.skill = '',
    super.key,
  });
  final bool placement;
  final String uid, skill;
  final String? exchange;
  @override
  State<Practice> createState() => _Practice();
}

class _Practice extends State<Practice> {
  final topic = TextEditingController();
  final answer = TextEditingController();
  late final keyName = widget.placement
      ? 'placement.v1.${widget.uid}'
      : 'practice.v1.${jsonEncode([widget.uid, widget.exchange])}';
  late SharedPreferences prefs;
  int step = 0;
  bool ready = false, busy = false, hint = false;
  List<String> notes = [];
  String? error;
  bool get paired => widget.exchange != null;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final saved = prefs.getStringList(keyName) ?? [widget.skill];
      topic.text = saved.first;
      notes = saved.skip(1).toList();
      step = notes.length;
      setState(() {
        ready = true;
        error = null;
      });
    } catch (_) {
      if (mounted) setState(() => error = 'Could not load this round.');
    }
  }

  @override
  void dispose() {
    topic.dispose();
    answer.dispose();
    super.dispose();
  }

  Future<void> save(List<String> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!await prefs.setStringList(keyName, [topic.text.trim(), ...next]))
        throw StateError('Storage unavailable');
      if (mounted)
        setState(() {
          step = next.length;
          notes = next;
          hint = false;
          answer.clear();
          error = null;
        });
    } catch (_) {
      if (mounted) setState(() => error = 'Could not save. Retry to continue.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prompts = widget.placement
        ? [
            (
              'Read the role',
              'Pick a job listing. Which required skill can you demonstrate and where is the gap?',
              'Compare one requirement with a real project. Leave out names and private information.',
            ),
            (
              'Build your proof',
              'Write a small task that tests the missing skill. What output would prove it works?',
              'Include one realistic constraint and a pass condition.',
            ),
            (
              'Show the result',
              'Do the task. Record the outcome and one thing you would change.',
              'Use a result you actually observed. A failed attempt can teach you something too.',
            ),
            (
              'Rehearse with a peer',
              'Explain your project aloud. What follow-up question did your partner ask?',
              'Try a 60-second story about the problem, your decision and the result.',
            ),
            (
              'Take the next step',
              'Write one honest CV bullet and choose your next application or practice date.',
              'Start with an action and describe your contribution without inventing numbers.',
            ),
          ]
        : [
            (
              paired ? 'Teach your partner' : 'Explain it simply',
              'Describe one idea without jargon.',
              'Start with an everyday comparison.',
            ),
            (
              paired ? 'Swap roles' : 'Try a new case',
              paired
                  ? 'Ask your partner to apply the idea to a new case. What happened?'
                  : 'Apply your idea to a different situation. What happened?',
              'Change one constraint and predict the result.',
            ),
            (
              'Spot the gap',
              paired
                  ? 'Compare your explanations. Which detail needs another try?'
                  : 'Check your example against a reference. What did you miss?',
              'Find a case where your explanation breaks.',
            ),
          ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.placement
              ? 'Placement sprint'
              : paired
              ? 'Partner practice'
              : 'Quick practice',
        ),
      ),
      body: !ready
          ? Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : TextButton(onPressed: load, child: Text('$error Retry')),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                LinearProgressIndicator(
                  value: step / prompts.length,
                  minHeight: 9,
                  borderRadius: BorderRadius.circular(9),
                ),
                const SizedBox(height: 14),
                Text('$step of ${prompts.length} rounds saved on this device'),
                if (!paired && step == 0)
                  TextField(
                    controller: topic,
                    enabled: !busy,
                    maxLength: 70,
                    decoration: InputDecoration(
                      labelText: widget.placement
                          ? 'Target role'
                          : 'Skill to practise',
                    ),
                  )
                else
                  Text(
                    topic.text,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                if (step < prompts.length) ...[
                  Card(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.psychology_alt_rounded, size: 40),
                          Text(
                            prompts[step].$1,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(prompts[step].$2),
                          TextButton(
                            onPressed: () => setState(() => hint = !hint),
                            child: Text(hint ? 'Hide hint' : 'Show hint'),
                          ),
                          if (hint) Text(prompts[step].$3),
                        ],
                      ),
                    ),
                  ),
                  TextField(
                    controller: answer,
                    enabled: !busy,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 600,
                    decoration: const InputDecoration(
                      labelText: 'Private reflection',
                    ),
                  ),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () {
                            if (topic.text.trim().isEmpty ||
                                answer.text.trim().length < 10) {
                              setState(
                                () => error = widget.placement
                                    ? 'Enter a role and at least 10 characters.'
                                    : 'Choose a skill and write at least 10 characters.',
                              );
                              return;
                            }
                            save([...notes, answer.text.trim()]);
                          },
                    child: Text(
                      step == prompts.length - 1
                          ? 'Finish and review'
                          : 'Save and continue',
                    ),
                  ),
                ] else ...[
                  const Text('Practice complete'),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy all reflections'),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: [topic.text, ...notes].join('\n')),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text(
                                  'Clear these notes and start again?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c),
                                    child: const Text('Keep notes'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Start again'),
                                  ),
                                ],
                              ),
                            );
                            if (yes == true && mounted) await save([]);
                          },
                    child: const Text('New round'),
                  ),
                ],
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                for (int i = 0; i < notes.length; i++)
                  ListTile(
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(prompts[i].$1),
                    subtitle: Text(notes[i]),
                  ),
              ],
            ),
    );
  }
}
