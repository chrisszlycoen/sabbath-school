import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/scripture_reference.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'notebook.dart';
import 'readers.dart';

class VerseLookup extends StatefulWidget {
  const VerseLookup({
    super.key,
    required this.state,
    required this.edition,
    required this.books,
  });
  final AppState state;
  final Json edition;
  final List<Json> books;
  @override
  State<VerseLookup> createState() => _VerseLookupState();
}

class _VerseLookupState extends State<VerseLookup> {
  late Json book = widget.books.first;
  int chapter = 1, first = 1, last = 1;
  List<Json> verses = [], results = [];
  final query = TextEditingController();
  bool loading = false;
  bool grouped = false, choosing = false;
  final resultsAnchor = GlobalKey();
  String? error;
  int request = 0;
  AppState get state => widget.state;
  @override
  void initState() {
    super.initState();
    loadChapter();
  }

  @override
  void dispose() {
    request++;
    query.dispose();
    super.dispose();
  }

  Future<Json> read(Json book, int chapter) =>
      state.api.read('chapter', state.language, {
        'translation': field(widget.edition, 'id'),
        'book': field(book, 'id'),
        'bookName': field(book, 'name'),
        'chapter': '$chapter',
      });
  Future<void> loadChapter() async {
    final ticket = ++request;
    setState(() {
      loading = true;
      verses = [];
      error = null;
    });
    try {
      final data = await read(book, chapter);
      if (!mounted || ticket != request) return;
      setState(() {
        verses = records(data['verses']);
        first = number(verses.first, 'number');
        last = first;
      });
    } catch (_) {
      if (mounted && ticket == request) {
        setState(
          () => error = state.t(
            'Some content is unavailable. Please try again shortly.',
          ),
        );
      }
    } finally {
      if (mounted && ticket == request) setState(() => loading = false);
    }
  }

  Json passage(Json b, int c, List<Json> selected) => {
    'label':
        '${b['name']} $c:${selected.first['number']}${selected.length > 1 ? '–${selected.last['number']}' : ''}',
    'text': selected.map((v) => '${v['number']}  ${v['text']}').join('\n'),
    'book': field(b, 'id'),
    'bookName': field(b, 'name'),
    'chapter': c,
    'first': selected.first['number'],
    'last': selected.last['number'],
  };
  Future<void> search() async {
    FocusScope.of(context).unfocus();
    final ticket = ++request;
    setState(() {
      loading = true;
      error = null;
      results = [];
    });
    try {
      // Each semicolon/newline is checked so an unrecognised passage is never silently dropped.
      final inputs = query.text
          .split(RegExp(r'[;\n]+'))
          .where((s) => s.trim().isNotEmpty)
          .toList();
      if (inputs.isEmpty || inputs.length > 30) {
        throw const FormatException();
      }
      final references = <ScripturePassage>[];
      for (final input in inputs) {
        final parsed = parseLookupReferences(input);
        if (parsed.isEmpty) throw const FormatException();
        references.addAll(parsed);
      }
      if (references.length > 30) throw const FormatException();
      final cache = <String, Future<Json>>{};
      final found = await Future.wait(
        references.map((r) async {
          final b = widget.books
              .where(
                (b) =>
                    b['id'] == r.book ||
                    b['id'] == scriptureDatabaseIds[r.book] ||
                    scriptureBooks[r.book]!.any(
                      (n) => n.toLowerCase() == field(b, 'name').toLowerCase(),
                    ),
              )
              .firstOrNull;
          if (b == null ||
              r.chapter > number(b, 'chapterCount') ||
              (r.lastVerse != null &&
                  r.firstVerse != null &&
                  r.lastVerse! < r.firstVerse!)) {
            throw const FormatException();
          }
          final data = await (cache['${b['id']}:${r.chapter}'] ??= read(
            b,
            r.chapter,
          ));
          final all = records(data['verses']);
          final selected = all
              .where(
                (v) =>
                    (r.firstVerse == null ||
                        number(v, 'number') >= r.firstVerse!) &&
                    (r.lastVerse == null ||
                        number(v, 'number') <= r.lastVerse!),
              )
              .toList();
          if (selected.isEmpty ||
              (r.firstVerse != null &&
                  number(selected.first, 'number') != r.firstVerse) ||
              (r.lastVerse != null &&
                  number(selected.last, 'number') != r.lastVerse)) {
            throw const FormatException();
          }
          return passage(b, r.chapter, selected);
        }),
      );
      if (mounted && ticket == request) {
        setState(() => results = found);
        revealResults();
      }
    } on FormatException {
      if (mounted && ticket == request) {
        setState(
          () => error = state.t(
            'Check every reference. Use a semicolon between passages.',
          ),
        );
      }
    } catch (_) {
      if (mounted && ticket == request) {
        setState(
          () => error = state.t(
            'Some content is unavailable. Please try again shortly.',
          ),
        );
      }
    } finally {
      if (mounted && ticket == request) setState(() => loading = false);
    }
  }

  void revealResults() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || resultsAnchor.currentContext == null) return;
      Scrollable.ensureVisible(
        resultsAnchor.currentContext!,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        alignment: .1,
      );
    });
  }

  void addPassage() {
    FocusScope.of(context).unfocus();
    setState(() {
      results = [
        ...results,
        passage(
          book,
          chapter,
          verses
              .where(
                (v) =>
                    number(v, 'number') >= first && number(v, 'number') <= last,
              )
              .toList(),
        ),
      ];
      grouped = true;
      choosing = false;
    });
    revealResults();
  }

  Widget picker() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: field(book, 'id'),
            isExpanded: true,
            decoration: InputDecoration(labelText: state.t('Book')),
            items: [
              for (final b in widget.books)
                DropdownMenuItem(
                  value: field(b, 'id'),
                  child: Text(field(b, 'name')),
                ),
            ],
            onChanged: loading
                ? null
                : (id) {
                    setState(() {
                      book = widget.books.firstWhere((b) => b['id'] == id);
                      chapter = 1;
                    });
                    loadChapter();
                  },
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<int>(
            key: ValueKey('chapter:${field(book, 'id')}'),
            initialValue: chapter,
            isExpanded: true,
            decoration: InputDecoration(labelText: state.t('Chapter')),
            items: [
              for (var i = 1; i <= number(book, 'chapterCount'); i++)
                DropdownMenuItem(value: i, child: Text(i.toString())),
            ],
            onChanged: loading
                ? null
                : (v) {
                    setState(() => chapter = v!);
                    loadChapter();
                  },
          ),
          const SizedBox(height: 20),
          if (verses.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(
                      'first:${field(book, 'id')}:$chapter:$first',
                    ),
                    initialValue: first,
                    decoration: InputDecoration(
                      labelText: state.t('From verse'),
                    ),
                    items: [
                      for (final v in verses)
                        DropdownMenuItem(
                          value: number(v, 'number'),
                          child: Text(field(v, 'number')),
                        ),
                    ],
                    onChanged: loading
                        ? null
                        : (v) => setState(() {
                            first = v!;
                            if (last < first) last = first;
                          }),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(
                      'last:${field(book, 'id')}:$chapter:$last',
                    ),
                    initialValue: last,
                    decoration: InputDecoration(labelText: state.t('To verse')),
                    items: [
                      for (final v in verses.where(
                        (v) => number(v, 'number') >= first,
                      ))
                        DropdownMenuItem(
                          value: number(v, 'number'),
                          child: Text(field(v, 'number')),
                        ),
                    ],
                    onChanged: loading
                        ? null
                        : (v) => setState(() => last = v!),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 24),
          if (!grouped) ...[
            FilledButton.icon(
              onPressed: loading || verses.isEmpty
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => BibleReader(
                          state: state,
                          translation: field(widget.edition, 'id'),
                          book: field(book, 'id'),
                          title: field(book, 'name'),
                          chapter: chapter,
                          firstVerse: first,
                          lastVerse: last,
                        ),
                      ),
                    ),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(state.t('Go to a verse')),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: loading || verses.isEmpty ? null : addPassage,
              icon: const Icon(Icons.playlist_add_rounded),
              label: Text(
                state.t('Add passage to group'),
                textAlign: TextAlign.center,
              ),
            ),
          ] else
            FilledButton.icon(
              onPressed: loading || verses.isEmpty ? null : addPassage,
              icon: const Icon(Icons.add),
              label: Text(
                state.t('Add passage to group'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(state.t('Find verses'))),
      bottomNavigationBar: grouped && results.isNotEmpty
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: FilledButton.icon(
                  onPressed: () =>
                      savePassagesToNotebook(context, state, results),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: Text(
                    state.t('Save all to notebook'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(
                  state.t('One passage'),
                  textAlign: TextAlign.center,
                ),
              ),
              ButtonSegment(
                value: true,
                label: Text(
                  state.t('Verse group'),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            selected: {grouped},
            showSelectedIcon: false,
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(48, 56)),
            ),
            onSelectionChanged: (selection) =>
                setState(() => grouped = selection.first),
          ),
          const SizedBox(height: 24),
          if (!grouped) picker(),
          if (grouped) ...[
            Text(
              state.t('Separate passages with a semicolon.'),
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 15,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('verse-group-references'),
              controller: query,
              minLines: 3,
              maxLines: 6,
              style: TextStyle(
                fontFamily: state.fontFamily,
                fontSize: 18,
                height: 1.6,
              ),
              decoration: InputDecoration(
                labelText: state.t('References'),
                hintText: state.t('Example: John 3:16–18; Psalms 23:1–6'),
                alignLabelWithHint: true,
                contentPadding: const EdgeInsets.all(20),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: loading ? null : search,
              icon: const Icon(Icons.search_rounded),
              label: Text(
                state.t('Search verse group'),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                setState(() => choosing = !choosing);
                if (choosing && verses.isEmpty) loadChapter();
              },
              icon: Icon(
                choosing ? Icons.expand_less : Icons.menu_book_outlined,
              ),
              label: Text(state.t('Choose a passage')),
            ),
            if (choosing) ...[const SizedBox(height: 20), picker()],
          ],
          if (loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                error!,
                style: TextStyle(color: colors.error, height: 1.6),
              ),
            ),
          if (grouped && results.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              state.t('{count} passages', {'count': results.length}),
              key: resultsAnchor,
              style: TextStyle(
                fontFamily: state.fontFamily,
                fontSize: 23,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            for (final p in results) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              field(p, 'label'),
                              style: TextStyle(
                                fontFamily: state.fontFamily,
                                fontWeight: FontWeight.w700,
                                fontSize: 22,
                                height: 1.4,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: state.t('More options'),
                            onSelected: (_) =>
                                setState(() => results.remove(p)),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'remove',
                                child: Text(state.t('Remove passage')),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SelectableText(
                        field(p, 'text'),
                        style: readingStyle(state).copyWith(height: 1.8),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () =>
                            savePassagesToNotebook(context, state, [p]),
                        icon: const Icon(Icons.edit_note_rounded),
                        label: Text(state.t('Save to notebook')),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ],
        ],
      ),
    );
  }
}
