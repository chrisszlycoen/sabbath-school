import 'dart:async';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/hymn_slides.dart';
import '../data/hymnal_section.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'hymn_audio.dart';
import 'page_motion.dart';
import 'settings.dart';

class HymnReader extends StatefulWidget {
  const HymnReader({
    super.key,
    required this.state,
    required this.collection,
    required this.hymnNumber,
    this.title = '',
    this.createPlayback,
  });
  final AppState state;
  final String collection, title;
  final int hymnNumber;
  final HymnPlayback Function(String url)? createPlayback;
  @override
  State<HymnReader> createState() => _HymnReaderState();
}

class _HymnReaderState extends State<HymnReader> {
  int get first => hymnReaderStart(widget.collection, widget.hymnNumber);
  late final pages = PageController(initialPage: widget.hymnNumber - first);
  late int current = widget.hymnNumber;
  int? count;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void move(int value) {
    if (value < first || (count != null && value > count!)) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(value - first);
    } else {
      pages.animateToPage(
        value - first,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: pages,
    itemCount: (count ?? widget.hymnNumber) - first + 1,
    onPageChanged: (index) => setState(() => current = index + first),
    itemBuilder: (context, index) => PageFade(
      controller: pages,
      index: index,
      child: _HymnPage(
        key: ValueKey(index),
        reader: widget,
        hymnNumber: index + first,
        active: current == index + first,
        onMove: move,
        onCount: (value) {
          if (mounted && value != count) {
            setState(
              () =>
                  count = value < widget.hymnNumber ? widget.hymnNumber : value,
            );
          }
        },
      ),
    ),
  );
}

class _HymnPage extends StatefulWidget {
  const _HymnPage({
    super.key,
    required this.reader,
    required this.hymnNumber,
    required this.active,
    required this.onMove,
    required this.onCount,
  });
  final HymnReader reader;
  final int hymnNumber;
  final bool active;
  final ValueChanged<int> onMove, onCount;
  AppState get state => reader.state;
  String get collection => reader.collection;
  String get title => reader.title;
  HymnPlayback Function(String)? get createPlayback => reader.createPlayback;
  @override
  State<_HymnPage> createState() => _HymnPageState();
}

class _HymnPageState extends State<_HymnPage> {
  int get hymnNumber => widget.hymnNumber;
  bool get reading => isResponsiveReading(widget.collection, hymnNumber);
  int? count;
  HymnPlayback? playback;
  Json? hymn;
  AppState get state => widget.state;
  Json get item => {
    'id': 'hymn:${widget.collection}:$hymnNumber',
    'kind': 'hymn',
    'title': hymn == null ? widget.title : field(hymn!, 'title'),
    'collection': widget.collection,
    'number': hymnNumber,
  };
  Future<Json> load() async {
    final requested = hymnNumber;
    final data = await state.api.read('hymn', state.language, {
      'collection': widget.collection,
      'number': '$requested',
    });
    // A warm API response may complete while PageView is building this child.
    // Yield before notifying its parent about the collection size.
    await Future<void>.value();
    if (!mounted || requested != hymnNumber) return data;
    hymn = Map<String, dynamic>.from(data['hymn']);
    count = hymnReaderEnd(
      widget.collection,
      hymnNumber,
      number(Map<String, dynamic>.from(hymn!['collection']), 'hymnCount'),
    );
    widget.onCount(count!);
    if (widget.active) {
      preparePlayback();
      await state.record(item);
    }
    return data;
  }

  void preparePlayback() {
    playback?.dispose();
    playback = null;
    if (reading) return;
    final recording = state.hymnRecording(widget.collection, hymnNumber);
    final suppliedAudio = field(hymn!, 'audioUrl');
    final audio = suppliedAudio.isNotEmpty
        ? suppliedAudio
        : recording == null
        ? ''
        : '/api/hymn-audio/v1?number=$recording';
    if (audio.isNotEmpty) {
      final url = audio.startsWith('https://')
          ? audio
          : '${state.server.replaceAll(RegExp(r'/$'), '')}$audio';
      playback =
          widget.createPlayback?.call(url) ??
          HymnPlayback(
            url,
            speed: state.playbackSpeed,
            onSpeedChanged: state.setPlaybackSpeed,
          );
    }
  }

  @override
  void didUpdateWidget(_HymnPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (!widget.active) {
      playback?.dispose();
      playback = null;
    } else if (hymn != null) {
      preparePlayback();
      unawaited(state.record(item));
    }
  }

  @override
  void dispose() {
    playback?.dispose();
    super.dispose();
  }

  void present({bool play = false}) {
    if (hymn == null) return;
    if (play && playback != null && !playback!.playing) {
      unawaited(playback!.toggle());
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            HymnPresentation(state: state, hymn: hymn!, playback: playback),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          '${state.t(reading ? 'Responsive reading' : 'Hymnal')} · $hymnNumber',
        ),
        actions: [
          IconButton(
            tooltip: state.t('Reading preferences'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SettingsPage(state: state),
              ),
            ),
            icon: const Icon(Icons.text_fields_rounded),
          ),
          IconButton(
            tooltip: state.t(reading ? 'Save reading' : 'Save hymn'),
            onPressed: () => state.toggleSaved(item),
            icon: Icon(
              state.isSaved(field(item, 'id'))
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
            ),
          ),
        ],
      ),
      body: RequestView(
        state: state,
        cacheKey:
            '${state.server}:${state.language}:${widget.collection}:$hymnNumber',
        load: load,
        builder: (data) {
          final value = Map<String, dynamic>.from(data['hymn']);
          final stanzas = hymnStanzas(
            records(value['stanzas']),
            collection: widget.collection,
            hymnNumber: hymnNumber,
          );
          return Column(
            children: [
              Expanded(
                child: ListView(
                  key: ValueKey(hymnNumber),
                  padding: pagePadding,
                  children: [
                    Text(
                      field(value, 'title'),
                      style: TextStyle(
                        fontFamily: headingFont(context),
                        fontSize: 30,
                        height: 1.3,
                      ),
                    ),
                    if (field(value, 'author').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(field(value, 'author')),
                      ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: present,
                        icon: const Icon(Icons.slideshow_rounded),
                        label: Text(state.t('Presentation mode')),
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (final stanza in stanzas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 26),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isRefrain(stanza)
                                  ? state.t('Chorus')
                                  : state.t(
                                      reading
                                          ? 'Section {number}'
                                          : 'Verse {number}',
                                      {
                                        'number':
                                            stanzas
                                                .where((s) => !isRefrain(s))
                                                .toList()
                                                .indexOf(stanza) +
                                            1,
                                      },
                                    ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w600,
                                fontStyle: isRefrain(stanza)
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              field(stanza, 'text'),
                              style: readingStyle(state).copyWith(
                                fontStyle: isRefrain(stanza)
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (playback != null)
                        HymnAudio(
                          state: state,
                          playback: playback!,
                          onPlay: () => present(play: true),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: state.t(
                              reading ? 'Previous reading' : 'Previous hymn',
                            ),
                            onPressed:
                                hymnNumber >
                                    hymnReaderStart(
                                      widget.collection,
                                      hymnNumber,
                                    )
                                ? () => widget.onMove(hymnNumber - 1)
                                : null,
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          Flexible(
                            child: Text(
                              state.t(
                                reading
                                    ? 'Swipe to change reading'
                                    : 'Swipe to change hymn',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: state.t(
                              reading ? 'Next reading' : 'Next hymn',
                            ),
                            onPressed: count != null && hymnNumber < count!
                                ? () => widget.onMove(hymnNumber + 1)
                                : null,
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class HymnPresentation extends StatefulWidget {
  const HymnPresentation({
    super.key,
    required this.state,
    required this.hymn,
    this.playback,
  });
  final AppState state;
  final Json hymn;
  final HymnPlayback? playback;
  @override
  State<HymnPresentation> createState() => _HymnPresentationState();
}

class _HymnPresentationState extends State<HymnPresentation> {
  final pages = PageController();
  int page = 0;
  late final slides = hymnSlides(
    records(widget.hymn['stanzas']),
    collection: field(widget.hymn, 'collectionId'),
    hymnNumber: number(widget.hymn, 'number'),
  );
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void move(int value) {
    if (value < 0 || value >= slides.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(value);
    } else {
      pages.animateToPage(
        value,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          field(widget.hymn, 'title'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (slides.isNotEmpty)
              LinearProgressIndicator(value: (page + 1) / slides.length),
            Expanded(
              child: PageView.builder(
                controller: pages,
                itemCount: slides.length,
                onPageChanged: (value) => setState(() => page = value),
                itemBuilder: (context, index) {
                  final slide = slides[index];
                  final chorus = isRefrain(slide);
                  return PageFade(
                    controller: pages,
                    index: index,
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (constraints.maxHeight - 56).clamp(
                              0,
                              double.infinity,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                chorus
                                    ? state.t('Chorus')
                                    : state.t(
                                        isResponsiveReading(
                                              field(
                                                widget.hymn,
                                                'collectionId',
                                              ),
                                              number(widget.hymn, 'number'),
                                            )
                                            ? 'Section {number}'
                                            : 'Verse {number}',
                                        {
                                          'number': number(
                                            slide,
                                            'verseNumber',
                                          ),
                                        },
                                      ),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontStyle: chorus
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                field(slide, 'text'),
                                textAlign: TextAlign.center,
                                style: readingStyle(state).copyWith(
                                  fontSize: (state.readerSize + 8).clamp(
                                    24,
                                    40,
                                  ),
                                  height: 1.6,
                                  fontStyle: chorus
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: state.t('Previous'),
                    onPressed: page > 0 ? () => move(page - 1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text('${page + 1} / ${slides.length}'),
                  IconButton(
                    tooltip: state.t('Next'),
                    onPressed: page + 1 < slides.length
                        ? () => move(page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            if (widget.playback != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: HymnAudio(state: state, playback: widget.playback!),
              ),
          ],
        ),
      ),
    );
  }
}
