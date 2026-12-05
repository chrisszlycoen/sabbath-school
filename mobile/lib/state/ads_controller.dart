import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../data/api_client.dart';
import '../data/ad_policy.dart';

/// Normal release builds cannot request ads. The explicitly opted-in full-app
/// diagnostic can request only the Google sample IDs below.
class AdsController extends ChangeNotifier {
  AdsController(this.api, {this.deviceSample = false}) {
    _instances.add(this);
  }
  static final _instances = <AdsController>{};
  static void deactivateAll() {
    for (final controller in _instances.toList()) {
      controller.deactivate();
    }
  }

  final ApiClient api;
  final bool deviceSample;
  static const productionEnabled = false;
  static const testBuild = bool.fromEnvironment('ENABLE_ADMOB_TESTS');
  static const deviceTestBuild = bool.fromEnvironment(
    'ENABLE_ADMOB_DEVICE_TEST',
    defaultValue: true,
  );
  static bool _sampleAccepted = true;
  static bool get deviceSamplesAccepted => deviceTestBuild && _sampleAccepted;
  static void acceptDeviceSamples(bool accepted) {
    if (!deviceTestBuild) return;
    _sampleAccepted = accepted;
    deactivateAll();
  }

  bool get _sampleMode => deviceSample && deviceTestBuild;
  bool get _screenAllowed => _sampleMode
      ? deviceSamplesAccepted && _screen?.sampleAllowed == true
      : _screen?.allowed == true;
  AdEligibility? _screen;
  BannerAd? banner;
  bool _consent = false,
      _loaded = false,
      _remoteEnabled = false,
      _disposed = false;
  bool get visible =>
      !_disposed && _screenAllowed && _remoteEnabled && _consent && _loaded;
  bool _loadFailed = false;
  String? get sampleStatus => !_sampleMode || !_screenAllowed || !_remoteEnabled
      ? null
      : _loadFailed
      ? 'Sample ad unavailable. You can continue reading.'
      : _loaded
      ? 'Google sample ad'
      : 'Loading Google sample ad…';
  Timer? _refresh, _expiry;
  int _generation = 0;

  Future<void> setScreen(AdEligibility? screen) async {
    final generation = _generation + 1;
    try {
      await _activateScreen(screen);
    } catch (_) {
      // Provider/platform errors must leave the reader usable and ad-free.
      if (!_disposed && generation == _generation) {
        if (_sampleMode) {
          _sampleFailure(generation);
        } else {
          deactivate();
        }
      }
    }
  }

  void _sampleFailure(int generation) {
    if (_disposed || generation != _generation) return;
    _generation++;
    _expiry?.cancel();
    _refresh?.cancel();
    banner?.dispose();
    banner = null;
    _loaded = false;
    _loadFailed = true;
    notifyListeners();
  }

  Future<void> _activateScreen(AdEligibility? screen) async {
    deactivate();
    _screen = screen;
    // Never contact an ad provider on unsupported platforms or blocked screens.
    if (kIsWeb ||
        (!_sampleMode && (kReleaseMode || !testBuild)) ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform) ||
        !_screenAllowed) {
      return;
    }
    final generation = _generation;
    if (!await _readRemote(generation) ||
        generation != _generation ||
        _disposed) {
      return;
    }
    if (_sampleMode) {
      // The diagnostic's explicit opt-in is for Google's sample creatives only.
      // Publisher UMP and normal remote controls remain in the branch below.
      _consent = deviceSamplesAccepted;
    } else {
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
    }
    if (!_consent || generation != _generation || !_remoteEnabled) return;
    if (_sampleMode) {
      _expiry = Timer(const Duration(seconds: 30), () {
        if (!_loaded) _sampleFailure(generation);
      });
    }
    notifyListeners();
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
    );
    if (generation != _generation || _disposed || !_remoteEnabled) return;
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
          if (_sampleMode) _expiry?.cancel();
          _loaded = true;
          notifyListeners();
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (identical(banner, ad)) {
            if (_sampleMode) _expiry?.cancel();
            banner = null;
            _loaded = false;
            _loadFailed = true;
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
      if (_sampleMode) {
        if (_disposed || generation != _generation) return false;
        // The public production switch stays disabled. This labelled diagnostic
        // uses a local sample-only opt-in and cannot select publisher ad units.
        _remoteEnabled = deviceSamplesAccepted;
        return _remoteEnabled;
      }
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
    _loadFailed = false;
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
