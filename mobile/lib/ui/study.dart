import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'settings.dart';
import '../data/study_supplements.dart';
import 'lesson_reading.dart';
import 'readers.dart' show editNote;

class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    required this.state,
    this.quarter = '',
    this.lesson = '',
    this.initialDay = '',
    this.insideStory = false,
  });
  final AppState state;
  final String quarter, lesson, initialDay;
  final bool insideStory;
  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  late String quarter = widget.quarter;
  late String lesson = widget.lesson;
  AppState get state => widget.state;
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
      initialDay: data['lesson']['id'] == widget.lesson
          ? widget.initialDay
          : '',
      insideStory: data['lesson']['id'] == widget.lesson && widget.insideStory,
      onLesson: (value) => setState(() {
        quarter = field(Map<String, dynamic>.from(data['quarter']), 'id');
        lesson = value;
      }),
    ),
  );
}

class _LessonBody extends StatefulWidget {
  const _LessonBody({
    super.key,
    required this.state,
    required this.week,
    required this.onLesson,
    this.initialDay = '',
    this.insideStory = false,
  });
  final AppState state;
  final Json week;
  final ValueChanged<String> onLesson;
  final String initialDay;
  final bool insideStory;
  @override
  State<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends State<_LessonBody> {
  late String day;
  bool story = false;
  bool summary = false;
  @override
  void initState() {
    super.initState();
    story = widget.insideStory;
    day = RegExp(r'^0[1-7]$').hasMatch(widget.initialDay)
        ? widget.initialDay
        : field(widget.week, 'selectedDayId').isEmpty
        ? field(widget.week, 'todayDayId')
        : field(widget.week, 'selectedDayId');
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
    final completedId = '${entry['id']}:${story ? 'inside-story' : day}';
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
          style: TextStyle(
            fontFamily: headingFont(context),
            fontSize: 26,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 14),
        Text(field(lesson, 'dateRange'), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 14),
        if (records(week['lessons']).isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: field(lesson, 'id'),
            isExpanded: true,
            decoration: InputDecoration(labelText: state.t('Choose a lesson')),
            items: [
              for (final item in records(week['lessons']))
                DropdownMenuItem(
                  value: field(item, 'id'),
                  child: Text(
                    '${item['id']} · ${item['title']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) widget.onLesson(value);
            },
          ),
        if (week['selectedDayId'] != null &&
            week['selectedDayId'] != week['todayDayId'])
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              state.t(
                'Today’s reading is not published yet. Another published day is selected.',
              ),
              style: const TextStyle(height: 1.6),
            ),
          ),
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
            IconButton(
              tooltip: state.t('Personal reflection'),
              icon: const Icon(Icons.edit_note_rounded),
              onPressed: () async {
                if (!state.isSaved(field(entry, 'id'))) {
                  await state.toggleSaved(entry);
                }
                if (context.mounted) editNote(context, state, entry);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(
              state.t('Choose a day'),
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() {
                story = !story;
                summary = false;
              }),
              icon: Icon(
                story ? Icons.arrow_back_rounded : Icons.public_rounded,
                size: 18,
              ),
              label: Text(state.t(story ? 'Choose a day' : 'Inside Story')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in records(week['days']))
              ChoiceChip(
                label: Text(field(value, 'label')),
                showCheckmark: false,
                selected: !story && day == value['id'],
                onSelected: (_) => setState(() {
                  day = field(value, 'id');
                  story = false;
                  summary = false;
                }),
              ),
          ],
        ),
        const Divider(height: 24),
        RequestView(
          state: state,
          cacheKey:
              '${state.server}:${state.language}:${quarter['id']}:${lesson['id']}:${story ? 'inside-story' : day}',
          load: () async {
            if (story) {
              return readInsideStory(
                field(quarter, 'id'),
                field(lesson, 'id'),
                state.language,
                api: state.api,
              );
            }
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
                style: TextStyle(
                  fontFamily: headingFont(context),
                  fontSize: 26,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              if (data['aiAssisted'] == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    state.t(
                      'Automatically translated · Check important details.',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              LessonReading(
                key: ValueKey(
                  '${story ? 'inside-story' : day}:${state.language}',
                ),
                state: state,
                html: field(data, 'contentHtml'),
                plain: data['aiAssisted'] == true,
                source: {
                  ...entry,
                  'day': day,
                  'insideStory': story,
                  'sourceUrl': field(data, 'officialUrl'),
                  'aiAssisted': data['aiAssisted'] == true,
                  if (data['aiAssisted'] == true) 'model': data['model'],
                },
              ),
              if (!story) ...[
                TextButton.icon(
                  onPressed: () => setState(() => summary = !summary),
                  icon: const Icon(Icons.summarize_outlined),
                  label: Text(
                    state.t(summary ? 'Hide summary' : 'Summarise lesson'),
                  ),
                ),
                if (summary)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.t(
                              'Automatically prepared summary · Check it against the published lesson.',
                            ),
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          RequestView(
                            state: state,
                            cacheKey:
                                'summary:${state.server}:${state.language}:${quarter['id']}:${lesson['id']}:$day',
                            load: () => state.api.get('/api/study/v1', {
                              'resource': 'summary',
                              'language': state.language,
                              'quarter': field(quarter, 'id'),
                              'lesson': field(lesson, 'id'),
                              'day': day,
                            }),
                            builder: (summary) => LessonReading(
                              state: state,
                              html: field(summary, 'contentHtml'),
                              plain: true,
                              source: {
                                ...entry,
                                'day': day,
                                'title':
                                    '${state.t('Summarise lesson')} · ${field(lesson, 'title')}',
                                'aiAssisted': true,
                                'operation': 'summary',
                                'model': summary['model'],
                                'generatedAt': summary['generatedAt'],
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 22),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: state.completed.contains(completedId),
                title: Text(
                  state.t(
                    story
                        ? (state.completed.contains(completedId)
                              ? 'Mark as unread'
                              : 'Mark as read')
                        : state.completed.contains(completedId)
                        ? 'Mark day {day} as not complete'
                        : 'Mark day {day} as complete',
                    {'day': int.tryParse(day) ?? day},
                  ),
                ),
                onChanged: (_) => state.toggleDay(completedId),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
