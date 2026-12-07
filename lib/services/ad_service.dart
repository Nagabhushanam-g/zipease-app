import 'package:google_mobile_ads/google_mobile_ads.dart';

/// CI APKs use public test units. Play bundles MUST be explicitly built with
/// the publisher's live ad unit IDs; the Play workflow checks both values.
class TestAds {
  static const playRelease = bool.fromEnvironment(
    'ZIPEASE_PLAY_RELEASE', defaultValue: false,
  );
  static const _liveBanner = String.fromEnvironment(
    'ZIPEASE_ADMOB_BANNER_ID', defaultValue: '',
  );
  static const _liveInterstitial = String.fromEnvironment(
    'ZIPEASE_ADMOB_INTERSTITIAL_ID', defaultValue: '',
  );
  static const androidAppId = 'ca-app-pub-3940256099942544~3347511713';
  static String get banner => playRelease
      ? _liveBanner
      : 'ca-app-pub-3940256099942544/6300978111';
  static String get interstitial => playRelease
      ? _liveInterstitial
      : 'ca-app-pub-3940256099942544/1033173712';
}

class InterstitialCoordinator {
  InterstitialAd? _loaded;
  int _successfulExports = 0;
  bool _loading = false;
  bool _disposed = false;
  bool _allowed = !TestAds.playRelease;

  void setAllowed(bool allowed) {
    _allowed = allowed;
    if (!allowed) {
      _loaded?.dispose();
      _loaded = null;
    }
  }

  void preload() {
    if (_loading || _loaded != null || _disposed || !_allowed) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: TestAds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          if (_disposed || !_allowed) { ad.dispose(); return; }
          _loaded = ad;
        },
        onAdFailedToLoad: (error) { _loading = false; },
      ),
    );
  }

  /// Only after successfully EXPORTING, and at most every fourth export.
  void onSuccessfulExport() {
    if (!_allowed) return;
    _successfulExports++;
    if (_successfulExports % 4 != 0) return;
    final ad = _loaded;
    if (ad == null || _disposed) return;
    _loaded = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) { ad.dispose(); preload(); },
      onAdFailedToShowFullScreenContent: (ad, error) { ad.dispose(); preload(); },
    );
    ad.show();
  }

  void dispose() {
    _disposed = true;
    _loaded?.dispose();
    _loaded = null;
  }
}
