import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'adaptive_layout.dart';
import 'settings.dart';

Future<Json> publicationRequest(
  AppState state,
  String resource, [
  Map<String, String> query = const {},
]) => state.api.get('/api/library/v1', {'resource': resource, ...query});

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
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RequestView(
      state: state,
      cacheKey: '${state.server}:publications',
      load: () => publicationRequest(state, 'catalog'),
      builder: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(state.t('Books in Kinyarwanda')),
          Text(
            state.t('Choose a book. Your place is saved as you read.'),
            style: const TextStyle(height: 1.6),
          ),
          const SizedBox(height: 18),
          AdaptiveTiles(
            children: [
              for (final book in records(data['books']))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PublicationDetails(state: state, book: book),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BookCover(book: book, width: 78),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    field(book, 'title'),
                                    style: TextStyle(
                                      fontFamily: headingFont(context),
                                      fontSize: 21,
                                      height: 1.3,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (field(book, 'author').isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(field(book, 'author')),
                                    ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${book['pageCount']} ${state.t('pages')} · Ikinyarwanda',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      height: 1.5,
                                    ),
                                  ),
                                  if (state.storage.containsKey(
                                    'publication:${book['id']}',
                                  ))
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        '${state.t('Continue reading')} · ${state.t('Page')} ${state.storage.getInt('publication:${book['id']}')}',
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.book, this.width = 130});
  final Json book;
  final double width;
  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF74313C),
      Color(0xFF304D4A),
      Color(0xFF344664),
      Color(0xFF66503D),
    ];
    final index =
        field(book, 'id').codeUnits.fold(0, (sum, n) => sum + n) %
        colors.length;
    return Semantics(
      label: field(book, 'title'),
      image: true,
      child: Container(
        width: width,
        height: width * 1.42,
        padding: EdgeInsets.all(width * .12),
        decoration: BoxDecoration(
          color: colors[index],
          borderRadius: BorderRadius.circular(5),
          border: Border(
            left: BorderSide(
              color: Colors.black.withValues(alpha: .2),
              width: 6,
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_stories_outlined, color: Color(0xFFECD6B1)),
            SizedBox(height: width * .12),
            ExcludeSemantics(
              child: Text(
                field(book, 'title'),
                // Decorative cover type; the accessible title beside it scales.
                textScaler: TextScaler.noScaling,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: headingFont(context),
                  color: const Color(0xFFFFF3DD),
                  fontSize: width * .115,
                  height: 1.2,
                ),
              ),
            ),
          ],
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
        Center(child: BookCover(book: book)),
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
          '${book['pageCount']} ${state.t('pages')} · Ikinyarwanda',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 26),
        FilledButton.icon(
          onPressed: () => _read(
            context,
            state.storage.getInt('publication:${book['id']}') ?? 1,
          ),
          icon: const Icon(Icons.menu_book_rounded),
          label: Text(
            state.t(
              state.storage.containsKey('publication:${book['id']}')
                  ? 'Continue reading'
                  : 'Start reading',
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (book['format'] == 'text')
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
            book['format'] == 'scan'
                ? 'Original scanned pages. Pinch or use the zoom buttons to read closely.'
                : 'Adjust text size and appearance while reading. The source wording is preserved.',
          ),
          style: const TextStyle(height: 1.7),
        ),
        if (records(book['contents']).isNotEmpty)
          SectionHeading(state.t('Contents')),
        for (final chapter in records(book['contents']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(field(chapter, 'title')),
            trailing: Text('${chapter['page']}'),
            onTap: () => _read(context, number(chapter, 'page')),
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

class _PublicationReaderState extends State<PublicationReader> {
  late int page = widget.initialPage;
  final scroll = ScrollController();
  Json? currentBook;
  AppState get state => widget.state;
  Json get entry => {
    'id': 'publication:${widget.bookId}:$page',
    'kind': 'publication',
    'bookId': widget.bookId,
    'page': page,
    'title': field(currentBook ?? {}, 'title'),
    'subtitle': '${state.t('Page')} $page',
  };
  Future<Json> load() async {
    final data = await publicationRequest(state, 'page', {
      'id': widget.bookId,
      'page': '$page',
    });
    currentBook = Map<String, dynamic>.from(data['book']);
    await state.storage.setInt('publication:${widget.bookId}', page);
    await state.record(entry);
    return data;
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void go(int value) {
    setState(() => page = value);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          currentBook == null ? state.t('Books') : field(currentBook!, 'title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
          final book = Map<String, dynamic>.from(data['book']);
          final content = Map<String, dynamic>.from(data['page']);
          final count = number(book, 'pageCount');
          return Column(
            children: [
              Expanded(
                child: content['image'] == true
                    ? OriginalBookPage(
                        key: ValueKey('${widget.bookId}:$page'),
                        state: state,
                        book: book,
                        page: page,
                      )
                    : ListView(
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
                                for (final text
                                    in (content['paragraphs'] as List? ?? []))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 20),
                                    child: SelectableText(
                                      '$text',
                                      style: readingStyle(state),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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

class OriginalBookPage extends StatefulWidget {
  const OriginalBookPage({
    super.key,
    required this.state,
    required this.book,
    required this.page,
  });
  final AppState state;
  final Json book;
  final int page;
  @override
  State<OriginalBookPage> createState() => _OriginalBookPageState();
}

class _OriginalBookPageState extends State<OriginalBookPage> {
  final transform = TransformationController();
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void zoom(double factor) {
    final scale = (transform.value.getMaxScaleOnAxis() * factor).clamp(
      1.0,
      5.0,
    );
    transform.value = Matrix4.identity()..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: InteractiveViewer(
          transformationController: transform,
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image.network(
              publicationImage(widget.state, widget.book, widget.page),
              fit: BoxFit.contain,
              semanticLabel:
                  '${widget.book['title']} · ${widget.state.t('Page')} ${widget.page}',
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const Center(child: CircularProgressIndicator()),
              errorBuilder: (context, error, stack) => EmptyReading(
                state: widget.state,
                onRetry: () => setState(() {}),
              ),
            ),
          ),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: widget.state.t('Zoom out'),
            onPressed: () => zoom(1 / 1.4),
            icon: const Icon(Icons.zoom_out_rounded),
          ),
          TextButton(
            onPressed: () => transform.value = Matrix4.identity(),
            child: Text(widget.state.t('Fit page')),
          ),
          IconButton(
            tooltip: widget.state.t('Zoom in'),
            onPressed: () => zoom(1.4),
            icon: const Icon(Icons.zoom_in_rounded),
          ),
        ],
      ),
    ],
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
