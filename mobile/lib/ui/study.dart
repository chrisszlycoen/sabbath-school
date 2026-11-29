import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'settings.dart';

class StudyPage extends StatelessWidget {
  const StudyPage({
    super.key,
    required this.state,
    this.quarter = '',
    this.lesson = '',
  });
  final AppState state;
  final String quarter, lesson;
  @override
  Widget build(BuildContext context) => RequestView(
    state: state,
    cacheKey: '${state.server}:${state.language}:$quarter:$lesson',
    load: () => state.api.get('/api/sabbath-school/current', {
      'language': state.language,
      if (quarter.isNotEmpty) 'quarter': quarter,
      if (lesson.isNotEmpty) 'lesson': lesson,
    }),
    builder: (data) => _LessonBody(
      key: ValueKey(
        '${state.language}:${data['quarter']['id']}:${data['lesson']['id']}',
      ),
      state: state,
      week: data,
    ),
  );
}

class _LessonBody extends StatefulWidget {
  const _LessonBody({super.key, required this.state, required this.week});
  final AppState state;
  final Json week;
  @override
  State<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends State<_LessonBody> {
  late String day;
  @override
  void initState() {
    super.initState();
    day = field(widget.week, 'todayDayId');
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final week = widget.week;
    final lesson = Map<String, dynamic>.from(week['lesson']);
    final quarter = Map<String, dynamic>.from(week['quarter']);
    final entry = <String, dynamic>{
      'id': 'lesson:${state.language}:${quarter['id']}:${lesson['id']}',
      'kind': 'lesson',
      'language': state.language,
      'title': field(lesson, 'title'),
      'quarter': field(quarter, 'id'),
      'lesson': field(lesson, 'id'),
    };
    final completedId = '${entry['id']}:$day';
    return ListView(
      padding: pagePadding,
      children: [
        Text(
          state.t('Sabbath School'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          field(lesson, 'title'),
          style: const TextStyle(
            fontFamily: 'serif',
            fontSize: 30,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 14),
        Text(field(lesson, 'dateRange'), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          children: [
            IconButton(
              tooltip: state.t('Bookmark lesson'),
              onPressed: () => state.toggleSaved(entry),
              icon: Icon(
                state.isSaved(field(entry, 'id'))
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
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
            TextButton.icon(
              onPressed: () => openPublishedLink(field(lesson, 'officialUrl')),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(state.t('Open official lesson')),
            ),
          ],
        ),
        SectionHeading(state.t('Choose a day')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in records(week['days']))
              ChoiceChip(
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(field(value, 'label')),
                ),
                selected: day == value['id'],
                onSelected: (_) => setState(() => day = field(value, 'id')),
              ),
          ],
        ),
        const Divider(height: 38),
        RequestView(
          state: state,
          cacheKey:
              '${state.server}:${state.language}:${quarter['id']}:${lesson['id']}:$day',
          load: () async {
            final data = await state.api.get('/api/sabbath-school/day', {
              'language': state.language,
              'quarter': field(quarter, 'id'),
              'lesson': field(lesson, 'id'),
              'day': day,
            });
            await state.record(entry);
            return data;
          },
          builder: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                field(data, 'title'),
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 26,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              SelectionArea(
                child: HtmlWidget(
                  field(data, 'contentHtml'),
                  textStyle: readingStyle(state),
                  onTapUrl: (url) async {
                    await openPublishedLink(url);
                    return true;
                  },
                ),
              ),
              const SizedBox(height: 22),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: state.completed.contains(completedId),
                title: Text(
                  state.t(
                    state.completed.contains(completedId)
                        ? 'Mark day {day} as not complete'
                        : 'Mark day {day} as complete',
                    {'day': int.tryParse(day) ?? day},
                  ),
                ),
                onChanged: (_) => state.toggleDay(completedId),
              ),
              const SizedBox(height: 14),
              SourceNote(
                state: state,
                data: const {},
                extra: field(Map<String, dynamic>.from(week['source']), 'note'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
