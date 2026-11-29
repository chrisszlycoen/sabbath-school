import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'library.dart';
import 'readers.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.state, required this.onSelect});
  final AppState state;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => ListView(
    padding: pagePadding,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/hero-open-bible.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF241416).withValues(alpha: .45),
                      const Color(0xFF241416).withValues(alpha: .95),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('For you and your family'),
                    style: const TextStyle(
                      color: Color(0xFFE9CBB6),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    state.t('A little time with God.'),
                    style: const TextStyle(
                      fontFamily: 'serif',
                      color: Colors.white,
                      fontSize: 34,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    state.t('Read, sing and study. At your own pace.'),
                    style: const TextStyle(
                      color: Color(0xFFF0E6E4),
                      fontSize: 17,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => onSelect(1),
                    icon: const Icon(Icons.menu_book_rounded),
                    label: Text(state.t('Open the Bible')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (state.history.isNotEmpty) ...[
        SectionHeading(state.t('Continue reading')),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const Icon(Icons.history_rounded),
            title: Text(field(state.history.first, 'title')),
            subtitle: Text(state.t('Pick up where you left off.')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => openSaved(context, state, state.history.first),
          ),
        ),
      ],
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.t('Today’s verse is unavailable.'),
                      style: const TextStyle(height: 1.6),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => onSelect(1),
                      child: Text(state.t('Browse Bible editions')),
                    ),
                  ],
                ),
              ),
            );
          }
          final value = Map<String, dynamic>.from(verse);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    field(value, 'text'),
                    style: readingStyle(state),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${value['bookName']} ${value['chapter']}:${value['verse']} · ${value['translationName']}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(state.t('Read the chapter')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      SectionHeading(state.t('Make time for worship')),
      for (final resource in [
        (
          2,
          'Songs for worship',
          'hymnal-music-book.jpg',
          Icons.music_note_rounded,
        ),
        (
          3,
          'This week’s lesson',
          'study-together.jpg',
          Icons.auto_stories_rounded,
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelect(resource.$1),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/${resource.$3}',
                    width: 96,
                    height: 116,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        state.t(resource.$2),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 10),
      SunsetCard(state: state),
      const SizedBox(height: 24),
      Text(
        state.t('No account needed to start.'),
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ],
  );
}

class SunsetCard extends StatefulWidget {
  const SunsetCard({super.key, required this.state});
  final AppState state;
  @override
  State<SunsetCard> createState() => _SunsetCardState();
}

class _SunsetCardState extends State<SunsetCard> {
  static const towns = {
    'kigali': 'Kigali',
    'huye': 'Huye',
    'musanze': 'Musanze',
    'rubavu': 'Rubavu',
    'rusizi': 'Rusizi',
    'nyagatare': 'Nyagatare',
    'rwamagana': 'Rwamagana',
  };
  late String town;
  @override
  void initState() {
    super.initState();
    final stored = widget.state.storage.getString('town');
    town = towns.containsKey(stored) ? stored! : 'kigali';
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.wb_twilight_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state.t('Sunset in Rwanda'),
                    style: const TextStyle(fontSize: 20, fontFamily: 'serif'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: town,
              isExpanded: true,
              decoration: InputDecoration(labelText: state.t('Choose a town')),
              items: [
                for (final entry in towns.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => town = value);
                state.storage.setString('town', value);
              },
            ),
            const SizedBox(height: 18),
            RequestView(
              state: state,
              cacheKey: '${state.server}:sunset:$town',
              load: () => state.api.get('/api/sunset', {'town': town}),
              builder: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in [
                    ('Sabbath begins', 'begins'),
                    ('Sabbath ends', 'ends'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.t(entry.$1)),
                          const SizedBox(height: 4),
                          Text(
                            _sunsetTime(field(data, entry.$2)),
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    state.t(
                      'Estimated sunset for the selected town. Local conditions may vary.',
                    ),
                    style: const TextStyle(fontSize: 13, height: 1.6),
                  ),
                  TextButton(
                    onPressed: () =>
                        openPublishedLink('https://sunrise-sunset.org/'),
                    child: const Text('Sunrise-Sunset.org'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sunsetTime(String text) {
    final value = DateTime.tryParse(
      text,
    )?.toUtc().add(const Duration(hours: 2));
    if (value == null) return '—';
    return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} · ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
}
