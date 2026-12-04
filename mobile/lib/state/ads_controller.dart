import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../data/api_client.dart';
import '../data/ad_policy.dart';

/// Preparation only. Release builds cannot initialize or request Google ads.
/// No screen is approved yet; callers must supply reviewed content metadata.
class AdsController extends ChangeNotifier {
  AdsController(this.api) {
    _instances.add(this);
  }
  static final _instances = <AdsController>{};
  static void deactivateAll() {
    for (final controller in _instances.toList()) {
      controller.deactivate();
    }
  }

  final ApiClient api;
  static const productionEnabled = false;
  static const testBuild = bool.fromEnvironment('ENABLE_ADMOB_TESTS');
  AdEligibility? _screen;
  BannerAd? banner;
  bool _consent = false,
      _loaded = false,
      _remoteEnabled = false,
      _disposed = false;
  bool get visible =>
      !_disposed &&
      _screen?.allowed == true &&
      _remoteEnabled &&
      _consent &&
      _loaded;
  Timer? _refresh, _expiry;
  int _generation = 0;

  Future<void> setScreen(AdEligibility? screen) async {
    try {
      await _activateScreen(screen);
    } catch (_) {
      // Provider/platform errors must leave the reader usable and ad-free.
      if (!_disposed) deactivate();
    }
  }

  Future<void> _activateScreen(AdEligibility? screen) async {
    deactivate();
    _screen = screen;
    // Never contact an ad provider on unsupported platforms or blocked screens.
    if (kIsWeb ||
        kReleaseMode ||
        !testBuild ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform) ||
        screen?.allowed != true) {
      return;
    }
    final generation = _generation;
    if (!await _readRemote(generation) ||
        generation != _generation ||
        _disposed) {
      return;
    }
    final consent = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (!consent.isCompleted) consent.complete();
        });
      },
      (error) {
        if (!consent.isCompleted) consent.complete();
      },
    );
    try {
      await consent.future.timeout(const Duration(seconds: 30));
    } catch (_) {
      return;
    }
    if (generation != _generation || _disposed || !_remoteEnabled) return;
    _consent = await ConsentInformation.instance.canRequestAds();
    if (!_consent || generation != _generation || !_remoteEnabled) return;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
    );
    await MobileAds.instance.initialize();
    if (generation != _generation || _disposed || !_remoteEnabled) return;
    final ad = BannerAd(
      size: AdSize.banner,
      adUnitId: defaultTargetPlatform == TargetPlatform.android
          ? 'ca-app-pub-3940256099942544/6300978111'
          : 'ca-app-pub-3940256099942544/2934735716',
      // No content URL, keywords, notebook text, identifiers or religious history.
      request: const AdRequest(nonPersonalizedAds: true),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (generation != _generation || _disposed || !_remoteEnabled) {
            ad.dispose();
            return;
          }
          _loaded = true;
          notifyListeners();
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (identical(banner, ad)) {
            banner = null;
            _loaded = false;
            if (!_disposed) notifyListeners();
          }
        },
      ),
    );
    banner = ad;
    await ad.load();
    if (generation != _generation || _disposed || !_remoteEnabled) return;
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!await _readRemote(generation) && generation == _generation) {
        deactivate();
      }
    });
  }

  Future<bool> _readRemote(int generation) async {
    try {
      final config = await api.get('/api/ads/config');
      if (_disposed || generation != _generation) return false;
      _remoteEnabled =
          config['disabled'] == false &&
          config['testEnabled'] == true &&
          config['productionEnabled'] == false;
      _expiry?.cancel();
      _expiry = Timer(const Duration(seconds: 60), deactivate);
      return _remoteEnabled;
    } catch (_) {
      if (generation == _generation) _remoteEnabled = false;
      return false;
    }
  }

  /// Call synchronously on route/tab/language changes, personal content, loading
  /// states, and application backgrounding before showing the next screen.
  void deactivate() {
    _generation++;
    _refresh?.cancel();
    _expiry?.cancel();
    banner?.dispose();
    banner = null;
    _loaded = false;
    _remoteEnabled = false;
    _consent = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _instances.remove(this);
    _disposed = true;
    deactivate();
    super.dispose();
  }
}
