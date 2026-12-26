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
      const bool.fromEnvironment('XCH_ADMOB', defaultValue: false);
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
    return Column(
      children: [
        if (privacy)
          TextButton(
            onPressed: () async {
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
            },
            child: const Text('Ad privacy options'),
          ),
        if (ready && ad != null)
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 320) return const SizedBox.shrink();
              return Column(
                children: [
                  Row(
                    children: [
                      const Text('Advertisement'),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Dismiss ad',
                        onPressed: widget.onDismiss,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(width: 320, height: 50, child: AdWidget(ad: ad!)),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
      ],
    );
  }
}
