import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../data/lesson_sections.dart';
import '../data/memory_verse.dart';
import '../data/scripture_reference.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'scripture_links.dart';
import 'page_motion.dart';
import 'reading_selection.dart';
import '../data/api_client.dart';

class LessonReading extends StatefulWidget {
  const LessonReading({
    super.key,
    required this.state,
    required this.html,
    this.source = const {},
    this.plain = false,
  });
  final AppState state;
  final String html;
  final Json source;
  final bool plain;
  @override
  State<LessonReading> createState() => _LessonReadingState();
}

class _LessonReadingState extends State<LessonReading> {
  bool focus = true;
  int section = 0;
  final pages = PageController();
  final top = GlobalKey();
  @override
  void didUpdateWidget(LessonReading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) {
      section = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && pages.hasClients) pages.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void move(int value) {
    if (!pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(value);
    } else {
      pages.animateToPage(
        value,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void changed(int value) {
    setState(() => section = value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && top.currentContext != null) {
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
    final prepared = emphasizeMemoryVerse(prepareScriptureHtml(widget.html));
    final sections = lessonSections(prepared);
    final labels = scriptureAnchorLabels(prepared);
    final colors = Theme.of(context).colorScheme;
    if (widget.plain) {
      return ReadingSelection(
        state: state,
        source: widget.source,
        child: HtmlWidget(
          prepared,
          customStylesBuilder: state.fontFamily == null
              ? null
              : (_) => {'font-family': state.fontFamily!},
          textStyle: readingStyle(state),
          onTapUrl: (url) async {
            await openScriptureLink(context, state, url, labels);
            return true;
          },
        ),
      );
    }
    if (sections.isEmpty) return const SizedBox.shrink();
    Widget card(int index) {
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
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          color: sections[index].question
              ? colors.primaryContainer
              : colors.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: focus
                ? html
                : ReadingSelection(
                    state: state,
                    source: widget.source,
                    child: html,
                  ),
          ),
        ),
      );
    }

    return Column(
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
              onSelected: (value) {
                setState(() => focus = value);
                if (value) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && pages.hasClients) pages.jumpToPage(section);
                  });
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (focus) ...[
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
          ReadingPages(
            controller: pages,
            page: section,
            onPageChanged: changed,
            children: [for (var i = 0; i < sections.length; i++) card(i)],
          ),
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
        ] else
          for (var i = 0; i < sections.length; i++) card(i),
      ],
    );
  }
}
