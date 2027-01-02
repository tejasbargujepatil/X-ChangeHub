import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/growth.dart';
import 'membership.dart';
import 'dashboard_banner.dart';

class SponsorSlot extends StatefulWidget {
  const SponsorSlot(this.h, {super.key, this.active = true});
  final bool active;
  final Growth h;
  @override
  State<SponsorSlot> createState() => _Slot();
}

class _Slot extends State<SponsorSlot> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  bool hidden = false;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final h = widget.h;
    if (!widget.active ||
        ModalRoute.isCurrentOf(context) == false ||
        hidden ||
        h.demo ||
        h.guest ||
        !h.loaded ||
        h.error != null ||
        h.data['premium'] != false)
      return const SizedBox.shrink();
    if (DashboardBanner.enabled) {
      return DashboardBanner(onDismiss: () => setState(() => hidden = true));
    }
    final offer = h.data['sponsor'];
    final url = offer is Data && offer['url'] is String
        ? Uri.tryParse(offer['url'])
        : null;
    final external =
        url != null &&
        url.scheme == 'https' &&
        url.host.isNotEmpty &&
        url.userInfo.isEmpty &&
        offer['brand'] is String &&
        offer['headline'] is String;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card.outlined(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      external
                          ? 'Sponsored · ${offer["brand"]}'
                          : 'Ad · XChangeHub',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dismiss ad',
                    onPressed: () => setState(() => hidden = true),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              Text(
                external
                    ? offer['headline']
                    : 'Practise without the daily video limit with Premium.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextButton.icon(
                icon: Icon(
                  external
                      ? Icons.open_in_new
                      : Icons.workspace_premium_outlined,
                ),
                label: Text(external ? 'Visit ${url.host}' : 'Explore Premium'),
                onPressed: () async {
                  if (!external) {
                    showPlan(context, h);
                    return;
                  }
                  try {
                    if (await launchUrl(
                      url,
                      mode: LaunchMode.externalApplication,
                    ))
                      return;
                  } catch (_) {}
                  if (context.mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Unable to open the sponsor website.'),
                      ),
                    );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
