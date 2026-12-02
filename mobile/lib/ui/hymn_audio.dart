import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../state/app_state.dart';

/// Owned by the reader, so scrolling or opening presentation never destroys audio.
class HymnPlayback extends ChangeNotifier with WidgetsBindingObserver {
  HymnPlayback(this.url, {this.speed = 1, this.onSpeedChanged}) {
    WidgetsBinding.instance.addObserver(this);
  }
  final String url;
  AudioPlayer? player;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool loading = false, failed = false, playing = false, _closed = false;
  Duration position = Duration.zero, duration = Duration.zero;
  double speed;
  final Future<void> Function(double)? onSpeedChanged;

  void refresh() {
    if (!_closed) notifyListeners();
  }

  void error() {
    if (_closed) return;
    failed = true;
    loading = false;
    playing = false;
    refresh();
  }

  Future<void> toggle() async {
    if (loading || _closed) return;
    try {
      if (player?.playing == true) {
        await player!.pause();
        return;
      }
      if (player == null || failed) {
        loading = true;
        failed = false;
        refresh();
        for (final subscription in _subscriptions) {
          await subscription.cancel();
        }
        _subscriptions.clear();
        await player?.dispose();
        if (_closed) return;
        final audio = AudioPlayer();
        player = audio;
        _subscriptions.add(
          audio.playerStateStream.listen((value) {
            playing =
                value.playing &&
                value.processingState != ProcessingState.completed;
            refresh();
          }),
        );
        _subscriptions.add(
          audio.positionStream.listen((value) {
            position = value;
            refresh();
          }),
        );
        _subscriptions.add(
          audio.durationStream.listen((value) {
            duration = value ?? Duration.zero;
            refresh();
          }),
        );
        _subscriptions.add(audio.errorStream.listen((_) => error()));
        await audio.setUrl(url).timeout(const Duration(seconds: 30));
        if (_closed) return;
        await audio.setSpeed(speed);
        loading = false;
        refresh();
      }
      if (_closed) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      if (player!.processingState == ProcessingState.completed) {
        await player!.seek(Duration.zero);
      }
      if (!_closed) unawaited(player!.play().catchError((Object _) => error()));
    } catch (_) {
      error();
    }
  }

  Future<void> seek(Duration value) async {
    try {
      await player?.seek(value);
    } catch (_) {
      error();
    }
  }

  Future<void> setSpeed(double value) async {
    if (!AppState.playbackSpeeds.contains(value)) return;
    try {
      await player?.setSpeed(value);
      speed = value;
      refresh();
      await onSpeedChanged?.call(value);
    } catch (_) {
      error();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(player?.pause());
    }
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(player?.dispose());
    super.dispose();
  }
}

class HymnAudio extends StatefulWidget {
  const HymnAudio({
    super.key,
    required this.state,
    required this.playback,
    this.onPlay,
  });
  final AppState state;
  final HymnPlayback playback;
  final VoidCallback? onPlay;
  @override
  State<HymnAudio> createState() => _HymnAudioState();
}

class _HymnAudioState extends State<HymnAudio> {
  double? dragPosition;
  String clock(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.playback,
    builder: (context, _) {
      final audio = widget.playback;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton.filled(
                    tooltip: widget.state.t(
                      audio.failed
                          ? 'Retry audio'
                          : audio.playing
                          ? 'Pause hymn'
                          : 'Play hymn',
                    ),
                    onPressed: audio.loading
                        ? null
                        : () {
                            if (!audio.playing && widget.onPlay != null) {
                              widget.onPlay!();
                            } else {
                              unawaited(audio.toggle());
                            }
                          },
                    icon: audio.loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            audio.failed
                                ? Icons.refresh_rounded
                                : audio.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      audio.failed
                          ? widget.state.t('Audio unavailable. Try again.')
                          : '${clock(audio.position)} / ${clock(audio.duration)}',
                    ),
                  ),
                  PopupMenuButton<double>(
                    tooltip: widget.state.t('Playback speed'),
                    initialValue: audio.speed,
                    onSelected: audio.setSpeed,
                    itemBuilder: (_) => [
                      for (final speed in AppState.playbackSpeeds)
                        CheckedPopupMenuItem(
                          value: speed,
                          checked: speed == audio.speed,
                          child: Text('$speed×'),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${audio.speed}×',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                semanticFormatterCallback: (_) =>
                    widget.state.t('Playback position'),
                value:
                    (dragPosition ?? audio.position.inMilliseconds.toDouble())
                        .clamp(0, audio.duration.inMilliseconds.toDouble()),
                max: audio.duration.inMilliseconds > 0
                    ? audio.duration.inMilliseconds.toDouble()
                    : 1,
                onChanged:
                    audio.duration > Duration.zero &&
                        !audio.loading &&
                        !audio.failed
                    ? (value) => setState(() => dragPosition = value)
                    : null,
                onChangeEnd: (value) {
                  unawaited(audio.seek(Duration(milliseconds: value.round())));
                  setState(() => dragPosition = null);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
