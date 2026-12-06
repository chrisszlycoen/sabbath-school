import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/api_client.dart';
import '../data/sabbath.dart';
import '../state/app_state.dart';

const sabbathImages = [
  'assets/images/verse-lake.png',
  'assets/images/verse-leaves.png',
  'assets/images/verse-sunrise.png',
];

/// A single, gentle entrance; text stays still after it settles.
class _SabbathTextEntrance extends StatefulWidget {
  const _SabbathTextEntrance({super.key, required this.child, this.start = 0});
  final Widget child;
  final double start;
  @override
  State<_SabbathTextEntrance> createState() => _SabbathTextEntranceState();
}

class _SabbathTextEntranceState extends State<_SabbathTextEntrance>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final animation = CurvedAnimation(
    parent: controller,
    curve: Interval(widget.start, 1, curve: Curves.easeOutCubic),
  );
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
      started = true;
    } else if (!started) {
      started = true;
      controller.forward();
    }
  }

  @override
  void dispose() {
    animation.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: animation,
    alwaysIncludeSemantics: true,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, .12),
        end: Offset.zero,
      ).animate(animation),
      child: widget.child,
    ),
  );
}

class SabbathPhoto extends StatefulWidget {
  const SabbathPhoto({
    super.key,
    required this.state,
    this.height = 300,
    this.child,
  });
  final AppState state;
  final double height;
  final Widget? child;
  @override
  State<SabbathPhoto> createState() => _SabbathPhotoState();
}

class _SabbathPhotoState extends State<SabbathPhoto> {
  final image = sabbathImages[Random().nextInt(sabbathImages.length)];
  Json? photo;
  bool photoReady = false;
  bool photoReadyQueued = false;
  @override
  void initState() {
    super.initState();
    loadPhoto();
  }

  Future<void> loadPhoto() async {
    try {
      final data = await widget.state.api.get('/api/sabbath-background');
      final images = records(data['images']);
      if (!mounted || images.isEmpty) return;
      final selected = images[Random().nextInt(images.length)];
      if (!RegExp(
        r'^/api/sabbath-background/[1-9]\d*$',
      ).hasMatch(field(selected, 'url'))) {
        return;
      }
      setState(() => photo = selected);
    } catch (_) {
      /* Keep the bundled background offline or before key setup. */
    }
  }

  Widget get fallback =>
      Image.asset(image, fit: BoxFit.cover, alignment: const Alignment(0, .85));

  Widget compose(Widget background, {bool credit = false}) => SizedBox(
    height: widget.height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        background,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33000000), Color(0xAA000000)],
            ),
          ),
        ),
        widget.child ??
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _SabbathTextEntrance(
                  key: const ValueKey('sabbath-card-text-motion'),
                  child: Text(
                    widget.state.t('Happy Sabbath'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: widget.state.fontFamily,
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      shadows: const [
                        Shadow(blurRadius: 8, color: Colors.black54),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        if (credit)
          Positioned(
            bottom: 4,
            right: 8,
            left: 8,
            child: Align(
              alignment: Alignment.bottomRight,
              child: TextButton(
                onPressed: () async {
                  final uri = Uri.tryParse(field(photo!, 'pageURL'));
                  if (uri != null &&
                      uri.scheme == 'https' &&
                      uri.host == 'pixabay.com') {
                    try {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {}
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.black54,
                  textStyle: TextStyle(
                    fontSize: 11,
                    fontFamily: widget.state.fontFamily,
                  ),
                ),
                child: Text(
                  "${field(photo!, 'credit')} · Pixabay",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = widget.state.api.baseUrl.replaceAll(RegExp(r'/$'), '');
    // Keep the text subtree in place when the network photo replaces the fallback.
    return compose(
      Stack(
        fit: StackFit.expand,
        children: [
          fallback,
          if (photo != null)
            Image.network(
              "$base${field(photo!, 'url')}",
              height: widget.height,
              width: double.infinity,
              fit: BoxFit.cover,
              frameBuilder: (context, child, frame, synchronous) {
                if (frame == null) return const SizedBox.shrink();
                if (!photoReady && !photoReadyQueued) {
                  photoReadyQueued = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => photoReady = true);
                  });
                }
                return child;
              },
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
        ],
      ),
      credit: photoReady,
    );
  }
}

class SabbathWelcome extends StatefulWidget {
  const SabbathWelcome({super.key, required this.state, required this.child});
  final AppState state;
  final Widget child;
  @override
  State<SabbathWelcome> createState() => _SabbathWelcomeState();
}

class _SabbathWelcomeState extends State<SabbathWelcome>
    with WidgetsBindingObserver {
  Timer? timer;
  Json? times;
  bool showing = false;
  String town = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(changed);
    check();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => check());
  }

  void changed() {
    final current = widget.state.sabbathCity?.id ?? '';
    if (town != current) {
      times = null;
      check();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.state.removeListener(changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      times = null;
      check();
    }
  }

  bool checking = false;
  Future<void> check() async {
    if (checking) return;
    checking = true;
    try {
      final state = widget.state;
      final selectedTown = state.sabbathCity?.id ?? '';
      if (selectedTown.isEmpty) {
        town = '';
        times = null;
        if (mounted && showing) setState(() => showing = false);
        return;
      }
      if (selectedTown != town) times = null;
      town = selectedTown;
      if (times == null) {
        try {
          times = await state.api.get('/api/sunset', {'town': town});
          await state.storage.setString(
            'sabbathTimes:$town',
            jsonEncode(times),
          );
        } catch (_) {
          final saved = state.storage.getString('sabbathTimes:$town');
          if (saved == null) rethrow;
          times = Map<String, dynamic>.from(jsonDecode(saved));
        }
      }
      if (!mounted) return;
      final end = DateTime.tryParse(field(times!, 'ends'));
      if (end != null && !end.isAfter(DateTime.now())) {
        times = null;
        if (showing) setState(() => showing = false);
        return;
      }
      if (showing && !isSabbath(times!, DateTime.now())) {
        setState(() => showing = false);
      }
      if (isSabbath(times!, DateTime.now()) &&
          state.storage.getString('sabbathWelcome') != times!['begins'] &&
          !showing) {
        setState(() => showing = true);
      }
      final refreshed = DateTime.tryParse(
        state.storage.getString('sabbathScheduleRefreshed') ?? '',
      );
      final refreshAfter =
          (state.storage.getInt('sabbathReminderWindows') ?? 1) < 8
          ? const Duration(hours: 12)
          : const Duration(days: 7);
      if (state.storage.getBool('sabbathReminders') == true &&
          (refreshed == null ||
              DateTime.now().difference(refreshed) >= refreshAfter)) {
        await scheduleSabbathReminders(state);
        await state.storage.setString(
          'sabbathScheduleRefreshed',
          DateTime.now().toIso8601String(),
        );
      }
    } catch (_) {
      /* Retry on resume or the next minute; reading remains available. */
    } finally {
      checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => showing
      ? Scaffold(
          body: SizedBox.expand(
            child: SabbathPhoto(
              state: widget.state,
              height: MediaQuery.sizeOf(context).height,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(height: 36),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.wb_twilight_rounded,
                                    color: Colors.white,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 24),
                                  _SabbathTextEntrance(
                                    key: const ValueKey('sabbath-title-motion'),
                                    child: Text(
                                      widget.state.t('Happy Sabbath'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: widget.state.fontFamily,
                                        color: Colors.white,
                                        fontSize: 48,
                                        height: 1.15,
                                        fontWeight: FontWeight.bold,
                                        shadows: const [
                                          Shadow(
                                            blurRadius: 12,
                                            color: Colors.black54,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  _SabbathTextEntrance(
                                    key: const ValueKey(
                                      'sabbath-message-motion',
                                    ),
                                    start: .2,
                                    child: Text(
                                      widget.state.t(
                                        'Take a moment to read, reflect and pray.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: widget.state.fontFamily,
                                        color: Colors.white,
                                        fontSize: 20,
                                        height: 1.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 64),
                              child: SizedBox(
                                width: double.infinity,
                                child: _SabbathTextEntrance(
                                  key: const ValueKey(
                                    'sabbath-continue-motion',
                                  ),
                                  start: .35,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF6C2537),
                                      padding: const EdgeInsets.all(18),
                                      textStyle: TextStyle(
                                        fontFamily: widget.state.fontFamily,
                                        fontSize: 16,
                                      ),
                                    ),
                                    onPressed: () async {
                                      await widget.state.storage.setString(
                                        'sabbathWelcome',
                                        field(times!, 'begins'),
                                      );
                                      if (mounted) {
                                        setState(() => showing = false);
                                      }
                                    },
                                    child: Text(widget.state.t('Continue')),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        )
      : widget.child;
}
