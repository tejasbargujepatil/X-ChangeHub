import 'package:flutter/material.dart';
import '../../services/growth.dart';
import '../xubi_tour.dart';

class Campus extends StatefulWidget {
  const Campus(this.call, {super.key, this.admin = false, this.practice});
  final Future<Data> Function(Data) call;
  final bool admin;
  final WidgetBuilder? practice;
  @override
  State<Campus> createState() => _Campus();
}

class _Campus extends State<Campus> {
  final input = TextEditingController();
  bool busy = false;
  Data? data;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> load([String op = 'board']) async {
    if (busy) return;
    final text = input.text.trim();
    if (op == 'join' &&
        !RegExp(r'^[A-F0-9]{12}$').hasMatch(text.toUpperCase())) {
      setState(() => error = 'Enter the 12-character campus code.');
      return;
    }
    if (op == 'create' && text.length < 3) {
      setState(() => error = 'Use at least three characters.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final next = await widget.call({
        if (!widget.admin) 'op': op,
        if (op == 'join') 'code': text.toUpperCase(),
        if (op == 'create') 'title': text,
      });
      if (!mounted) return;
      if (next['invalid'] == true) {
        error = 'Unknown campus code. Check with your organiser.';
        return;
      }
      data = next;
      if (op != 'board') input.clear();
    } catch (e) {
      error = e is HubError
          ? e.message
          : 'Could not update campuses. Check your connection and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final admin = widget.admin;
    final mine = data?['mine'];
    final rows = List<Data>.from(data?[admin ? 'sites' : 'leaders'] ?? []);
    final place = rows.indexWhere((r) => r['title'] == mine);
    final score = place < 0 ? null : rows[place]['score'] as int;
    final goal = score == null
        ? 0
        : score < 10
        ? 10
        : score < 25
        ? 25
        : score < 50
        ? 50
        : ((score ~/ 50) + 1) * 50;
    return Scaffold(
      appBar: AppBar(
        title: Text(admin ? 'Manage campuses' : 'Campus league'),
        actions: [
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(c).colorScheme.error),
              ),
            if (data != null) ...[
              if (!admin)
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xffd6f9e9),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const CustomPaint(
                        size: Size.square(86),
                        painter: XubiPainter(1),
                      ),
                      Text(
                        mine ?? 'Show up for your campus',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          color: Color(0xff152842),
                        ),
                      ),
                      if (mine != null)
                        Text(
                          '${data!["days"]} / 7 practice days',
                          style: const TextStyle(
                            color: Color(0xff175a55),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      const Text(
                        'Solve a quiz or challenge, finish a lesson or complete an exchange. Each day counts once. Only team totals appear after five people join.',
                        style: TextStyle(color: Color(0xff152842)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if (!admin && mine != null) ...[
                Text(
                  'Campus relay · Last 7 days',
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                if (score != null) ...[
                  Text(
                    'Rank ${rows.indexWhere((r) => r["score"] == score) + 1}  ·  $score / $goal team days',
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: score / goal,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${goal - score} more team days to reach $goal. Invite a classmate to solve a challenge today.',
                  ),
                ] else
                  const Text(
                    'Team totals appear in the top 20 once five members join.',
                  ),
                if (widget.practice != null)
                  FilledButton.icon(
                    icon: const Icon(Icons.groups),
                    label: const Text('Take a team challenge'),
                    onPressed: busy
                        ? null
                        : () async {
                            await Navigator.push(
                              c,
                              MaterialPageRoute(builder: widget.practice!),
                            );
                            if (mounted) await load();
                          },
                  ),
              ],
              if (admin || mine == null) ...[
                TextField(
                  controller: input,
                  enabled: !busy,
                  maxLength: admin ? 80 : 12,
                  decoration: InputDecoration(
                    labelText: admin
                        ? 'College name'
                        : 'Campus invitation code',
                  ),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => load(admin ? 'create' : 'join'),
                  child: Text(admin ? 'Create campus' : 'Join campus'),
                ),
              ] else
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final ok = await showDialog<bool>(
                            context: c,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Leave campus?'),
                              content: const Text(
                                'Your contribution will be removed. Rejoining starts a new record.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Stay'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Leave'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && mounted) await load('leave');
                        },
                  child: const Text('Leave campus'),
                ),
              const SizedBox(height: 16),
              Text(
                admin ? 'Invitation codes' : 'Top campuses · Last 7 days',
                style: Theme.of(c).textTheme.titleLarge,
              ),
              if (rows.isEmpty)
                Text(
                  admin
                      ? 'Create a campus to get a code.'
                      : 'No qualifying campuses yet.',
                ),
              for (final (index, row) in rows.indexed)
                Card(
                  child: ListTile(
                    selected: !admin && row['title'] == mine,
                    leading: CircleAvatar(
                      child: Text(
                        '${admin ? index + 1 : rows.indexWhere((r) => r["score"] == row["score"]) + 1}',
                      ),
                    ),
                    title: Text(row['title']),
                    subtitle: admin
                        ? SelectableText(row['code'])
                        : Text('${row["score"]} practice days'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
