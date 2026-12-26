import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/growth.dart';

class Referrals extends StatefulWidget {
  const Referrals(this.h, {super.key});
  final Growth h;
  @override
  State<Referrals> createState() => _Referrals();
}

class _Referrals extends State<Referrals> {
  final input = TextEditingController();
  Data? data;
  bool busy = false;
  String? note;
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

  Future<void> load({bool claim = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      note = null;
    });
    try {
      final Data response = await widget.h.request('invite', {
        if (claim) 'code': input.text.trim().toUpperCase(),
      });
      if (!mounted) return;
      data = response;
      if (claim) {
        note = response['claimed'] == true
            ? 'You both earned 25 points!'
            : 'Check the code and complete a skill challenge first.';
        if (response['claimed'] == true) await widget.h.load();
      }
    } catch (_) {
      note =
          'Verify your email and retry. If you already verified it, sign in again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Invite a learning partner')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.diversity_3_rounded, size: 50),
        Text(
          'Learn together, earn 25 points each',
          style: Theme.of(c).textTheme.headlineSmall,
        ),
        const Text(
          'Your friend has 7 days from joining to verify their email, finish a skill challenge and enter your code here. One code per new account.',
        ),
        if (busy) const LinearProgressIndicator(),
        if (data != null) ...[
          Card(
            child: ListTile(
              title: SelectableText(data!['code']),
              subtitle: Text('${data!["count"]} successful invites'),
            ),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('Share invitation'),
            onPressed: () {
              final box = c.findRenderObject() as RenderBox;
              Share.share(
                'Join me at https://app.xchangehub.in and complete a skill challenge. Enter ${data!["code"]} in Learning Hub → Invite a friend within 7 days to earn 25 points each.',
                sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
              );
            },
          ),
          if (data!['eligible'] == true) ...[
            const SizedBox(height: 20),
            TextField(
              controller: input,
              maxLength: 12,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Friend’s code'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => load(claim: true),
              child: const Text('Claim points'),
            ),
          ],
        ] else if (!busy)
          TextButton(onPressed: load, child: const Text('Retry')),
        if (note != null) Text(note!),
      ],
    ),
  );
}
