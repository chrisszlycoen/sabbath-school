import 'dart:async';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'library.dart';
import 'readers.dart';
import 'sunset_card.dart';
import 'worship_art.dart';
import 'verse_share.dart';
import 'content_labels.dart';
import 'notebook.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.state, required this.onSelect});
  final AppState state;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 680;
      final colors = Theme.of(context).colorScheme;
      final hero = _Welcome(state: state, onRead: () => onSelect(1));
      final verse = _DailyVerse(state: state, onBrowse: () => onSelect(1));
      final worship = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(state.t('Make time for worship')),
          for (final resource in [
            (2, 'Songs for worship', 'Hymnal', Icons.music_note_rounded),
            (3, 'This week’s lesson', 'Study', Icons.auto_stories_rounded),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelect(resource.$1),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            resource.$4,
                            color: colors.onPrimaryContainer,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.t(resource.$3),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                state.t(resource.$2),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
      final reading = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hero,
          const SizedBox(height: 18),
          NotebookHomeCard(state: state),
          if (state.history.isNotEmpty) ...[
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                leading: Icon(Icons.history_rounded, color: colors.primary),
                title: Text(
                  state.t('Continue reading'),
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                subtitle: Text(
                  field(state.history.first, 'title'),
                  style: TextStyle(
                    fontSize: 17,
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => openSaved(context, state, state.history.first),
              ),
            ),
          ],
          verse,
        ],
      );
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(wide ? 28 : 20, 12, wide ? 32 : 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: reading),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SunsetCard(state: state),
                        worship,
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              reading,
              worship,
              const SizedBox(height: 10),
              SunsetCard(state: state),
            ],
            const SizedBox(height: 28),
            Text(
              state.t('No account needed to start.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      );
    },
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.state, required this.onRead});
  final AppState state;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = colors.surfaceContainerLow;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const ValueKey('welcome-panel'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: background,
        border: dark ? null : Border.all(color: colors.outlineVariant),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: Image.asset(
                'assets/images/family-worship.png',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Keep the photo clear above the fog and the text readable
                    // even when larger text makes the card taller.
                    stops: [
                      0,
                      80 / constraints.maxHeight,
                      112 / constraints.maxHeight,
                      144 / constraints.maxHeight,
                      1,
                    ],
                    colors: [
                      background.withValues(alpha: 0),
                      background.withValues(alpha: 0),
                      background.withValues(alpha: .20),
                      background.withValues(alpha: .90),
                      background,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: 132,
                child: Stack(
                  children: [
                    Positioned(
                      right: 14,
                      bottom: 0,
                      child: PeaceDove(size: 70),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.t('For you and your family'),
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.t('A little time with God.'),
                      style: TextStyle(
                        fontFamily: headingFont(context),
                        color: colors.onSurface,
                        fontSize: 28,
                        height: 1.15,
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.t('Read, sing and study. At your own pace.'),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: onRead,
                      icon: const Icon(Icons.menu_book_rounded, size: 20),
                      label: Text(state.t('Open the Bible')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyVerse extends StatefulWidget {
  const _DailyVerse({required this.state, required this.onBrowse});
  final AppState state;
  final VoidCallback onBrowse;

  @override
  State<_DailyVerse> createState() => _DailyVerseState();
}

class _DailyVerseState extends State<_DailyVerse> with WidgetsBindingObserver {
  Timer? rollover;
  AppState get state => widget.state;
  VoidCallback get onBrowse => widget.onBrowse;

  void scheduleRollover() {
    rollover?.cancel();
    final now = DateTime.now().toUtc();
    final day = now.add(const Duration(hours: 2));
    final midnight = DateTime.utc(
      day.year,
      day.month,
      day.day + 1,
    ).subtract(const Duration(hours: 2));
    rollover = Timer(midnight.difference(now), () {
      if (!mounted) return;
      setState(() {});
      scheduleRollover();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduleRollover();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      scheduleRollover();
    }
  }

  @override
  void dispose() {
    rollover?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeading(state.t('Verse for today')),
      RequestView(
        state: state,
        cacheKey:
            '${state.server}:${state.language}:verse:${DateTime.now().toUtc().add(const Duration(hours: 2)).toIso8601String().substring(0, 10)}',
        load: () => state.api.read('verse', state.language),
        builder: (data) {
          final verse = data['verse'];
          if (verse is! Map) {
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.t('Today’s verse is unavailable.'),
                      style: const TextStyle(height: 1.6),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: onBrowse,
                      child: Text(state.t('Browse Bible editions')),
                    ),
                  ],
                ),
              ),
            );
          }
          final value = Map<String, dynamic>.from(verse);
          final colors = Theme.of(context).colorScheme;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.format_quote_rounded,
                    size: 26,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    field(value, 'text'),
                    style: readingStyle(state),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${value['bookName']} ${value['chapter']}:${value['verse']}',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    editionDisplayName({
                      'id': value['translationId'],
                      'name': value['translationName'],
                    }),
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => VerseSharePage(
                              state: state,
                              text: field(value, 'text'),
                              reference:
                                  '${value['bookName']} ${value['chapter']}:${value['verse']}',
                              edition: editionDisplayName({
                                'id': value['translationId'],
                                'name': value['translationName'],
                              }),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: Text(state.t('Share verse')),
                      ),
                      TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BibleReader(
                              state: state,
                              translation: field(value, 'translationId'),
                              book: field(value, 'bookId'),
                              chapter: number(value, 'chapter'),
                              title: field(value, 'bookName'),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(state.t('Read the chapter')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ],
  );
}
