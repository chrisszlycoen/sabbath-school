import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

const adPreviewEnabled = bool.fromEnvironment('ENABLE_ADMOB_PREVIEW');

/// Separate device diagnostic. The normal app never imports this entry point.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AdTestApp());
}

class AdTestApp extends StatelessWidget {
  const AdTestApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SabbathLight Ad Test',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF7B2836)),
    home: const _AdTestPage(),
  );
}

class _AdTestPage extends StatefulWidget {
  const _AdTestPage();
  @override
  State<_AdTestPage> createState() => _AdTestPageState();
}

class _AdTestPageState extends State<_AdTestPage> with WidgetsBindingObserver {
  BannerAd? _banner;
  Timer? _timeout;
  bool _loading = false, _loaded = false, _foreground = true;
  int _generation = 0;
  String _status = 'Ready. Tap below to request a sample banner.';

  bool get _supported =>
      adPreviewEnabled &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  bool _current(int generation) =>
      mounted && _foreground && generation == _generation;

  void _clear() {
    _generation++;
    _timeout?.cancel();
    _banner?.dispose();
    _banner = null;
    _loading = false;
    _loaded = false;
  }

  void _fail(int generation, String message) {
    if (!_current(generation)) return;
    setState(() {
      _clear();
      _status = message;
    });
  }

  Future<void> _load() async {
    if (!_supported || !_foreground || _loading) return;
    _clear();
    final generation = _generation;
    setState(() {
      _loading = true;
      _status = 'Connecting to Google for a sample ad…';
    });
    _timeout = Timer(const Duration(seconds: 30), () {
      _fail(
        generation,
        'The request timed out. Check your connection and retry.',
      );
    });
    try {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
      );
      if (!_current(generation)) return;
      await MobileAds.instance.initialize();
      if (!_current(generation)) return;
      final banner = BannerAd(
        // Google's Android sample banner. Never replace with a publisher ID here.
        adUnitId: 'ca-app-pub-3940256099942544/6300978111',
        size: AdSize.banner,
        request: const AdRequest(nonPersonalizedAds: true),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!_current(generation)) return;
            _timeout?.cancel();
            setState(() {
              _loading = false;
              _loaded = true;
              _status = 'Sample ad received. Look for Google’s test-ad label.';
            });
          },
          onAdFailedToLoad: (ad, error) => _fail(
            generation,
            'Sample ad could not load (code ${error.code}). Check your connection and retry.',
          ),
        ),
      );
      _banner = banner;
      await banner.load();
    } catch (_) {
      _fail(
        generation,
        'Could not start the ad test. Check your connection and retry.',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      setState(() {
        _clear();
        _status = 'Paused. Return here and tap to load another sample.';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SabbathLight Ad Test')),
    body: SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Google sample ads only',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'This separate test app checks whether your phone can receive a sample banner. Your reading app and saved books are separate.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Tapping the button connects to Google’s advertising service. This test uses no reading history, notes or religious keywords. It does not earn advertising revenue.',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _supported
                        ? _status
                        : 'This installer is not enabled for Android ad testing.',
                    key: const ValueKey('ad-test-status'),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _supported && !_loading ? _load : null,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      _loading ? 'Loading sample…' : 'Load sample ad',
                    ),
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
            if (_loaded && _banner != null)
              Center(
                child: SizedBox(
                  width: _banner!.size.width.toDouble(),
                  height: _banner!.size.height.toDouble(),
                  child: AdWidget(ad: _banner!),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}
