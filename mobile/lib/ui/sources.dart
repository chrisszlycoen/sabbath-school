import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/bible_selection.dart';
import '../state/app_state.dart';
import 'common.dart';

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Credits'))),
    body: RequestView(
      state: state,
      cacheKey: '${state.server}:sources',
      load: () => state.api.catalogue(state.language),
      builder: (data) => ListView(
        padding: pagePadding,
        children: [
          Text(
            state.t(
              'Published texts keep their original wording and attribution.',
            ),
            style: const TextStyle(fontSize: 18, height: 1.6),
          ),
          for (final item in [
            ...records(data['translations']),
            ...records(data['collections']),
          ]) ...[
            SectionHeading(
              item.containsKey('verseCount')
                  ? bibleDisplayName(item)
                  : field(item, 'name'),
            ),
            SourceNote(state: state, data: item),
          ],
          SectionHeading(state.t('Sabbath School')),
          Text(
            state.t('Published lessons in your language.'),
            style: const TextStyle(height: 1.6),
          ),
          TextButton(
            onPressed: () => openPublishedLink('https://absg.adventist.org/'),
            child: const Text('Adult Bible Study Guide'),
          ),
          SectionHeading(state.t('Sabbath times')),
          TextButton(
            onPressed: () => openPublishedLink('https://sunrise-sunset.org/'),
            child: Text(state.t('Sunset times: sunrise-sunset.org')),
          ),
          TextButton(
            onPressed: () => openPublishedLink('https://www.geonames.org/'),
            child: Text(state.t('City names: GeoNames (CC BY 4.0)')),
          ),
          TextButton(
            onPressed: () => openPublishedLink(
              'https://creativecommons.org/licenses/by/4.0/',
            ),
            child: const Text('Creative Commons Attribution 4.0'),
          ),
        ],
      ),
    ),
  );
}
