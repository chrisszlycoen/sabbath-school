import 'dart:convert';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';

const notebookColors = [
  Color(0xFF8B3046),
  Color(0xFF287568),
  Color(0xFF325C98),
  Color(0xFF986019),
];
Color notebookColor(BuildContext context, int color) =>
    Theme.of(context).brightness == Brightness.dark
    ? const [
        Color(0xFFFFB2C6),
        Color(0xFF8DDECE),
        Color(0xFFA5C7FF),
        Color(0xFFF4CF91),
      ][color]
    : notebookColors[color];
String notebookTitle(Json note, BuildContext context) {
  final title = field(note, 'title').trim();
  if (title.isNotEmpty) return title;
  final date = DateTime.tryParse(field(note, 'createdAt'))?.toLocal();
  return date == null
      ? 'Notebook'
      : MaterialLocalizations.of(context).formatMediumDate(date);
}

Future<void> savePassagesToNotebook(
  BuildContext context,
  AppState state,
  List<Json> passages,
) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: pagePadding,
          children: [
            SectionHeading(state.t('Save to notebook')),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(state.t('New notebook entry')),
              onTap: () => Navigator.pop(sheet, 'new'),
            ),
            for (final note in state.notebooks)
              ListTile(
                title: Text(notebookTitle(note, context)),
                onTap: () => Navigator.pop(sheet, field(note, 'id')),
              ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final existing = state.notebooks.where((n) => n['id'] == choice).firstOrNull;
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          NotebookEditor(state: state, entry: existing, passages: passages),
    ),
  );
}

class NotebookShelf extends StatelessWidget {
  const NotebookShelf({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(state.t('Notebook')),
        Text(state.t('Saved on this device.')),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text(state.t('New notebook entry')),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => NotebookEditor(state: state),
              ),
            ),
          ),
        ),
        if (state.notebooks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(state.t('Keep sermon notes and verse groups here.')),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 650 ? 3 : 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final note in state.notebooks)
                  SizedBox(
                    width:
                        (constraints.maxWidth - (columns - 1) * 10) / columns,
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                NotebookEditor(state: state, entry: note),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.auto_stories_outlined),
                              const SizedBox(height: 14),
                              Text(
                                notebookTitle(note, context),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                records(note['blocks'])
                                    .map(
                                      (b) => field(b, 'heading').isEmpty
                                          ? field(b, 'body')
                                          : field(b, 'heading'),
                                    )
                                    .join(' · '),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(
                                  DateTime.parse(
                                    field(note, 'createdAt'),
                                  ).toLocal(),
                                ),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _Block {
  _Block(Json data)
    : heading = TextEditingController(text: field(data, 'heading')),
      body = TextEditingController(text: field(data, 'body')),
      quote = field(data, 'quote'),
      color = number(data, 'color').clamp(0, 3),
      bold = data['bold'] == true;
  final TextEditingController heading, body;
  final String quote;
  int color;
  bool bold;
  Json get json => {
    'heading': heading.text,
    'body': body.text,
    'quote': quote,
    'color': color,
    'bold': bold,
  };
  void dispose() {
    heading.dispose();
    body.dispose();
  }
}

class NotebookEditor extends StatefulWidget {
  const NotebookEditor({
    super.key,
    required this.state,
    this.entry,
    this.passages = const [],
  });
  final AppState state;
  final Json? entry;
  final List<Json> passages;
  @override
  State<NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends State<NotebookEditor> {
  late final title = TextEditingController(
    text: widget.entry?['title']?.toString() ?? '',
  );
  late final created =
      widget.entry?['createdAt']?.toString() ??
      DateTime.now().toUtc().toIso8601String();
  late final id =
      widget.entry?['id']?.toString() ??
      'notebook:${DateTime.now().microsecondsSinceEpoch}';
  late final blocks = [
    ...records(widget.entry?['blocks']).map(_Block.new),
    ...widget.passages.map(
      (p) => _Block({'heading': p['label'], 'quote': p['text']}),
    ),
    if (widget.entry == null && widget.passages.isEmpty) _Block({}),
  ];
  late String original;
  bool saving = false, leaving = false;
  Json get entry => {
    'id': id,
    'title': title.text.trim(),
    'createdAt': created,
    'updatedAt': DateTime.now().toUtc().toIso8601String(),
    'blocks': blocks.map((b) => b.json).toList(),
  };
  String get content =>
      jsonEncode([title.text, blocks.map((b) => b.json).toList()]);
  @override
  void initState() {
    super.initState();
    original = content;
  }

  @override
  void dispose() {
    title.dispose();
    for (final b in blocks) {
      b.dispose();
    }
    super.dispose();
  }

  Future<void> close() async {
    if (content != original || widget.passages.isNotEmpty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(widget.state.t('Discard unsaved changes?')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(widget.state.t('Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(widget.state.t('Discard')),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) {
      setState(() => leaving = true);
      Navigator.pop(context);
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await widget.state.saveNotebook(entry);
      if (mounted) {
        setState(() => leaving = true);
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.state.t(
                'Could not save. Keep this page open and try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return PopScope(
      canPop: leaving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(state.t('Notebook')),
          actions: [
            TextButton(
              onPressed: saving ? null : save,
              child: Text(state.t('Save note')),
            ),
          ],
        ),
        body: ListView(
          padding: pagePadding,
          children: [
            TextField(
              controller: title,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: state.t('Title (optional)'),
                hintText: MaterialLocalizations.of(
                  context,
                ).formatMediumDate(DateTime.parse(created).toLocal()),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${state.t('Created')} · ${MaterialLocalizations.of(context).formatFullDate(DateTime.parse(created).toLocal())}',
            ),
            const SizedBox(height: 16),
            for (final b in blocks)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: b.heading,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: notebookColor(context, b.color),
                        ),
                        decoration: InputDecoration(
                          hintText: state.t('Heading'),
                        ),
                      ),
                      if (b.quote.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: SelectableText(
                            b.quote,
                            style: readingStyle(state),
                          ),
                        ),
                      TextField(
                        controller: b.body,
                        minLines: 3,
                        maxLines: null,
                        style: TextStyle(
                          height: 1.7,
                          fontWeight: b.bold
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                        decoration: InputDecoration(
                          hintText: state.t('Write your notes…'),
                          border: InputBorder.none,
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (var i = 0; i < notebookColors.length; i++)
                            IconButton(
                              tooltip: '${state.t('Heading color')} ${i + 1}',
                              onPressed: () => setState(() => b.color = i),
                              icon: Icon(
                                b.color == i
                                    ? Icons.check_circle
                                    : Icons.circle,
                                color: notebookColor(context, i),
                              ),
                            ),
                          IconButton(
                            tooltip: state.t('Bold'),
                            isSelected: b.bold,
                            onPressed: () => setState(() => b.bold = !b.bold),
                            icon: const Icon(Icons.format_bold),
                          ),
                          IconButton(
                            tooltip: state.t('Remove section'),
                            onPressed: () => setState(() {
                              blocks.remove(b);
                              b.dispose();
                            }),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => setState(() => blocks.add(_Block({}))),
              icon: const Icon(Icons.add),
              label: Text(state.t('Add heading')),
            ),
            const SizedBox(height: 12),
            Text(state.t('Saved on this device.')),
            if (widget.entry != null)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: Text(state.t('Delete note')),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(state.t('Delete note?')),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: Text(state.t('Cancel')),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(state.t('Delete note')),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  try {
                    await state.deleteNotebook(id);
                    if (mounted) {
                      setState(() => leaving = true);
                      if (context.mounted) Navigator.pop(context);
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            state.t(
                              'Could not save. Keep this page open and try again.',
                            ),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}
