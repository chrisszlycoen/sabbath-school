import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/scripture_reference.dart';
import '../data/scripture_passages.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'notebook.dart';
import 'readers.dart';
import 'verse_share.dart';

class ScripturePreview extends StatelessWidget {
  const ScripturePreview({
    super.key,
    required this.state,
    required this.edition,
    required this.books,
    required this.references,
  });
  final AppState state;
  final String edition;
  final List<Json> books;
  final List<ScripturePassage> references;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Selected passage'))),
    body: RequestView(
      state: state,
      cacheKey: '$edition:${references.map((r) => r.label).join(';')}',
      load: () async => {
        'passages': await readScripturePassages(
          state.api,
          state.language,
          edition,
          books,
          references,
        ),
      },
      builder: (data) {
        final passages = records(data['passages']);
        return ListView(
          padding: pagePadding,
          children: [
            for (final passage in passages) ...[
              SectionHeading(field(passage, 'label')),
              SelectableText(
                field(passage, 'text'),
                style: readingStyle(state),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => BibleReader(
                      state: state,
                      translation: edition,
                      book: field(passage, 'book'),
                      chapter: number(passage, 'chapter'),
                      title: field(passage, 'bookName'),
                    ),
                  ),
                ),
                child: Text(state.t('Read the full chapter')),
              ),
            ],
            FilledButton.icon(
              onPressed: () => savePassagesToNotebook(context, state, passages),
              icon: const Icon(Icons.auto_stories_outlined),
              label: Text(state.t('Save to notebook')),
            ),
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => VerseSharePage(
                    state: state,
                    text: passages
                        .map((p) => '${p['label']}\n${p['text']}')
                        .join('\n\n'),
                    reference: passages
                        .map((p) => field(p, 'label'))
                        .join('; '),
                    edition: edition,
                  ),
                ),
              ),
              icon: const Icon(Icons.share_outlined),
              label: Text(state.t('Share text only')),
            ),
          ],
        );
      },
    ),
  );
}
