import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/scripture_reference.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'readers.dart';

Future<void> openScriptureLink(
  BuildContext context,
  AppState state,
  String url,
  Map<String, String> labels,
) async {
  final uri = Uri.tryParse(url.replaceAll('&amp;', '&'));
  final label = labels[url] ?? labels[url.replaceAll('&amp;', '&')] ?? '';
  var references = parseScriptureReferences(
    uri?.scheme == 'rcasda' ? uri!.queryParameters['reference'] ?? '' : label,
  );
  if (references.isEmpty && uri != null) {
    for (final key in ['search', 'q', 'ref', 'reference', 'passage']) {
      references = parseScriptureReferences(uri.queryParameters[key] ?? '');
      if (references.isNotEmpty) break;
    }
  }
  if (references.isEmpty) {
    // A malformed internal passage must never be handed to another app.
    if (uri?.scheme == 'rcasda') return;
    await openPublishedLink(url);
    return;
  }
  ScripturePassage? reference = references.first;
  if (references.length > 1 && context.mounted) {
    reference = await showModalBottomSheet<ScripturePassage>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: pagePadding,
          children: [
            SectionHeading(state.t('Choose a passage')),
            for (final value in references)
              ListTile(
                title: Text(value.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(sheet, value),
              ),
          ],
        ),
      ),
    );
  }
  if (reference == null || !context.mounted) return;
  final selected = reference;
  final defaultEdition = {
    'rw': 'bysb',
    'en': 'kjv',
    'fr': 'supplied-fr',
    'sw': 'supplied-sw',
  }[state.language]!;
  var editionId =
      state.storage.getString('bibleEdition:${state.language}') ??
      defaultEdition;
  try {
    final catalogue = await state.api.catalogue(state.language);
    final available = records(catalogue['translations'])
        .where(
          (e) =>
              number(e, 'verseCount') > 0 &&
              !['helloao-kin_ruf', 'supplied-rw-nt'].contains(e['id']) &&
              e['verificationStatus'] != 'UNAVAILABLE',
        )
        .toList();
    if (!available.any((e) => e['id'] == editionId)) {
      final sameLanguage = available
          .where((e) => e['languageCode'] == state.language)
          .firstOrNull;
      if (sameLanguage != null) {
        editionId = field(sameLanguage, 'id');
      } else {
        if (!context.mounted) return;
        final choice = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: pagePadding,
              children: [
                SectionHeading(state.t('Choose a Bible edition')),
                for (final edition in available)
                  ListTile(
                    title: Text(field(edition, 'name')),
                    subtitle: Text(field(edition, 'language')),
                    onTap: () => Navigator.pop(sheet, field(edition, 'id')),
                  ),
              ],
            ),
          ),
        );
        if (choice == null) return;
        editionId = choice;
      }
    }
    var data = await state.api.read('books', state.language, {
      'translation': editionId,
    });
    Json? book = _matchingBook(records(data['books']), selected.book);
    if (book == null) {
      final catalogue = await state.api.catalogue(state.language);
      final editions = records(catalogue['translations'])
          .where((e) => number(e, 'verseCount') > 0 && e['isComplete'] == true)
          .toList();
      if (!context.mounted) return;
      final choice = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: pagePadding,
            children: [
              SectionHeading(state.t('Choose a Bible edition')),
              Text(
                state.t('This book is not included in the selected edition.'),
                style: const TextStyle(height: 1.6),
              ),
              for (final edition in editions)
                ListTile(
                  title: Text(field(edition, 'name')),
                  subtitle: Text(field(edition, 'language')),
                  onTap: () => Navigator.pop(sheet, field(edition, 'id')),
                ),
            ],
          ),
        ),
      );
      if (choice == null) return;
      editionId = choice;
      data = await state.api.read('books', state.language, {
        'translation': editionId,
      });
      book = _matchingBook(records(data['books']), selected.book);
    }
    if (book == null || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BibleReader(
          state: state,
          translation: editionId,
          book: field(book!, 'id'),
          chapter: selected.chapter,
          title: field(book, 'name'),
          firstVerse: selected.firstVerse,
          lastVerse: selected.lastVerse,
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.t('Some content is unavailable. Please try again shortly.'),
          ),
        ),
      );
    }
  }
}

Json? _matchingBook(List<Json> books, String usfm) {
  final names = scriptureBooks[usfm]!.map((name) => name.toLowerCase()).toSet();
  for (final book in books) {
    if (book['id'] == usfm ||
        book['id'] == scriptureDatabaseIds[usfm] ||
        names.contains(field(book, 'name').toLowerCase())) {
      return book;
    }
  }
  return null;
}
