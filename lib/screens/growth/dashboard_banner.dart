import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class DashboardBanner extends StatefulWidget {
  const DashboardBanner({super.key, required this.onDismiss});
  final VoidCallback onDismiss;
  static bool get enabled =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      const bool.fromEnvironment('XCH_ADMOB', defaultValue: kReleaseMode);
  static const unit = kReleaseMode && const bool.fromEnvironment('XCH_LIVE_ADS')
      ? 'ca-app-pub-7287062357887439/7045632216'
      : 'ca-app-pub-3940256099942544/6300978111';
  @override
  State<DashboardBanner> createState() => _BannerState();
}

class _BannerState extends State<DashboardBanner> {
  static Future<void>? consent;
  BannerAd? ad;
  bool ready = false, privacy = false;
  static Future<void> updateConsent() async {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired(
            (_) => done.complete(),
          );
        } catch (_) {
          if (!done.isCompleted) done.complete();
        }
      },
      (_) => done.complete(),
    );
    await done.future.timeout(const Duration(seconds: 45));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<void> load() async {
    try {
      await (consent ??= updateConsent().onError((e, stack) {
        consent = null;
        throw e!;
      }));
      final info = ConsentInformation.instance;
      final required = await info.getPrivacyOptionsRequirementStatus();
      if (!mounted) return;
      setState(
        () => privacy = required == PrivacyOptionsRequirementStatus.required,
      );
      if (!await info.canRequestAds() || !mounted) return;
      await MobileAds.instance.initialize();
      if (!mounted) return;
      final banner = BannerAd(
        adUnitId: DashboardBanner.unit,
        size: AdSize.banner,
        request: const AdRequest(nonPersonalizedAds: true),
        listener: BannerAdListener(
          onAdLoaded: (a) {
            if (mounted && identical(ad, a)) setState(() => ready = true);
          },
          onAdFailedToLoad: (a, e) {
            if (identical(ad, a)) {
              if (mounted) setState(() => ready = false);
              ad = null;
              a.dispose();
            }
          },
        ),
      );
      ad = banner;
      await banner.load();
    } catch (_) {
      ad?.dispose();
      ad = null;
    }
  }

  @override
  void dispose() {
    ad?.dispose();
    ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BannerStrip(
      onDismiss: widget.onDismiss,
      privacy: privacy
          ? () async {
              final old = ad;
              setState(() {
                ready = false;
                ad = null;
              });
              await old?.dispose();
              if (!mounted) return;
              await ConsentForm.showPrivacyOptionsForm((_) {
                if (mounted) load();
              });
            }
          : null,
      creative: ready && ad != null ? AdWidget(ad: ad!) : null,
    );
  }
}

// Leave rotation to the ad unit's refresh settings. Never slide or crop an ad.
class BannerStrip extends StatelessWidget {
  const BannerStrip({
    super.key,
    required this.creative,
    required this.onDismiss,
    this.privacy,
  });
  final Widget? creative;
  final VoidCallback onDismiss;
  final VoidCallback? privacy;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final show = creative != null && c.maxWidth >= 320;
      if (!show && privacy == null) return const SizedBox.shrink();
      final options = privacy == null
          ? null
          : IconButton(
              tooltip: 'Ad privacy options',
              onPressed: privacy,
              icon: const Icon(Icons.privacy_tip_outlined, size: 18),
            );
      if (!show) return Align(alignment: Alignment.centerRight, child: options);
      final controls = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (options != null) options,
          IconButton(
            tooltip: 'Dismiss ad',
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      );
      final banner = SizedBox(width: 320, height: 50, child: creative);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: c.maxWidth >= 320 + 24 + (privacy == null ? 48 : 96)
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [banner, const SizedBox(width: 24), controls],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Advertisement',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      controls,
                    ],
                  ),
                  const SizedBox(height: 8),
                  banner,
                ],
              ),
      );
    },
  );
}
