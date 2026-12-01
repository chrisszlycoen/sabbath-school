import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'settings.dart';
import 'scripture_links.dart';
import '../data/scripture_reference.dart';
import '../data/memory_verse.dart';

class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    required this.state,
    this.quarter = '',
    this.lesson = '',
  });
  final AppState state;
  final String quarter, lesson;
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
  });
  final AppState state;
  final Json week;
  final ValueChanged<String> onLesson;
  @override
  State<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends State<_LessonBody> {
  late String day;
  @override
  void initState() {
    super.initState();
    day = field(widget.week, 'selectedDayId').isEmpty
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
                avatar: value['isAvailable'] == false
                    ? const Icon(Icons.schedule_rounded, size: 18)
                    : null,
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
                  emphasizeMemoryVerse(
                    prepareScriptureHtml(field(data, 'contentHtml')),
                  ),
                  textStyle: readingStyle(state),
                  onTapUrl: (url) async {
                    await openScriptureLink(
                      context,
                      state,
                      url,
                      scriptureAnchorLabels(
                        prepareScriptureHtml(field(data, 'contentHtml')),
                      ),
                    );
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
            ],
          ),
        ),
      ],
    );
  }
}
