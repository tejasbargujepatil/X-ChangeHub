import 'package:qr/qr.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
    if (kIsWeb) input.text = inviteCode(Uri.base) ?? '';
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
          OutlinedButton.icon(
            icon: const Icon(Icons.qr_code_2),
            label: const Text('Show campus QR'),
            onPressed: () => showDialog<void>(
              context: c,
              builder: (dialog) => AlertDialog(
                title: const Text('Scan to join'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomPaint(
                        size: const Size.square(210),
                        painter: _InviteQr(data!['code']),
                      ),
                      SelectableText(data!['code']),
                      const Text(
                        'Open Invite a friend in Learning Hub to claim your points.',
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('Share invitation'),
            onPressed: () {
              final box = c.findRenderObject() as RenderBox;
              Share.share(
                'Join me at ${inviteUrl(data!["code"])} and complete a skill challenge. Enter ${data!["code"]} in Learning Hub → Invite a friend within 7 days to earn 25 points each.',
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

String inviteUrl(String code) =>
    Uri.https('app.xchangehub.in', '/', {'invite': code}).toString();
String? inviteCode(Uri url) {
  final codes = url.queryParametersAll['invite'];
  if (codes == null ||
      codes.length != 1 ||
      !RegExp(r'^[A-Z0-9]{12}$').hasMatch(codes.single))
    return null;
  return codes.single;
}

class _InviteQr extends CustomPainter {
  _InviteQr(this.code);
  final String code;
  @override
  void paint(Canvas canvas, Size size) {
    final qr = QrImage(
      QrCode.fromData(
        data: inviteUrl(code),
        errorCorrectLevel: QrErrorCorrectLevel.M,
      ),
    );
    final step = size.shortestSide / (qr.moduleCount + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (int y = 0; y < qr.moduleCount; y++) {
      for (int x = 0; x < qr.moduleCount; x++) {
        if (qr.isDark(y, x))
          canvas.drawRect(
            Rect.fromLTWH((4 + x) * step, (4 + y) * step, step, step),
            ink,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_InviteQr oldDelegate) => code != oldDelegate.code;
}
