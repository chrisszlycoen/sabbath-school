import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../data/api_client.dart';
import '../data/publication_page.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'reading_selection.dart';
import 'scripture_links.dart';
import '../data/scripture_reference.dart';
import '../data/ad_policy.dart';
import '../state/ads_controller.dart';
import 'policy_banner.dart';
import 'settings.dart';

List<Json> publicationContents(Json book) {
  final seen = <String>{};
  final chapters = records(book['contents']).where((chapter) {
    final page = number(chapter, 'page');
    final title = field(chapter, 'title').trim();
    return page >= 1 &&
        page <= number(book, 'pageCount') &&
        title.isNotEmpty &&
        seen.add('$page:$title');
  }).toList();
  chapters.sort((a, b) => number(a, 'page').compareTo(number(b, 'page')));
  return chapters;
}

String publicationChapterTitle(Json chapter) => field(chapter, 'title')
    .replaceFirst(RegExp(r'\s*[.·…]{2,}\s*\d*\s*$'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String publicationPageLabel(AppState state, Json chapter) =>
    '${state.t('Page')} ${field(chapter, 'pageLabel').isNotEmpty ? chapter['pageLabel'] : chapter['page']}';

String publicationProgressKey(Json book) =>
    'publication:${book['id']}${field(book, 'sourceSha256').isEmpty ? '' : ':${book['sourceSha256']}'}';

class PublicationContentsList extends StatelessWidget {
  const PublicationContentsList({
    super.key,
    required this.state,
    required this.book,
    required this.onSelected,
    this.currentPage,
    this.query = '',
    this.shrinkWrap = false,
  });
  final AppState state;
  final Json book;
  final ValueChanged<int> onSelected;
  final int? currentPage;
  final String query;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final all = publicationContents(book);
    final active = all
        .where((c) => number(c, 'page') <= (currentPage ?? 0))
        .lastOrNull;
    final chapters = all
        .where(
          (chapter) => publicationChapterTitle(
            chapter,
          ).toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    if (chapters.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(state.t('No results')),
      );
    }
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.zero,
      itemCount: chapters.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        return ListTile(
          contentPadding: EdgeInsetsDirectional.fromSTEB(
            16 + number(chapter, 'level').clamp(0, 3) * 16.0,
            8,
            16,
            8,
          ),
          selected: identical(chapter, active),
          selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
          title: Text(
            publicationChapterTitle(chapter),
            style: const TextStyle(height: 1.5),
          ),
          subtitle: Text(publicationPageLabel(state, chapter)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => onSelected(number(chapter, 'page')),
        );
      },
    );
  }
}

Future<Json> publicationRequest(
  AppState state,
  String resource, [
  Map<String, String> query = const {},
]) => state.api.get('/api/library/v1', {
  'resource': resource,
  if (resource == 'catalog') 'language': state.language,
  ...query,
});

String publicationImage(AppState state, Json book, int page) =>
    Uri.parse('${state.server}/api/library/v1')
        .replace(
          queryParameters: {
            'resource': 'image',
            'id': field(book, 'id'),
            'page': '$page',
            'v': field(book, 'sourceSha256'),
          },
        )
        .toString();

class PublicationsShelf extends StatefulWidget {
  const PublicationsShelf({super.key, required this.state});
  final AppState state;
  @override
  State<PublicationsShelf> createState() => _PublicationsShelfState();
}

class _PublicationsShelfState extends State<PublicationsShelf>
    with AutomaticKeepAliveClientMixin {
  AppState get state => widget.state;
  String author = '', collection = '', previousLanguage = '';
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (previousLanguage != state.language) {
      author = '';
      collection = '';
      previousLanguage = state.language;
    }
    return RequestView(
      state: state,
      cacheKey: '${state.server}:${state.language}:publications',
      load: () => publicationRequest(state, 'catalog'),
      builder: (data) {
        final all = records(
          data['books'],
        ).where((b) => b['languageCode'] == state.language).toList();
        final authors =
            all
                .map((b) => field(b, 'author'))
                .where((v) => v.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        final collections =
            all
                .map((b) => field(b, 'collection'))
                .where((v) => v.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        final books = all
            .where(
              (b) =>
                  (author.isEmpty || b['author'] == author) &&
                  (collection.isEmpty || b['collection'] == collection),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: SectionHeading(state.t('Books'))),
                IconButton(
                  tooltip: state.t('Grid view'),
                  isSelected: state.publicationGrid,
                  icon: const Icon(Icons.grid_view_rounded),
                  onPressed: () => state.setPublicationGrid(true),
                ),
                IconButton(
                  tooltip: state.t('List view'),
                  isSelected: !state.publicationGrid,
                  icon: const Icon(Icons.view_list_rounded),
                  onPressed: () => state.setPublicationGrid(false),
                ),
              ],
            ),
            Text(state.t('Choose a book. Your place is saved as you read.')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('author:${state.language}'),
                    initialValue: author,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: state.t('Author')),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(state.t('All authors')),
                      ),
                      for (final value in authors)
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => author = value ?? ''),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('collection:${state.language}'),
                    initialValue: collection,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: state.t('Collection'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(state.t('All collections')),
                      ),
                      for (final value in collections)
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => collection = value ?? ''),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (books.isEmpty) Text(state.t('No results')),
            LayoutBuilder(
              builder: (context, constraints) {
                final large = MediaQuery.textScalerOf(context).scale(16) > 24;
                final columns = state.publicationGrid
                    ? (constraints.maxWidth / (large ? 250 : 155))
                          .floor()
                          .clamp(1, 5)
                    : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 14,
                  children: [
                    for (final book in books)
                      SizedBox(
                        width: width,
                        child: _PublicationTile(
                          state: state,
                          book: book,
                          grid: state.publicationGrid,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _PublicationTile extends StatelessWidget {
  const _PublicationTile({
    required this.state,
    required this.book,
    required this.grid,
  });
  final AppState state;
  final Json book;
  final bool grid;
  @override
  Widget build(BuildContext context) {
    final progress = state.storage.getInt(publicationProgressKey(book));
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          field(book, 'title'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          field(book, 'author'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        if (progress != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(
              value: (progress / number(book, 'pageCount')).clamp(0, 1),
            ),
          ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PublicationDetails(state: state, book: book),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: grid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: BookCover(state: state, book: book, width: 88),
                    ),
                    const SizedBox(height: 12),
                    text,
                  ],
                )
              : Row(
                  children: [
                    BookCover(state: state, book: book, width: 62),
                    const SizedBox(width: 16),
                    Expanded(child: text),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
        ),
      ),
    );
  }
}

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.state,
    required this.book,
    this.width = 130,
  });
  final AppState state;
  final Json book;
  final double width;
  @override
  Widget build(BuildContext context) {
    Widget placeholder() => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(child: Icon(Icons.menu_book_outlined, size: width * .35)),
    );
    return Semantics(
      label: field(book, 'title'),
      image: true,
      child: SizedBox(
        width: width,
        height: width * 1.42,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: book['coverAvailable'] == true
              ? Image.network(
                  Uri.parse('${state.server}/api/library/v1')
                      .replace(
                        queryParameters: {
                          'resource': 'cover',
                          'id': field(book, 'id'),
                          'v': field(book, 'sourceSha256'),
                        },
                      )
                      .toString(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stack) => placeholder(),
                )
              : placeholder(),
        ),
      ),
    );
  }
}

class PublicationDetails extends StatelessWidget {
  const PublicationDetails({
    super.key,
    required this.state,
    required this.book,
  });
  final AppState state;
  final Json book;
  void _read(BuildContext context, int page) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PublicationReader(
        state: state,
        bookId: field(book, 'id'),
        initialPage: page,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('About this book'))),
    body: ListView(
      padding: pagePadding,
      children: [
        Center(
          child: BookCover(state: state, book: book),
        ),
        const SizedBox(height: 26),
        Text(
          field(book, 'title'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: headingFont(context),
            fontSize: 30,
            height: 1.3,
          ),
        ),
        if (field(book, 'author').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(field(book, 'author'), textAlign: TextAlign.center),
          ),
        const SizedBox(height: 12),
        Text(
          '${book['pageCount']} ${state.t('pages')} · ${languageNames[field(book, 'languageCode')] ?? field(book, 'languageCode')}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 26),
        if (book['availability'] == 'readable')
          FilledButton.icon(
            onPressed: () => _read(
              context,
              (state.storage.getInt(publicationProgressKey(book)) ?? 1).clamp(
                book['format'] == 'scan'
                    ? 1
                    : number(
                        book,
                        'firstTextPage',
                      ).clamp(1, number(book, 'pageCount')),
                number(book, 'pageCount'),
              ),
            ),
            icon: const Icon(Icons.menu_book_rounded),
            label: Text(
              state.t(
                state.storage.containsKey(publicationProgressKey(book))
                    ? 'Continue reading'
                    : 'Start reading',
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (book['availability'] == 'readable' && book['format'] != 'scan')
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PublicationSearch(state: state, book: book),
              ),
            ),
            icon: const Icon(Icons.search_rounded),
            label: Text(state.t('Search this book')),
          ),
        const SizedBox(height: 20),
        Text(
          state.t(
            book['availability'] == 'readable'
                ? 'Choose a comfortable text size and appearance.'
                : 'This book is not available in the app yet.',
          ),
          style: const TextStyle(height: 1.7),
        ),
        if (book['availability'] != 'readable' &&
            field(book, 'sourceUrl').isNotEmpty)
          TextButton.icon(
            onPressed: () => openPublishedLink(field(book, 'sourceUrl')),
            icon: const Icon(Icons.open_in_new),
            label: Text(state.t('Read on publisher’s website')),
          ),
        if (publicationContents(book).isNotEmpty)
          SectionHeading(state.t('Contents')),
        if (publicationContents(book).isNotEmpty)
          PublicationContentsList(
            state: state,
            book: book,
            shrinkWrap: true,
            onSelected: (page) {
              if (book['availability'] == 'readable') {
                _read(context, page);
              } else if (field(book, 'sourceUrl').isNotEmpty) {
                final source = Uri.parse(field(book, 'sourceUrl'));
                openPublishedLink(
                  source.replace(fragment: 'page=$page').toString(),
                );
              }
            },
          ),
      ],
    ),
  );
}

class PublicationReader extends StatefulWidget {
  const PublicationReader({
    super.key,
    required this.state,
    required this.bookId,
    this.initialPage = 1,
  });
  final AppState state;
  final String bookId;
  final int initialPage;
  @override
  State<PublicationReader> createState() => _PublicationReaderState();
}

class OriginalPublicationPage extends StatefulWidget {
  const OriginalPublicationPage({
    super.key,
    required this.state,
    required this.book,
    required this.page,
    required this.onZoomChanged,
  });
  final AppState state;
  final Json book;
  final int page;
  final ValueChanged<bool> onZoomChanged;
  @override
  State<OriginalPublicationPage> createState() =>
      _OriginalPublicationPageState();
}

class _OriginalPublicationPageState extends State<OriginalPublicationPage> {
  final zoom = TransformationController();
  @override
  void dispose() {
    zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: zoom,
    minScale: 1,
    maxScale: 5,
    onInteractionUpdate: (_) =>
        widget.onZoomChanged(zoom.value.getMaxScaleOnAxis() > 1.01),
    child: SizedBox.expand(
      child: Image.network(
        publicationImage(widget.state, widget.book, widget.page),
        fit: BoxFit.contain,
        semanticLabel: '${widget.state.t('Page')} ${widget.page}',
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : Center(
                child: CircularProgressIndicator(
                  value: progress.expectedTotalBytes == null
                      ? null
                      : progress.cumulativeBytesLoaded /
                            progress.expectedTotalBytes!,
                ),
              ),
        errorBuilder: (_, error, stack) => Center(
          child: FilledButton.icon(
            icon: const Icon(Icons.refresh_rounded),
            label: Text(widget.state.t('Retry')),
            onPressed: () async {
              await NetworkImage(
                publicationImage(widget.state, widget.book, widget.page),
              ).evict();
              if (mounted) setState(() {});
            },
          ),
        ),
      ),
    ),
  );
}

class _PublicationReaderState extends State<PublicationReader> {
  late int page = widget.initialPage < 1 ? 1 : widget.initialPage;
  Offset? swipeStart;
  Duration swipeTime = Duration.zero;
  int? swipePointer;
  bool imageZoomed = false;
  final scroll = ScrollController();
  final List<TapGestureRecognizer> referenceGestures = [];
  Json? currentBook;
  late final ads = AdsController(
    state.api,
    deviceSample: AdsController.deviceTestBuild,
  );
  AppState get state => widget.state;
  Json get entry => {
    'id': 'publication:${widget.bookId}:$page',
    'kind': 'publication',
    'bookId': widget.bookId,
    'page': page,
    'title': field(currentBook ?? {}, 'title'),
    'subtitle': '${state.t('Page')} $page',
    'sourceSha256': field(currentBook ?? {}, 'sourceSha256'),
    if (currentBook != null)
      'chapter': publicationContents(
        currentBook!,
      ).where((c) => number(c, 'page') <= page).lastOrNull?['title'],
  };
  Json get selectionSource => {
    ...entry,
    'language': field(currentBook ?? {}, 'languageCode'),
    'edition': widget.bookId,
    'sourceUrl': field(currentBook ?? {}, 'sourceUrl'),
    'sourceSha256': field(currentBook ?? {}, 'sourceSha256'),
  };
  Future<Json> load() async {
    final requestedPage = page;
    // Cached API responses can complete synchronously during a child rebuild.
    await Future<void>.delayed(Duration.zero);
    final details = await publicationRequest(state, 'book', {
      'id': widget.bookId,
    });
    final metadata = Map<String, dynamic>.from(details['book']);
    final count = number(metadata, 'pageCount');
    if (count < 1) throw const ApiFailure('CONTENT_UNAVAILABLE');
    final target = requestedPage.clamp(1, count);
    if (mounted && page == requestedPage) {
      setState(() {
        currentBook = metadata;
        page = target;
      });
    }
    final data = await publicationRequest(state, 'page', {
      'id': widget.bookId,
      'page': '$target',
      'v': field(metadata, 'sourceSha256'),
    });
    if (mounted && page == target) {
      await state.storage.setInt(publicationProgressKey(metadata), target);
      if (mounted && page == target) await state.record(entry);
      for (final adjacent in [target - 1, target + 1]) {
        if (adjacent >= 1 && adjacent <= count) {
          unawaited(
            publicationRequest(state, 'page', {
              'id': widget.bookId,
              'page': '$adjacent',
              'v': field(metadata, 'sourceSha256'),
            }).then<void>((_) {}, onError: (Object _) {}),
          );
        }
      }
    }
    return data;
  }

  @override
  void dispose() {
    ads.dispose();
    for (final gesture in referenceGestures) {
      gesture.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  void go(int value) {
    final count = currentBook == null
        ? null
        : number(currentBook!, 'pageCount');
    if (value < 1 || (count != null && value > count) || page == value) return;
    ads.deactivate();
    imageZoomed = false;
    setState(() => page = value);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> contents() async {
    final book = currentBook;
    if (book == null) return;
    var query = '';
    final target = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: StatefulBuilder(
          builder: (context, update) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.t('Contents'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: TextField(
                  decoration: InputDecoration(
                    labelText: state.t('Search chapters'),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                  onChanged: (value) => update(() => query = value.trim()),
                ),
              ),
              Expanded(
                child: PublicationContentsList(
                  state: state,
                  book: book,
                  currentPage: page,
                  query: query,
                  onSelected: (value) => Navigator.pop(context, value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && target != null) go(target);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          currentBook == null ? state.t('Books') : field(currentBook!, 'title'),
          maxLines: 2,
          style: const TextStyle(fontSize: 18, height: 1.2),
          overflow: TextOverflow.ellipsis,
        ),
        toolbarHeight: 72,
        actions: [
          if (publicationContents(currentBook ?? {}).isNotEmpty)
            IconButton(
              tooltip: state.t('Contents'),
              icon: const Icon(Icons.toc_rounded),
              onPressed: contents,
            ),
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
            tooltip: state.t('Save bookmark'),
            onPressed: currentBook == null
                ? null
                : () => state.toggleSaved(entry),
            icon: Icon(
              state.isSaved(field(entry, 'id'))
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
      body: RequestView(
        state: state,
        cacheKey: '${state.server}:${widget.bookId}:$page',
        load: load,
        builder: (data) {
          for (final gesture in referenceGestures) {
            gesture.dispose();
          }
          referenceGestures.clear();
          final book = Map<String, dynamic>.from(data['book']);
          final content = Map<String, dynamic>.from(data['page']);
          final count = number(book, 'pageCount');
          final readingBlocks = publicationReadingBlocks(book, content);
          final isContentsPage = (book['contentsPages'] as List? ?? [])
              .contains(page);
          final pageChapters = publicationContents(
            book,
          ).where((c) => number(c, 'tocPage') == page).toList();
          return Column(
            children: [
              Expanded(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) {
                    if (event.kind == PointerDeviceKind.touch &&
                        swipePointer == null) {
                      swipePointer = event.pointer;
                      swipeStart = event.position;
                      swipeTime = event.timeStamp;
                    } else {
                      swipeStart = null;
                    }
                  },
                  onPointerUp: (event) {
                    if (event.pointer != swipePointer) return;
                    final start = swipeStart;
                    swipeStart = null;
                    swipePointer = null;
                    if (start == null ||
                        imageZoomed ||
                        event.timeStamp - swipeTime >= kLongPressTimeout) {
                      return;
                    }
                    final distance = event.position - start;
                    if (distance.dx.abs() >= 60 &&
                        distance.dx.abs() > distance.dy.abs() * 1.5) {
                      go(page + (distance.dx < 0 ? 1 : -1));
                    }
                  },
                  onPointerCancel: (_) {
                    swipeStart = null;
                    swipePointer = null;
                  },
                  child: content['image'] == true
                      ? OriginalPublicationPage(
                          key: ValueKey('${widget.bookId}:$page'),
                          state: state,
                          book: book,
                          page: page,
                          onZoomChanged: (value) => imageZoomed = value,
                        )
                      : isContentsPage && publicationContents(book).isNotEmpty
                      ? PublicationContentsList(
                          key: ValueKey('contents-page:$page'),
                          state: state,
                          book: {
                            ...book,
                            if (pageChapters.isNotEmpty)
                              'contents': pageChapters,
                          },
                          onSelected: go,
                        )
                      : readingBlocks.isEmpty
                      ? content['layoutStatus'] == 'no-reading-text' ||
                                (content['paragraphs'] as List? ?? [])
                                    .isNotEmpty ||
                                content['textStatus'] == 'extracted'
                            ? _PublicationEmptyPage(
                                state: state,
                                onNext: page < count
                                    ? () => go(page + 1)
                                    : null,
                              )
                            : EmptyReading(
                                state: state,
                                messageKey:
                                    'Text for this page is not available yet.',
                              )
                      : ReadingSelection(
                          key: ValueKey(
                            'publication-selection:${widget.bookId}:$page',
                          ),
                          state: state,
                          source: selectionSource,
                          child: ListView(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      field(book, 'title'),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        height: 1.5,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    for (final block in readingBlocks)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 20,
                                        ),
                                        child: Semantics(
                                          header: block['kind'] == 'heading',
                                          child: Text.rich(
                                            _linkedText(
                                              context,
                                              book,
                                              field(block, 'text'),
                                            ),
                                            style: block['kind'] == 'heading'
                                                ? readingStyle(state).copyWith(
                                                    fontSize:
                                                        (state.readerSize * 1.2)
                                                            .clamp(22, 34),
                                                    height: 1.3,
                                                    fontWeight: FontWeight.w600,
                                                  )
                                                : readingStyle(state),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 0,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PolicyBanner(
                        controller: ads,
                        eligibility: AdEligibility(
                          placementKey: '${widget.bookId}:$page',
                          contentLanguages: {
                            field(book, 'languageCode'),
                            state.language,
                          },
                          rightsApproved:
                              book['rights'] is Map &&
                              book['rights']['status'] == 'authorized' &&
                              book['rights']['appRedistribution'] == true,
                          placementApproved: AdsController.deviceTestBuild,
                          hasContent:
                              content['image'] != true &&
                              !isContentsPage &&
                              readingBlocks.any(
                                (block) =>
                                    field(block, 'text').trim().isNotEmpty,
                              ),
                        ),
                      ),
                      LinearProgressIndicator(value: page / count),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton(
                            tooltip: state.t('Previous page'),
                            onPressed: page > 1 ? () => go(page - 1) : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Expanded(
                            child: TextButton(
                              onPressed: () => jump(count),
                              child: Text(
                                '${state.t('Page')} $page / $count',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: state.t('Next page'),
                            onPressed: page < count ? () => go(page + 1) : null,
                            icon: const Icon(Icons.chevron_right_rounded),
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
  TextSpan _linkedText(BuildContext context, Json book, String text) {
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in scriptureTextMatches(text)) {
      if (match.start < offset) continue;
      spans.add(
        highlightedReadingText(
          state,
          entry,
          text.substring(offset, match.start),
        ),
      );
      final gesture = TapGestureRecognizer()
        ..onTap = () => openScriptureLink(
          context,
          state,
          'rcasda://bible?reference=${Uri.encodeComponent(match.label)}',
          {},
        );
      referenceGestures.add(gesture);
      spans.add(
        TextSpan(
          text: match.label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            decoration: TextDecoration.underline,
          ),
          recognizer: gesture,
        ),
      );
      offset = match.end;
    }
    spans.add(highlightedReadingText(state, entry, text.substring(offset)));
    return TextSpan(children: spans);
  }

  Future<void> jump(int count) async {
    final controller = TextEditingController(text: '$page');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(state.t('Go to page')),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(labelText: '${state.t('Page')} 1–$count'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(state.t('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(controller.text);
              if (n != null && n >= 1 && n <= count) Navigator.pop(context, n);
            },
            child: Text(state.t('Open')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) go(value);
  }
}

class _PublicationEmptyPage extends StatelessWidget {
  const _PublicationEmptyPage({required this.state, this.onNext});
  final AppState state;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_stories_outlined,
            size: 36,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 20),
          Text(
            state.t('No reading text on this page.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, height: 1.4),
          ),
          const SizedBox(height: 12),
          Text(
            state.t('Page numbers follow the original book.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              height: 1.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (onNext != null) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
              label: Text(state.t('Next page')),
            ),
          ],
        ],
      ),
    ),
  );
}

class PublicationSearch extends StatefulWidget {
  const PublicationSearch({super.key, required this.state, required this.book});
  final AppState state;
  final Json book;
  @override
  State<PublicationSearch> createState() => _PublicationSearchState();
}

class _PublicationSearchState extends State<PublicationSearch> {
  String query = '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.state.t('Search this book'))),
    body: Column(
      children: [
        Padding(
          padding: pagePadding,
          child: TextField(
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: widget.state.t('Search this book'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onSubmitted: (value) => setState(() => query = value.trim()),
          ),
        ),
        if (query.length >= 2)
          Expanded(
            child: RequestView(
              state: widget.state,
              cacheKey: query,
              load: () => publicationRequest(widget.state, 'search', {
                'id': field(widget.book, 'id'),
                'q': query,
              }),
              builder: (data) => ListView(
                padding: pagePadding,
                children: [
                  if (records(data['results']).isEmpty)
                    Text(widget.state.t('No results')),
                  for (final hit in records(data['results']))
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      title: Text('${widget.state.t('Page')} ${hit['page']}'),
                      subtitle: Text(
                        field(hit, 'snippet'),
                        style: const TextStyle(height: 1.6),
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PublicationReader(
                            state: widget.state,
                            bookId: field(widget.book, 'id'),
                            initialPage: number(hit, 'page'),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
