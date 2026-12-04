import 'dart:async';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/bible_selection.dart';
import '../data/scripture_reference.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'readers.dart';
import 'study.dart';
import 'publications.dart';
import 'content_labels.dart';
import 'scripture_links.dart';
import 'notebook.dart';

void openSaved(BuildContext context, AppState state, Json item) {
  if (item['kind'] == 'highlight' && item['source'] is Map) {
    openSaved(context, state, Map<String, dynamic>.from(item['source']));
    return;
  }
  final kind = field(item, 'kind');
  Widget? page;
  if (kind == 'publication') {
    page = PublicationReader(
      state: state,
      bookId: field(item, 'bookId'),
      initialPage: number(item, 'page'),
    );
  }
  if (kind == 'chapter' || kind == 'verse') {
    final first =
        int.tryParse(field(item, 'firstVerse')) ??
        int.tryParse(field(item, 'verse'));
    final last = int.tryParse(field(item, 'lastVerse')) ?? first;
    if (item['preserveEdition'] == true &&
        field(item, 'translation').isNotEmpty) {
      page = BibleReader(
        state: state,
        translation: field(item, 'translation'),
        book: field(item, 'book'),
        chapter: number(item, 'chapter'),
        title: field(item, 'bookName'),
        firstVerse: first,
        lastVerse: last,
      );
    } else {
      final id = field(item, 'book');
      final code = scriptureBooks.containsKey(id)
          ? id
          : scriptureDatabaseIds.entries
                .where((e) => e.value == id)
                .firstOrNull
                ?.key;
      final name = code == null
          ? field(item, 'bookName')
          : scriptureBooks[code]!.first;
      final reference =
          '$name ${number(item, 'chapter')}${first == null ? '' : ':$first${last != first ? '–$last' : ''}'}';
      unawaited(
        openScriptureLink(
          context,
          state,
          'rcasda://bible?reference=${Uri.encodeComponent(reference)}',
          {},
        ),
      );
      return;
    }
  }
  if (kind == 'hymn') {
    page = HymnReader(
      state: state,
      collection: field(item, 'collection'),
      hymnNumber: number(item, 'number'),
      title: field(item, 'title'),
    );
  }
  if (kind == 'lesson') {
    final language = field(item, 'language');
    if (languageNames.containsKey(language)) state.setLanguage(language);
    page = Scaffold(
      appBar: AppBar(title: Text(state.t('Sabbath School'))),
      body: StudyPage(
        state: state,
        quarter: field(item, 'quarter'),
        lesson: field(item, 'lesson'),
        initialDay: field(item, 'day'),
        insideStory: item['insideStory'] == true,
      ),
    );
  }
  if (page != null) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page!));
  }
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => ListView(
      key: PageStorageKey('library:${state.server}'),
      padding: pagePadding,
      children: [
        SectionHeading(state.t('Your library')),
        Text(
          state.t('Keep your bookmarks, notes and reading history together.'),
          style: const TextStyle(fontSize: 17, height: 1.6),
        ),
        const SizedBox(height: 22),
        SectionHeading(state.t('Favourites')),
        if (!state.saved.any((item) => field(item, 'kind') == 'hymn'))
          Text(
            state.t('Tap the heart on a hymn to find it here.'),
            style: const TextStyle(height: 1.6),
          ),
        for (final item in state.saved.where(
          (item) => field(item, 'kind') == 'hymn',
        ))
          _SavedItem(state: state, item: item),
        const SizedBox(height: 22),
        PublicationsShelf(
          key: const ValueKey('publications-shelf'),
          state: state,
        ),
        const SizedBox(height: 32),
        NotebookHomeCard(state: state),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const Icon(Icons.route_rounded),
            title: Text(state.t('Reading plans')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => PlansPage(state: state)),
            ),
          ),
        ),
        SectionHeading(state.t('Saved')),
        Text(
          state.t('Saved on this device.'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (!state.saved.any((item) => field(item, 'kind') != 'hymn'))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              state.t('No bookmarks yet. Use the bookmark icon while reading.'),
              style: const TextStyle(height: 1.6),
            ),
          ),
        for (final item in state.saved.where(
          (item) => field(item, 'kind') != 'hymn',
        ))
          _SavedItem(state: state, item: item),
        SectionHeading(state.t('History')),
        Text(
          state.t('Reading history clears automatically after 2 days.'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.6,
          ),
        ),
        if (state.history.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: state.clearHistory,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: Text(state.t('Clear reading history')),
            ),
          ),
        if (state.history.isEmpty)
          Text(
            state.t(
              'Your reading history appears here so you can pick up where you left off.',
            ),
            style: const TextStyle(height: 1.6),
          ),
        for (final item in state.history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history_rounded),
            title: Text(field(item, 'title')),
            subtitle: field(item, 'subtitle').isEmpty
                ? null
                : Text(field(item, 'subtitle')),
            onTap: () => openSaved(context, state, item),
          ),
      ],
    ),
  );
}

class _SavedItem extends StatelessWidget {
  const _SavedItem({required this.state, required this.item});
  final AppState state;
  final Json item;

  @override
  Widget build(BuildContext context) {
    final hymn = field(item, 'kind') == 'hymn';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: hymn
                    ? Icon(
                        Icons.favorite_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                title: Text(
                  field(item, 'title'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: hymn
                    ? Text('${state.t('Hymnal')} · ${number(item, 'number')}')
                    : field(item, 'subtitle').isEmpty
                    ? null
                    : Text(field(item, 'subtitle')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => openSaved(context, state, item),
              ),
              if (field(item, 'note').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: SelectableText(
                    field(item, 'note'),
                    style: const TextStyle(fontSize: 17, height: 1.7),
                  ),
                ),
              if (field(item, 'text').isNotEmpty)
                SelectableText(field(item, 'text'), style: readingStyle(state)),
              Wrap(
                spacing: 10,
                children: [
                  TextButton.icon(
                    onPressed: () => editNote(context, state, item),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: Text(
                      state.t(
                        field(item, 'note').isEmpty
                            ? 'Add personal note'
                            : 'Edit personal note',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: state.t(
                      hymn
                          ? 'Remove {title} from favourites'
                          : 'Remove {title}',
                      {'title': field(item, 'title')},
                    ),
                    onPressed: () => state.toggleSaved(item),
                    icon: Icon(
                      hymn
                          ? Icons.favorite_rounded
                          : Icons.bookmark_remove_outlined,
                      color: hymn
                          ? Theme.of(context).colorScheme.primary
                          : null,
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
}

class PlansPage extends StatelessWidget {
  const PlansPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Reading plans'))),
    body: RequestView(
      state: state,
      cacheKey: '${state.server}:${state.language}:plans',
      load: () => state.api.catalogue(state.language),
      builder: (data) => ListView(
        padding: pagePadding,
        children: [
          Text(
            state.t(
              'A simple daily rhythm for Scripture, with every reading linked to the Bible.',
            ),
            style: const TextStyle(fontSize: 18, height: 1.6),
          ),
          const SizedBox(height: 20),
          for (final plan in records(data['plans']))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(18),
                  title: Text(
                    state.t(field(plan, 'title')),
                    style: const TextStyle(fontSize: 19, height: 1.5),
                  ),
                  subtitle: Text('${plan['days']} ${state.t('days')}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PlanReader(
                        state: state,
                        slug: field(plan, 'slug'),
                        title: state.t(field(plan, 'title')),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (records(data['plans']).isEmpty)
            Text(state.t('No reading plans yet')),
        ],
      ),
    ),
  );
}

class PlanReader extends StatelessWidget {
  const PlanReader({
    super.key,
    required this.state,
    required this.slug,
    required this.title,
  });
  final AppState state;
  final String slug, title;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RequestView(
        state: state,
        cacheKey: '${state.server}:${state.language}:$slug',
        load: () async {
          final catalogue = await state.api.catalogue(state.language);
          final edition = bibleForLanguage(catalogue, state.language);
          if (edition == null) throw const ApiFailure('CONTENT_UNAVAILABLE');
          return state.api.read('plan', state.language, {
            'plan': slug,
            'translation': field(edition, 'id'),
          });
        },
        builder: (data) {
          final plan = Map<String, dynamic>.from(data['plan']);
          final edition = Map<String, dynamic>.from(data['translation']);
          final days = records(plan['items']);
          final done = days
              .where(
                (day) => state.completed.contains('plan:$slug:${day['day']}'),
              )
              .length;
          return ListView(
            padding: pagePadding,
            children: [
              Text(
                editionDisplayName(edition),
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: days.isEmpty ? 0 : done / days.length,
              ),
              const SizedBox(height: 12),
              Text(state.t('Days completed: {count}', {'count': done})),
              for (final day in days)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          CheckboxListTile(
                            value: state.completed.contains(
                              'plan:$slug:${day['day']}',
                            ),
                            title: Text('${state.t('Day')} ${day['day']}'),
                            onChanged: (_) =>
                                state.toggleDay('plan:$slug:${day['day']}'),
                          ),
                          for (final passage in records(day['passages']))
                            ListTile(
                              title: Text(field(passage, 'label')),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: passage['bookId'] == null
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => BibleReader(
                                          state: state,
                                          translation: field(edition, 'id'),
                                          book: field(passage, 'bookId'),
                                          chapter: number(passage, 'chapter'),
                                          title: field(passage, 'bookName'),
                                        ),
                                      ),
                                    ),
                            ),
                        ],
                      ),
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
