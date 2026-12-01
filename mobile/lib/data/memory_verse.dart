import 'package:html/dom.dart';
import 'package:html/parser.dart';

final _memoryLabel = RegExp(
  r'^(?:icyo\s*kwibukwa|icyo\s*kwibuk[ai]|memory\s*(?:text|verse)|(?:verset|texte)\s+[àa]\s+(?:m[ée]moriser|retenir)|fungu\s+(?:la\s+)?(?:kukari[ri]+|kukumbuka|kumbukumbu))\s*[:：–—-]?\s*',
  caseSensitive: false,
);
const _blocks = {'p', 'blockquote', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};

/// Emphasize the publisher's memory verse without changing its words or links.
String emphasizeMemoryVerse(String html) {
  final fragment = parseFragment(html);
  final elements = fragment.querySelectorAll('*');
  for (final element in elements) {
    if (!_blocks.contains(element.localName)) continue;
    // A blockquote containing paragraphs is handled at paragraph level.
    if (element.localName == 'blockquote' &&
        element.querySelector('p') != null) {
      continue;
    }
    final text = element.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final label = _memoryLabel.firstMatch(text);
    if (label == null) continue;
    _bold(element);
    if (text.substring(label.end).trim().isNotEmpty) continue;
    Element? next = element.nextElementSibling;
    while (next != null && next.text.trim().isEmpty) {
      next = next.nextElementSibling;
    }
    if (next != null && {'p', 'blockquote'}.contains(next.localName)) {
      _bold(next);
    }
  }
  return fragment.outerHtml;
}

void _bold(Element element) {
  final styles =
      (element.attributes['style'] ?? '')
          .split(';')
          .where(
            (style) =>
                style.trim().isNotEmpty &&
                !RegExp(
                  r'^\s*font-weight\s*:',
                  caseSensitive: false,
                ).hasMatch(style),
          )
          .toList()
        ..add('font-weight:700');
  element.attributes['style'] = styles.join(';');
  element.attributes['data-memory-verse'] = 'true';
}
