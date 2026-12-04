import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'notebook.dart';

/// Resolve partial selections against the displayed chapter, including a
/// selection beginning after the first verse number. Ambiguous repeated text
/// retains the chapter location instead of inventing a verse range.
Json selectedReadingSource(Json original, String selected) {
  final source = {...original, 'preserveEdition': true}..remove('verseTexts');
  if (source['kind'] != 'chapter') return source;
  String normalize(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();
  final verses = records(original['verseTexts']);
  var chapter = '';
  final offsets = <({int start, int end, int number})>[];
  for (final verse in verses) {
    if (chapter.isNotEmpty) chapter += ' ';
    final start = chapter.length;
    chapter += normalize('${verse['number']} ${field(verse, 'text')}');
    offsets.add((
      start: start,
      end: chapter.length,
      number: number(verse, 'number'),
    ));
  }
  final quote = normalize(selected);
  final start = quote.isEmpty ? -1 : chapter.indexOf(quote);
  if (start < 0 || chapter.indexOf(quote, start + 1) >= 0) return source;
  final range = offsets
      .where((v) => v.end > start && v.start < start + quote.length)
      .toList();
  if (range.isNotEmpty) {
    source.addAll({
      'kind': 'verse',
      'firstVerse': range.first.number,
      'lastVerse': range.last.number,
    });
    source['title'] =
        '${source['bookName']} ${source['chapter']}:${range.first.number}${range.last.number == range.first.number ? '' : '–${range.last.number}'}';
  }
  return source;
}

class ReadingSelection extends StatefulWidget {
  const ReadingSelection({
    super.key,
    required this.state,
    required this.source,
    required this.child,
  });
  final AppState state;
  final Json source;
  final Widget child;
  @override
  State<ReadingSelection> createState() => _ReadingSelectionState();
}

class _ReadingSelectionState extends State<ReadingSelection> {
  String selected = '';
  Json get location => selectedReadingSource(widget.source, selected);
  @override
  Widget build(BuildContext context) => SelectionArea(
    onSelectionChanged: (content) => selected = content?.plainText ?? '',
    contextMenuBuilder: (context, region) =>
        AdaptiveTextSelectionToolbar.buttonItems(
          anchors: region.contextMenuAnchors,
          buttonItems: [
            ...region.contextMenuButtonItems.where(
              (item) =>
                  widget.source['sharingAllowed'] != false ||
                  item.type != ContextMenuButtonType.share,
            ),
            if (selected.isNotEmpty) ...[
              ContextMenuButtonItem(
                label: widget.state.t('Save to notebook'),
                onPressed: () {
                  final text = selected;
                  region.hideToolbar();
                  savePassagesToNotebook(context, widget.state, [
                    {
                      ...location,
                      'label': field(location, 'title'),
                      'text': text,
                    },
                  ]);
                },
              ),
              ContextMenuButtonItem(
                label: widget.state.t('Highlight'),
                onPressed: () {
                  final text = selected;
                  region.hideToolbar();
                  widget.state.toggleSaved({
                    'id': 'highlight:${DateTime.now().microsecondsSinceEpoch}',
                    'kind': 'highlight',
                    'title': field(location, 'title'),
                    'text': text,
                    'source': location,
                  });
                },
              ),
              if (widget.source['sharingAllowed'] != false)
                ContextMenuButtonItem(
                  label: widget.state.t('Share text only'),
                  onPressed: () {
                    final text = selected;
                    region.hideToolbar();
                    SharePlus.instance.share(
                      ShareParams(
                        text: '$text\n\n${field(widget.source, 'title')}',
                      ),
                    );
                  },
                ),
            ],
          ],
        ),
    child: widget.child,
  );
}

/// Exact source excerpts only. No modification to the stored publication text.
TextSpan highlightedReadingText(AppState state, Json source, String text) {
  final selections = state.saved
      .where(
        (h) =>
            h['kind'] == 'highlight' &&
            h['source'] is Map &&
            field(Map<String, dynamic>.from(h['source']), 'id') ==
                field(source, 'id'),
      )
      .map((h) => field(h, 'text'))
      .where((s) => s.isNotEmpty)
      .toList();
  final ranges = <({int start, int end})>[];
  for (final selection in selections) {
    for (final match in RegExp(RegExp.escape(selection)).allMatches(text)) {
      ranges.add((start: match.start, end: match.end));
    }
  }
  ranges.sort((a, b) => a.start.compareTo(b.start));
  final spans = <InlineSpan>[];
  var offset = 0;
  for (final range in ranges) {
    if (range.start < offset) continue;
    spans.add(TextSpan(text: text.substring(offset, range.start)));
    spans.add(
      TextSpan(
        text: text.substring(range.start, range.end),
        style: const TextStyle(backgroundColor: Color(0x667FAB75)),
      ),
    );
    offset = range.end;
  }
  spans.add(TextSpan(text: text.substring(offset)));
  return TextSpan(children: spans);
}
