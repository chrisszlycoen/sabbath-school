import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../data/lesson_sections.dart';
import '../data/scripture_reference.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'scripture_links.dart';

class LessonReading extends StatefulWidget {
  const LessonReading({super.key, required this.state, required this.html});
  final AppState state;
  final String html;
  @override
  State<LessonReading> createState() => _LessonReadingState();
}

class _LessonReadingState extends State<LessonReading> {
  bool focus = true;
  int section = 0;
  double swipeDistance = 0;
  final top = GlobalKey();
  @override
  void didUpdateWidget(LessonReading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) section = 0;
  }

  void move(int value) {
    setState(() => section = value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (top.currentContext != null) {
        Scrollable.ensureVisible(
          top.currentContext!,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final prepared = prepareScriptureHtml(widget.html);
    final sections = lessonSections(prepared);
    final labels = scriptureAnchorLabels(prepared);
    final colors = Theme.of(context).colorScheme;
    if (sections.isEmpty) return const SizedBox.shrink();
    Widget content(int index) {
      final html = HtmlWidget(
        sections[index].html,
        customStylesBuilder: state.fontFamily == null
            ? null
            : (_) => {'font-family': state.fontFamily!},
        textStyle: readingStyle(state).copyWith(
          color: sections[index].question
              ? colors.onPrimaryContainer
              : colors.onSurface,
        ),
        onTapUrl: (url) async {
          await openScriptureLink(context, state, url, labels);
          return true;
        },
      );
      // Text selection remains available in continuous reading. In focus mode
      // horizontal gestures turn sections instead of starting a selection.
      return focus ? html : SelectionArea(child: html);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: focus ? (_) => swipeDistance = 0 : null,
      onHorizontalDragUpdate: focus
          ? (details) => swipeDistance += details.primaryDelta ?? 0
          : null,
      onHorizontalDragEnd: focus
          ? (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (swipeDistance.abs() < 60 && velocity.abs() < 120) return;
              final direction = swipeDistance.abs() >= 60
                  ? swipeDistance
                  : velocity;
              final next = section + (direction < 0 ? 1 : -1);
              if (next >= 0 && next < sections.length) move(next);
            }
          : null,
      child: Column(
        key: top,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                state.t('Section {number} of {count}', {
                  'number': section + 1,
                  'count': sections.length,
                }),
                style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
              ),
              FilterChip(
                label: Text(state.t('Focus mode')),
                selected: focus,
                onSelected: (value) => setState(() => focus = value),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (focus)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (section + 1) / sections.length,
                  minHeight: 5,
                ),
              ),
            ),
          for (final index
              in focus ? [section] : List.generate(sections.length, (i) => i))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                color: sections[index].question
                    ? colors.primaryContainer
                    : colors.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: content(index),
                ),
              ),
            ),
          if (focus)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: state.t('Previous section'),
                  onPressed: section > 0 ? () => move(section - 1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text('${section + 1} / ${sections.length}'),
                IconButton(
                  tooltip: state.t('Next section'),
                  onPressed: section + 1 < sections.length
                      ? () => move(section + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
