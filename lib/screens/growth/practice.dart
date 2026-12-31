import 'interview_voice.dart';
import '../../services/growth.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Practice extends StatefulWidget {
  const Practice(
    this.uid, {
    this.exchange,
    this.hub,
    this.placement = false,
    this.skill = '',
    super.key,
  });
  final Growth? hub;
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
  bool voice = true, custom = false, started = false;
  String? feedback, followUp;
  String original = "";
  int attempt = 0;
  static const topics = {
    'Python': 'How would you use a loop to count votes?',
    'UI design':
        'A student cannot find the sign-up button. What would you change first?',
    'English': 'Introduce yourself to a new teammate in two sentences.',
    'SQL':
        'Two students have the same name. How would you tell their records apart?',
    'Cloud':
        'Your app gets a sudden rush of visitors. What would you check first?',
    'Public speaking': 'Pitch a campus event to a friend in twenty seconds.',
  };
  String question() {
    final skill = topic.text.trim();
    if (widget.placement)
      return [
        'Which skill would you need for a $skill role? Give one project example.',
        'What small task could prove that skill? How would you test it?',
        'What happened when you tried it? What would you change?',
        'Imagine I am hiring for $skill. Tell me about one decision you made.',
        'Give me one CV bullet about your contribution and a result.',
      ][step];
    if (step == 0)
      return topics[skill] ??
          'How would you explain $skill to a beginner? Give me one example.';
    return step == 1
        ? 'Where else could you use $skill? Give a different example.'
        : 'What is one mistake people make with $skill? How would you fix it?';
  }

  void begin(String choice) {
    if (choice.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      topic.text = choice.trim();
      started = true;
      error = null;
    });
  }

  Future<void> submit(String prompt, {bool coach = false}) async {
    if (busy) return;
    final draft = answer.text.trim();
    if (draft.isEmpty || topic.text.trim().isEmpty) {
      setState(() => error = 'Choose a topic and give an answer.');
      return;
    }
    if (!coach) {
      await save([
        ...notes,
        followUp == null ? draft : '$original\n\n$followUp\n$draft',
      ]);
      return;
    }
    final hub = widget.hub!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (hub.owner != widget.uid) throw HubError('Sign in again to practise.');
      final context = followUp == null
          ? ''
          : ' Earlier answer: ${String.fromCharCodes(original.runes.take(250))}.';
      final request =
          'Speak as Xubi, a friendly tutor. In the language of the answer, give one specific observation and one actionable change in under 45 words. Correct factual errors. End with one short follow-up to try. No markdown. Question: $prompt$context Answer: $draft';
      if (request.length > 1800)
        throw HubError('Shorten the answer slightly or save it without AI.');
      final result = await hub.request('mentor', {
        'kind': 'chat',
        'debrief': true,
        'text': request,
        'consent': true,
      });
      if (!mounted || hub.owner != widget.uid) return;
      final pairs = List<Data>.from(result['history'] ?? []);
      final reply =
          pairs.lastWhere((p) => p['ask'] == request)['answer'] as String;
      if (reply.trim().isEmpty) throw const FormatException();
      setState(() => feedback = reply);
    } catch (e) {
      if (mounted)
        setState(
          () => error = e is HubError
              ? e.message
              : 'Xubi could not reply. Retry or save without AI.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget practiceView(List<(String, String, String)> prompts) {
    final job = widget.placement;
    final end = step == prompts.length;
    final titles = job
        ? [
            'Find a skill',
            'Plan a test',
            'Check the result',
            'Pitch your project',
            'Make a CV bullet',
          ]
        : ['Explain it', 'Apply it', 'Spot a mistake'];
    final picks = job
        ? [
            'Developer',
            'Data analyst',
            'Designer',
            'Cloud engineer',
            'Marketing intern',
          ]
        : topics.keys;
    final savedJob = prefs.getStringList('placement.v1.${widget.uid}') ?? [];
    final current = end ? '' : followUp ?? question();
    final showPicker = !started && step == 0;
    void retry() {
      setState(() {
        attempt++;
        feedback = null;
        error = null;
        answer.clear();
      });
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        if (!job && !started)
          Card(
            child: ListTile(
              leading: const Icon(Icons.work_outline),
              title: const Text('Job prep'),
              subtitle: Text(
                savedJob.length > 1
                    ? '${savedJob.first} · ${savedJob.length - 1}/5 saved'
                    : 'Turn a project into a pitch and a CV bullet.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        Practice(widget.uid, hub: widget.hub, placement: true),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ),
        if (showPicker) ...[
          const SizedBox(height: 16),
          Text(
            job ? 'Pick a target role' : 'What do you want to try?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            job
                ? 'Five short steps. Stop after any one.'
                : 'One question. Answer aloud or type.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pick in picks)
                ActionChip(label: Text(pick), onPressed: () => begin(pick)),
              ActionChip(
                label: const Text('Other'),
                onPressed: () => setState(() => custom = true),
              ),
            ],
          ),
          if (custom) ...[
            TextField(
              controller: topic,
              maxLength: 70,
              decoration: InputDecoration(
                labelText: job ? 'Target role' : 'Your topic',
              ),
              onSubmitted: begin,
            ),
            FilledButton(
              onPressed: () => begin(topic.text),
              child: const Text('Start'),
            ),
          ],
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Read questions aloud'),
            value: voice,
            onChanged: (v) => setState(() => voice = v),
          ),
        ] else if (!end && !started) ...[
          ListTile(
            title: Text(topic.text),
            subtitle: Text('$step of ${prompts.length} saved on this device'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow),
            onPressed: () => begin(topic.text),
            label: Text('Continue · ${titles[step]}'),
          ),
          TextButton(
            onPressed: () {
              voice = false;
              begin(topic.text);
            },
            child: const Text('Continue with text'),
          ),
        ] else if (!end) ...[
          LinearProgressIndicator(value: step / prompts.length),
          const SizedBox(height: 12),
          Text('${topic.text} · ${step + 1}/${prompts.length}'),
          Text(
            followUp == null ? titles[step] : 'Follow-up',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (step == 0 && !busy)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Change topic'),
                onPressed: () async {
                  if (answer.text.isNotEmpty) {
                    final change = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Discard this draft?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Keep practising'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Discard'),
                          ),
                        ],
                      ),
                    );
                    if (!mounted || change != true) return;
                  }
                  setState(() {
                    started = false;
                    topic.clear();
                    answer.clear();
                    feedback = null;
                    followUp = null;
                    original = '';
                    error = null;
                    custom = false;
                  });
                },
              ),
            ),
          const SizedBox(height: 8),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (feedback != null) ...[
            if (voice)
              VoiceTurn(
                key: ValueKey('review-$step-$attempt'),
                question: feedback!,
                answer: answer,
                busy: false,
                playbackOnly: true,
                onType: () {},
                onSubmit: () {},
              )
            else
              SelectableText(feedback!),
            FilledButton(
              onPressed: busy ? null : () => submit(current),
              child: const Text('Save answer'),
            ),
            if (followUp == null && feedback!.contains('?'))
              OutlinedButton.icon(
                icon: const Icon(Icons.reply),
                label: const Text('Answer follow-up'),
                onPressed: busy
                    ? null
                    : () {
                        final question = RegExp(
                          r'[^.!?\n]+[?]',
                        ).allMatches(feedback!).lastOrNull;
                        if (question == null) return;
                        original = answer.text.trim();
                        followUp = question[0]!.trim();
                        retry();
                      },
              ),
            TextButton(
              onPressed: busy ? null : retry,
              child: const Text('Try again'),
            ),
          ] else ...[
            const Text(
              'Ask Xubi sends and saves your answer in mentor chat and uses tokens.',
            ),
            if (voice) ...[
              VoiceTurn(
                key: ValueKey('round-$step-$attempt'),
                question: current,
                answer: answer,
                busy: busy,
                submitLabel: 'Ask Xubi',
                onType: () => setState(() => voice = false),
                onLocalSave: () => submit(current),
                onSubmit: () => submit(current, coach: true),
              ),
              const Text('Speech may be processed online.'),
            ] else ...[
              Text(current, style: Theme.of(context).textTheme.titleMedium),
              TextField(
                controller: answer,
                enabled: !busy,
                minLines: 2,
                maxLines: 6,
                maxLength: 1500,
                decoration: const InputDecoration(labelText: 'Your answer'),
              ),
              FilledButton(
                onPressed: busy ? null : () => submit(current, coach: true),
                child: const Text('Ask Xubi'),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => submit(current),
                child: const Text('Save without AI'),
              ),
              TextButton(
                onPressed: busy ? null : () => setState(() => voice = true),
                child: const Text('Use voice'),
              ),
            ],
            ExpansionTile(
              title: const Text('Need a hint?'),
              children: [Text(prompts[step].$3)],
            ),
          ],
        ] else ...[
          const Icon(Icons.emoji_events_rounded, size: 56, color: Colors.amber),
          Text(
            job ? 'Your job prep notes' : 'Practice complete',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (job) SelectableText(notes.last),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(job ? 'Copy CV bullet' : 'Copy answers'),
            onPressed: () => Clipboard.setData(
              ClipboardData(text: job ? notes.last : notes.join('\n')),
            ),
          ),
        ],
        if (!started && notes.isNotEmpty) ...[
          for (int i = 0; i < notes.length; i++)
            ExpansionTile(
              title: Text(titles[i]),
              children: [SelectableText(notes[i])],
            ),
          if (error != null) Text(error!),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Clear these local answers?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true && mounted) await save([]);
                  },
            child: const Text('Start a different topic'),
          ),
        ],
      ],
    );
  }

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
      if (saved.isEmpty || saved.length > (widget.placement ? 6 : 4))
        throw const FormatException();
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
          feedback = null;
          started = false;
          followUp = null;
          original = '';
          custom = false;
          attempt++;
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
              ? 'Job prep'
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
          : widget.hub != null && !paired
          ? practiceView(prompts)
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
