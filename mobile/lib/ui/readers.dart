import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'hymn_audio.dart';
import 'settings.dart';

class BiblePage extends StatefulWidget {
  const BiblePage({super.key, required this.state});
  final AppState state;
  @override
  State<BiblePage> createState() => _BiblePageState();
}

class _BiblePageState extends State<BiblePage> {
  String? language;
  int catalogueRevision = 0;
  AppState get state => widget.state;

  void refreshCatalogue() {
    state.api.clearCatalogue(state.language);
    setState(() => catalogueRevision++);
  }

  @override
  Widget build(BuildContext context) => RequestView(
    state: state,
    cacheKey: '${state.server}:${state.language}:catalog:$catalogueRevision',
    load: () => state.api.catalogue(state.language),
    builder: (data) {
      final editions = records(data['translations'])
          .where(
            (item) =>
                item['languageCode'] == (language ?? state.language) &&
                !['helloao-kin_ruf', 'supplied-rw-nt'].contains(item['id']),
          )
          .toList();
      return ListView(
        padding: pagePadding,
        children: [
          SectionHeading(state.t('Choose a published edition to read.')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in languageNames.entries)
                ChoiceChip(
                  label: Text(item.value),
                  selected: (language ?? state.language) == item.key,
                  onSelected: (_) => setState(() => language = item.key),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: refreshCatalogue,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(state.t('Refresh')),
            ),
          ),
          if (editions.isEmpty)
            EmptyReading(
              state: state,
              messageKey:
                  'No Bible edition is available in this language yet. Choose another language or refresh.',
              onRetry: refreshCatalogue,
            ),
          for (final edition in editions)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(18),
                  leading: const Icon(Icons.menu_book_rounded),
                  title: Text(
                    field(edition, 'name'),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      number(edition, 'verseCount') == 0 ||
                              edition['verificationStatus'] == 'UNAVAILABLE'
                          ? state.t('This edition is not available yet.')
                          : edition['id'] == 'helloao-kin_ruf'
                          ? state.t('New Testament only · Rufumbira (Uganda)')
                          : '${field(edition, 'language')} · ${edition['bookCount']} ${state.t('books')}',
                      style: const TextStyle(height: 1.6),
                    ),
                  ),
                  onTap: () {
                    if (number(edition, 'verseCount') > 0 &&
                        edition['verificationStatus'] != 'UNAVAILABLE') {
                      state.storage.setString(
                        'bibleEdition:${state.language}',
                        field(edition, 'id'),
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              BooksPage(state: state, edition: edition),
                        ),
                      );
                    } else {
                      showDialog<void>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text(field(edition, 'name')),
                          content: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  state.t('This edition is not available yet.'),
                                ),
                                const SizedBox(height: 12),
                                SourceNote(state: state, data: edition),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(state.t('Close')),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
        ],
      );
    },
  );
}

class BooksPage extends StatelessWidget {
  const BooksPage({super.key, required this.state, required this.edition});
  final AppState state;
  final Json edition;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(field(edition, 'abbreviation'))),
    body: RequestView(
      state: state,
      cacheKey: '${state.server}:${edition['id']}',
      load: () => state.api.read('books', state.language, {
        'translation': field(edition, 'id'),
      }),
      builder: (data) {
        final books = records(data['books']);
        return ListView(
          padding: pagePadding,
          children: [
            Text(
              field(edition, 'name'),
              style: const TextStyle(fontFamily: 'serif', fontSize: 28),
            ),
            if (edition['verificationStatus'] != 'VERIFIED') ...[
              const SizedBox(height: 16),
              SourceNote(state: state, data: edition),
            ],
            for (final testament in [
              ('OT', 'Old Testament'),
              ('NT', 'New Testament'),
            ]) ...[
              SectionHeading(state.t(testament.$2)),
              for (final book in books.where(
                (book) => book['testament'] == testament.$1,
              ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(field(book, 'name')),
                  subtitle: Text(
                    '${number(book, 'chapterCount')} ${state.t('chapters')}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _chapters(context, book),
                ),
            ],
          ],
        );
      },
    ),
  );

  void _chapters(BuildContext context, Json book) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: ListView(
          padding: pagePadding,
          shrinkWrap: true,
          children: [
            SectionHeading(field(book, 'name')),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (
                  var chapter = 1;
                  chapter <= number(book, 'chapterCount');
                  chapter++
                )
                  SizedBox(
                    width: 54,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BibleReader(
                              state: state,
                              translation: field(edition, 'id'),
                              book: field(book, 'id'),
                              chapter: chapter,
                              title: field(book, 'name'),
                            ),
                          ),
                        );
                      },
                      child: Text('$chapter'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class BibleReader extends StatelessWidget {
  const BibleReader({
    super.key,
    required this.state,
    required this.translation,
    required this.book,
    required this.chapter,
    this.title = '',
    this.firstVerse,
    this.lastVerse,
  });
  final AppState state;
  final String translation, book, title;
  final int chapter;
  final int? firstVerse, lastVerse;
  Json get item => {
    'id': 'chapter:$translation:$book:$chapter',
    'kind': 'chapter',
    'title': '${title.isEmpty ? book : title} $chapter',
    'translation': translation,
    'book': book,
    'chapter': chapter,
  };
  Future<Json> _load() async {
    final data = await state.api.read('chapter', state.language, {
      'translation': translation,
      'book': book,
      'bookName': title,
      'chapter': '$chapter',
    });
    await state.record({
      ...item,
      'title': '${data['bookName']} $chapter',
      'subtitle': field(
        Map<String, dynamic>.from(data['translation']),
        'abbreviation',
      ),
    });
    return data;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text('${title.isEmpty ? book : title} $chapter'),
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
            tooltip: state.t(
              state.isSaved(field(item, 'id'))
                  ? 'Remove bookmark'
                  : 'Bookmark verse',
            ),
            onPressed: () => state.toggleSaved(item),
            icon: Icon(
              state.isSaved(field(item, 'id'))
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
      body: RequestView(
        state: state,
        cacheKey: '${state.server}:$translation:$book:$chapter',
        load: _load,
        builder: (data) {
          final edition = Map<String, dynamic>.from(data['translation']);
          return ListView(
            padding: pagePadding,
            children: [
              Text(
                field(edition, 'name'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  height: 1.6,
                ),
              ),
              if (edition['verificationStatus'] != 'VERIFIED')
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SourceNote(state: state, data: edition),
                ),
              const SizedBox(height: 18),
              if (firstVerse != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Text(
                    '${state.t('Selected passage')} · ${data['bookName']} $chapter:$firstVerse${lastVerse != null && lastVerse != firstVerse ? '–$lastVerse' : ''}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      height: 1.6,
                    ),
                  ),
                ),
              for (final verse in [
                if (firstVerse != null)
                  ...records(data['verses']).where(
                    (v) =>
                        number(v, 'number') >= firstVerse! &&
                        (lastVerse == null ||
                            number(v, 'number') <= lastVerse!),
                  ),
                if (firstVerse == null) ...records(data['verses']),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${verse['number']}  ',
                              style: TextStyle(
                                fontSize: state.readerSize * .75,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            TextSpan(text: field(verse, 'text')),
                          ],
                        ),
                        style: readingStyle(state),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          tooltip: state.t('Actions for {reference}', {
                            'reference':
                                '${data['bookName']} $chapter:${verse['number']}',
                          }),
                          onPressed: () => _verseActions(context, data, verse),
                          icon: const Icon(Icons.more_horiz_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: chapter > 1
                        ? () => _navigate(context, chapter - 1)
                        : null,
                    child: Text(state.t('Previous')),
                  ),
                  FilledButton(
                    onPressed: chapter < number(data, 'chapterCount')
                        ? () => _navigate(context, chapter + 1)
                        : null,
                    child: Text(state.t('Next')),
                  ),
                ],
              ),
              if (firstVerse != null)
                TextButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => BibleReader(
                        state: state,
                        translation: translation,
                        book: book,
                        chapter: chapter,
                        title: title,
                      ),
                    ),
                  ),
                  child: Text(state.t('Read the full chapter')),
                ),
              const SizedBox(height: 24),
              SourceNote(state: state, data: edition),
            ],
          );
        },
      ),
    ),
  );
  void _navigate(BuildContext context, int next) => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BibleReader(
        state: state,
        translation: translation,
        book: book,
        chapter: next,
        title: title,
      ),
    ),
  );

  void _verseActions(BuildContext context, Json data, Json verse) {
    final ref = '${data['bookName']} $chapter:${verse['number']}';
    final entry = {
      ...item,
      'id': 'verse:$translation:$book:$chapter:${verse['number']}',
      'title': ref,
      'subtitle': field(
        Map<String, dynamic>.from(data['translation']),
        'abbreviation',
      ),
    };
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeading(ref),
              ListTile(
                leading: const Icon(Icons.bookmark_border_rounded),
                title: Text(
                  state.t(
                    state.isSaved(field(entry, 'id'))
                        ? 'Remove bookmark'
                        : 'Bookmark verse',
                  ),
                ),
                onTap: () {
                  state.toggleSaved(entry);
                  Navigator.pop(sheetContext);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: Text(state.t('Copy verse')),
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          '${field(verse, 'text')}\n$ref · ${entry['subtitle']}',
                    ),
                  );
                  Navigator.pop(sheetContext);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(state.t('Verse copied'))),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(state.t('Add personal note')),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  if (!state.isSaved(field(entry, 'id'))) {
                    await state.toggleSaved(entry);
                  }
                  if (context.mounted) editNote(context, state, entry);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HymnalPage extends StatelessWidget {
  const HymnalPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => RequestView(
    state: state,
    cacheKey: '${state.server}:${state.language}:catalog',
    load: () => state.api.catalogue(state.language),
    builder: (data) => readableHymnCollections(data).length == 1
        ? HymnList(
            state: state,
            collection: readableHymnCollections(data).single,
            embedded: true,
          )
        : ListView(
            padding: pagePadding,
            children: [
              SectionHeading(
                state.t('Choose a collection. Search by title or hymn number.'),
              ),
              for (final collection in records(
                data['collections'],
              ).where((item) => item['id'] != 'hymnary-pd-en'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(18),
                      leading: const Icon(Icons.music_note_rounded),
                      title: Text(
                        field(collection, 'name'),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${state.t('Hymns: {count}', {'count': number(collection, 'hymnCount')})}\n${state.t(collection['verificationStatus'] == 'VERIFIED' ? 'Verified' : 'Pending review')}',
                          style: const TextStyle(height: 1.6),
                        ),
                      ),
                      onTap: () {
                        if (number(collection, 'hymnCount') > 0 &&
                            collection['verificationStatus'] != 'UNAVAILABLE') {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => HymnList(
                                state: state,
                                collection: collection,
                              ),
                            ),
                          );
                        } else {
                          showDialog<void>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: Text(field(collection, 'name')),
                              content: SingleChildScrollView(
                                child: SourceNote(
                                  state: state,
                                  data: collection,
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(state.t('Close')),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
  );
}

List<Json> readableHymnCollections(Json data) => records(data['collections'])
    .where(
      (item) =>
          item['id'] != 'hymnary-pd-en' &&
          number(item, 'hymnCount') > 0 &&
          item['verificationStatus'] != 'UNAVAILABLE',
    )
    .toList();

class HymnList extends StatefulWidget {
  const HymnList({
    super.key,
    required this.state,
    required this.collection,
    this.embedded = false,
  });
  final AppState state;
  final Json collection;
  final bool embedded;
  @override
  State<HymnList> createState() => _HymnListState();
}

class _HymnListState extends State<HymnList> {
  String query = '';
  int page = 1;
  Timer? debounce;
  final controller = TextEditingController();
  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: Text(field(widget.collection, 'name'))),
      body: Column(
        children: [
          if (widget.embedded)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                field(widget.collection, 'name'),
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 25,
                  height: 1.3,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: state.t('Search hymns'),
                hintText: state.t('Search by title, number or first line…'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (value) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 350), () {
                  if (mounted) {
                    setState(() {
                      query = value.trim();
                      page = 1;
                    });
                  }
                });
              },
            ),
          ),
          Expanded(
            child: RequestView(
              state: state,
              cacheKey:
                  '${state.server}:${widget.collection['id']}:$query:$page',
              load: () => state.api.read('hymns', state.language, {
                'collection': field(widget.collection, 'id'),
                'q': query,
                'page': '$page',
              }),
              builder: (data) => ListView(
                padding: pagePadding,
                children: [
                  if (widget.collection['verificationStatus'] != 'VERIFIED')
                    SourceNote(state: state, data: widget.collection),
                  if (records(data['hymns']).isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(state.t('No hymn found')),
                    ),
                  for (final hymn in records(data['hymns']))
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      leading: SizedBox(
                        width: 44,
                        child: Text(
                          '${hymn['number']}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        field(hymn, 'title'),
                        style: const TextStyle(fontSize: 17),
                      ),
                      subtitle: Text(
                        field(hymn, 'firstLine'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => HymnReader(
                            state: state,
                            collection: field(widget.collection, 'id'),
                            hymnNumber: number(hymn, 'number'),
                            title: field(hymn, 'title'),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    '${state.t('Page')} $page / ${data['pages']}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    runSpacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: page > 1
                            ? () => setState(() => page--)
                            : null,
                        child: Text(state.t('Previous')),
                      ),
                      FilledButton(
                        onPressed: page < number(data, 'pages')
                            ? () => setState(() => page++)
                            : null,
                        child: Text(state.t('Next')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HymnReader extends StatelessWidget {
  const HymnReader({
    super.key,
    required this.state,
    required this.collection,
    required this.hymnNumber,
    this.title = '',
  });
  final AppState state;
  final String collection, title;
  final int hymnNumber;
  Json get item => {
    'id': 'hymn:$collection:$hymnNumber',
    'kind': 'hymn',
    'title': title,
    'collection': collection,
    'number': hymnNumber,
  };
  Future<Json> _load() async {
    final data = await state.api.read('hymn', state.language, {
      'collection': collection,
      'number': '$hymnNumber',
    });
    await state.record({
      ...item,
      'title': field(Map<String, dynamic>.from(data['hymn']), 'title'),
    });
    return data;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text('${state.t('Hymnal')} · $hymnNumber'),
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
            tooltip: state.t('Save hymn'),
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
        cacheKey: '${state.server}:$collection:$hymnNumber',
        load: _load,
        builder: (data) {
          final hymn = Map<String, dynamic>.from(data['hymn']);
          final recording = state.hymnRecording(collection, hymnNumber);
          final audioPath = field(hymn, 'audioUrl').isNotEmpty
              ? field(hymn, 'audioUrl')
              : recording == null
              ? ''
              : '/api/hymn-audio/v1?number=$recording';
          return ListView(
            padding: pagePadding,
            children: [
              Text(
                field(hymn, 'title'),
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 30,
                  height: 1.3,
                ),
              ),
              if (audioPath.isNotEmpty)
                HymnAudio(
                  key: ValueKey('$collection:$hymnNumber:${state.server}'),
                  state: state,
                  url:
                      '${state.server.replaceAll(RegExp(r"/$"), "")}$audioPath',
                ),
              if (field(hymn, 'author').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(field(hymn, 'author')),
                ),
              const SizedBox(height: 28),
              for (final stanza in records(hymn['stanzas']))
                Padding(
                  padding: const EdgeInsets.only(bottom: 26),
                  child: SelectableText(
                    '${stanza['kind'] == 'chorus' ? '${state.t('Chorus')}\n' : ''}${field(stanza, 'text')}',
                    style: readingStyle(state),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: hymnNumber > 1
                        ? () => _next(context, hymnNumber - 1)
                        : null,
                    child: Text(state.t('Previous')),
                  ),
                  FilledButton(
                    onPressed:
                        hymnNumber <
                            number(
                              Map<String, dynamic>.from(hymn['collection']),
                              'hymnCount',
                            )
                        ? () => _next(context, hymnNumber + 1)
                        : null,
                    child: Text(state.t('Next')),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SourceNote(
                state: state,
                data: Map<String, dynamic>.from(hymn['collection']),
              ),
            ],
          );
        },
      ),
    ),
  );

  void _next(BuildContext context, int value) => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          HymnReader(state: state, collection: collection, hymnNumber: value),
    ),
  );
}

Future<void> editNote(BuildContext context, AppState state, Json entry) async {
  final existing = state.saved
      .where((item) => item['id'] == entry['id'])
      .firstOrNull;
  final controller = TextEditingController(
    text: existing?['note']?.toString() ?? '',
  );
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(state.t('Personal note')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(field(entry, 'title')),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                hintText: state.t('What stood out to you?'),
              ),
            ),
            const SizedBox(height: 12),
            Text(state.t('Saved on this device.')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(state.t('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(state.t('Save note')),
        ),
      ],
    ),
  );
  if (result != null) await state.saveNote(field(entry, 'id'), result);
  controller.dispose();
}
