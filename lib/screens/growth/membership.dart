import '../../core/design_system/light.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/growth.dart';
import 'learn.dart' show SupportInbox;

String expiry(Growth h) => DateFormat.yMMMd().add_jm().format(
  DateTime.fromMillisecondsSinceEpoch(h.data['expires']),
);
void showPlan(BuildContext c, Growth h) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => Membership(h)));

class PlanCard extends StatelessWidget {
  const PlanCard(this.h, {super.key});
  final Growth h;
  @override
  Widget build(BuildContext context) {
    if (h.demo || h.guest) return const SizedBox.shrink();
    final active = h.premium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Material(
        color: active ? const Color(0xffb5f3de) : const Color(0xffffe4aa),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => showPlan(context, h),
          textColor: Colors.black87,
          iconColor: Colors.black87,
          leading: const Icon(Icons.workspace_premium_rounded, size: 32),
          title: Text(
            active
                ? 'Premium active'
                : !h.loaded || h.error != null
                ? 'Check membership'
                : 'Free plan · Upgrade',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: active
              ? Text('Until ${expiry(h)}')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Premium · ₹499 for 30 days'),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      onPressed: () => showPlan(context, h),
                      icon: const Icon(Icons.workspace_premium_rounded),
                      label: const Text('Get Premium'),
                    ),
                  ],
                ),
          trailing: active ? const Icon(Icons.arrow_forward_rounded) : null,
          isThreeLine: !active,
        ),
      ),
    );
  }
}

class Membership extends StatelessWidget {
  const Membership(this.h, {super.key});
  final Growth h;
  @override
  Widget build(BuildContext context) {
    final billing = h.billing;
    return Scaffold(
      appBar: AppBar(title: const Text('Your membership')),
      body: AmbientLight(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListenableBuilder(
                listenable: Listenable.merge([h, billing]),
                builder: (c, _) {
                  final active = h.premium;
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: const LinearGradient(
                            colors: [Color(0xff251851), Color(0xff5733bb)],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              size: 44,
                              color: Color(0xffffd485),
                            ),
                            Text(
                              active ? 'Premium active' : 'XChangeHub Premium',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 24,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              active
                                  ? 'Expires ${expiry(h)}'
                                  : '₹499 / 30 days',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                              ),
                            ),
                            const Text(
                              'Prepaid · No automatic renewal',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!active) ...[
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.record_voice_over_rounded),
                          title: Text('Unlimited standard AI interviews'),
                          subtitle: Text(
                            'Practise each round, review feedback and try again. Advanced simulations and human sessions cost extra.',
                          ),
                        ),
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.video_call_rounded),
                          title: Text('Unlimited peer video time'),
                          subtitle: Text('Free includes 15 minutes each day.'),
                        ),
                      ],
                      if (h.error != null)
                        const Text('Membership could not be refreshed.')
                      else if (!active && billing.available)
                        FilledButton(
                          onPressed: billing.busy ? null : billing.buy,
                          child: Text(
                            'Buy Premium · ₹499 via ${kIsWeb ? "Razorpay" : "Google Play"}',
                          ),
                        )
                      else if (!active)
                        Text(billing.unavailableReason),
                      if (billing.status != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(billing.status!),
                        ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: billing.busy ? null : billing.check,
                            child: const Text('Check purchases'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (_) => SupportInbox(h, payments: true),
                              ),
                            ),
                            child: const Text('Payment history'),
                          ),
                        ],
                      ),
                      for (final group in [
                        (
                          'Free',
                          [
                            'Peer exchange and marketplace',
                            '15 minutes of video daily',
                            'Limited AI chat, quizzes and challenges',
                            'Public events and group activities',
                          ],
                        ),
                        (
                          'Premium includes Free, plus',
                          [
                            'Unlimited study time',
                            'Higher AI limits and a personal career path',
                            'Portfolio practice and unlimited standard AI interviews',
                            'Professional network and learning resources',
                            'Premium events and priority support',
                          ],
                        ),
                      ]) ...[
                        const SizedBox(height: 14),
                        ExpansionTile(
                          title: Text(group.$1),
                          subtitle: Text(
                            group.$1 == 'Free'
                                ? '15 min video daily'
                                : 'Unlimited study time',
                          ),
                          children: [
                            for (final line in group.$2)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Row(
                                  children: [
                                    Icon(
                                      group.$1 == 'Free' || active
                                          ? Icons.check_circle_outline
                                          : Icons.lock_outline,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(line)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
