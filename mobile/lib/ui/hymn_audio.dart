import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../state/app_state.dart';

class HymnAudio extends StatefulWidget {
  const HymnAudio({super.key, required this.state, required this.url});
  final AppState state;
  final String url;
  @override
  State<HymnAudio> createState() => _HymnAudioState();
}

class _HymnAudioState extends State<HymnAudio> with WidgetsBindingObserver {
  AudioPlayer? player;
  final subscriptions = <StreamSubscription<dynamic>>[];
  bool loading = false, failed = false, playing = false;
  Duration position = Duration.zero, duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void error() {
    if (!mounted) return;
    setState(() {
      failed = true;
      loading = false;
      playing = false;
    });
  }

  Future<void> toggle() async {
    if (loading) return;
    try {
      if (player?.playing == true) {
        await player!.pause();
        return;
      }
      if (player == null || failed) {
        setState(() {
          loading = true;
          failed = false;
        });
        for (final sub in subscriptions) {
          await sub.cancel();
        }
        subscriptions.clear();
        await player?.dispose();
        if (!mounted) return;
        final audio = AudioPlayer();
        player = audio;
        subscriptions.add(
          audio.playerStateStream.listen((state) {
            playing =
                state.playing &&
                state.processingState != ProcessingState.completed;
            refresh();
          }),
        );
        subscriptions.add(
          audio.positionStream.listen((value) {
            position = value;
            refresh();
          }),
        );
        subscriptions.add(
          audio.durationStream.listen((value) {
            duration = value ?? Duration.zero;
            refresh();
          }),
        );
        subscriptions.add(audio.errorStream.listen((_) => error()));
        await audio.setUrl(widget.url).timeout(const Duration(seconds: 30));
        if (!mounted) return;
        await audio.setSpeed(widget.state.playbackSpeed);
        if (!mounted) return;
        setState(() => loading = false);
      }
      if (!mounted) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      if (player!.processingState == ProcessingState.completed) {
        await player!.seek(Duration.zero);
      }
      if (!mounted) return;
      unawaited(player!.play().catchError((Object _) => error()));
    } catch (_) {
      error();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(player?.pause());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final sub in subscriptions) {
      unawaited(sub.cancel());
    }
    unawaited(player?.dispose());
    super.dispose();
  }

  String clock(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> changeSpeed(double value) async {
    try {
      if (player != null && !failed) await player!.setSpeed(value);
      if (!mounted) return;
      await widget.state.setPlaybackSpeed(value);
      refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.state.t('Could not change playback speed. Try again.'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 18),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton.filled(
                tooltip: widget.state.t(
                  failed
                      ? 'Retry audio'
                      : playing
                      ? 'Pause hymn'
                      : 'Play hymn',
                ),
                onPressed: loading ? null : toggle,
                icon: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        failed
                            ? Icons.refresh_rounded
                            : playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.state.t(
                    failed ? 'Audio unavailable. Try again.' : 'Hymn audio',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${clock(position)} / ${clock(duration)}'),
              PopupMenuButton<double>(
                tooltip: widget.state.t('Playback speed'),
                enabled: !loading,
                initialValue: widget.state.playbackSpeed,
                onSelected: changeSpeed,
                itemBuilder: (_) => [
                  for (final value in AppState.playbackSpeeds)
                    CheckedPopupMenuItem(
                      value: value,
                      checked: widget.state.playbackSpeed == value,
                      child: Text(
                        '${value.toString().replaceFirst(RegExp(r"\.0$"), "")}×',
                      ),
                    ),
                ],
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.speed_rounded, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.state.playbackSpeed.toString().replaceFirst(RegExp(r"\.0$"), "")}×',
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Slider(
            label: clock(position),
            semanticFormatterCallback: (_) =>
                widget.state.t('Playback position'),
            value: position.inMilliseconds.toDouble().clamp(
              0,
              duration.inMilliseconds.toDouble(),
            ),
            max: duration.inMilliseconds > 0
                ? duration.inMilliseconds.toDouble()
                : 1,
            onChanged: duration > Duration.zero && !loading && !failed
                ? (value) async {
                    try {
                      await player?.seek(Duration(milliseconds: value.round()));
                    } catch (_) {
                      error();
                    }
                  }
                : null,
          ),
        ],
      ),
    ),
  );
}
