import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' show Element;

class LessonSection {
  const LessonSection(this.html, this.question);
  final String html;
  final bool question;
}

List<LessonSection> lessonSections(String source) {
  final document = html.parse(source);
  // Keep the publisher's wording; only Scripture links remain interactive.
  for (final anchor in document.querySelectorAll('a')) {
    if (!(anchor.attributes['href'] ?? '').startsWith('rcasda://bible')) {
      anchor.attributes.remove('href');
      anchor.attributes.remove('target');
    }
  }
  for (final element in document.querySelectorAll(
    'script, style, iframe, object, embed, form, template, [hidden]',
  )) {
    element.remove();
  }
  for (final element in document.querySelectorAll('[style]')) {
    if (RegExp(
      r'display\s*:\s*none',
      caseSensitive: false,
    ).hasMatch(element.attributes['style'] ?? '')) {
      element.remove();
    }
  }
  final blocks = <Element>[];
  void collect(Element element) {
    if (['div', 'section', 'article'].contains(element.localName) &&
        !element.nodes.any(
          (node) => node.nodeType == 3 && (node.text ?? '').trim().isNotEmpty,
        )) {
      for (final child in element.children) {
        collect(child);
      }
    } else {
      blocks.add(element);
    }
  }

  for (final element in document.body?.children ?? <Element>[]) {
    collect(element);
  }
  final sections = <LessonSection>[];
  var group = <String>[];
  void flush() {
    if (group.isNotEmpty) {
      sections.add(LessonSection(group.join('\n'), false));
      group = [];
    }
  }

  for (final block in blocks) {
    final question =
        block.localName == 'blockquote' || block.text.contains('?');
    if (question) {
      flush();
      sections.add(LessonSection(block.outerHtml, true));
    } else {
      if (block.localName?.startsWith('h') == true) flush();
      group.add(block.outerHtml);
      if (group.length >= 2) flush();
    }
  }
  flush();
  final safe = document.body?.innerHtml ?? '';
  return sections.isEmpty && safe.trim().isNotEmpty
      ? [LessonSection(safe, false)]
      : sections;
}
