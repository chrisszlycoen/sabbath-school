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
      if (mounted && ticket == request) setState(() => results = found);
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Find verses'))),
    body: ListView(
      padding: pagePadding,
      children: [
        SectionHeading(state.t('Go to a verse')),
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
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('chapter:${book['id']}'),
          initialValue: chapter,
          decoration: InputDecoration(labelText: state.t('Chapter')),
          items: [
            for (var i = 1; i <= number(book, 'chapterCount'); i++)
              DropdownMenuItem(value: i, child: Text('$i')),
          ],
          onChanged: loading
              ? null
              : (v) {
                  setState(() => chapter = v!);
                  loadChapter();
                },
        ),
        const SizedBox(height: 12),
        if (verses.isNotEmpty)
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey('first:${book['id']}:$chapter:$first'),
                  initialValue: first,
                  decoration: InputDecoration(labelText: state.t('From verse')),
                  items: [
                    for (final v in verses)
                      DropdownMenuItem(
                        value: number(v, 'number'),
                        child: Text('${v['number']}'),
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
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey('last:${book['id']}:$chapter:$last'),
                  initialValue: last,
                  decoration: InputDecoration(labelText: state.t('To verse')),
                  items: [
                    for (final v in verses.where(
                      (v) => number(v, 'number') >= first,
                    ))
                      DropdownMenuItem(
                        value: number(v, 'number'),
                        child: Text('${v['number']}'),
                      ),
                  ],
                  onChanged: loading ? null : (v) => setState(() => last = v!),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        FilledButton(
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
          child: Text(state.t('Go to a verse')),
        ),
        OutlinedButton(
          onPressed: loading || verses.isEmpty
              ? null
              : () => setState(
                  () => results = [
                    ...results,
                    passage(
                      book,
                      chapter,
                      verses
                          .where(
                            (v) =>
                                number(v, 'number') >= first &&
                                number(v, 'number') <= last,
                          )
                          .toList(),
                    ),
                  ],
                ),
          child: Text(state.t('Add passage to group')),
        ),
        const Divider(height: 36),
        SectionHeading(state.t('Search verse group')),
        Text(
          state.t(
            'Separate passages with a semicolon. Example: John 3:16–18; Psalms 23:1–6; Romans 8:28',
          ),
        ),
        TextField(
          controller: query,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(labelText: state.t('References')),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: loading ? null : search,
          child: Text(state.t('Search verse group')),
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (results.isNotEmpty) ...[
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => savePassagesToNotebook(context, state, results),
            icon: const Icon(Icons.edit_note),
            label: Text(state.t('Save all to notebook')),
          ),
          for (final p in results)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field(p, 'label'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      field(p, 'text'),
                      style: readingStyle(state),
                    ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () =>
                              savePassagesToNotebook(context, state, [p]),
                          child: Text(state.t('Save to notebook')),
                        ),
                        TextButton(
                          onPressed: () => setState(() => results.remove(p)),
                          child: Text(state.t('Remove section')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    ),
  );
}
