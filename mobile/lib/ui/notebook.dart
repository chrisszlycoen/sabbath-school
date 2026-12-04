import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'library.dart' show openSaved;

const notebookColors = [
  Color(0xFF8B3046),
  Color(0xFF287568),
  Color(0xFF325C98),
  Color(0xFF986019),
];
const notebookColorNames = ['Red', 'Green', 'Blue', 'Gold'];
Color notebookColor(BuildContext context, int color) =>
    Theme.of(context).brightness == Brightness.dark
    ? const [
        Color(0xFFFFB2C6),
        Color(0xFF8DDECE),
        Color(0xFFA5C7FF),
        Color(0xFFF4CF91),
      ][color.clamp(0, 3)]
    : notebookColors[color.clamp(0, 3)];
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
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text(
              state.t('Save to notebook'),
              style: TextStyle(
                fontFamily: state.fontFamily,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.pop(sheet, 'new'),
              icon: const Icon(Icons.add),
              label: Text(state.t('New notebook entry')),
            ),
            const SizedBox(height: 16),
            for (final note in state.notebooks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  tileColor: Theme.of(context).colorScheme.surfaceContainerHigh,
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(
                    notebookTitle(note, context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(sheet, field(note, 'id')),
                ),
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

class NotebookHomeCard extends StatelessWidget {
  const NotebookHomeCard({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('home-notebook'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => NotebookPage(state: state)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.edit_note_rounded,
                  color: colors.onPrimaryContainer,
                  size: 30,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.t('Notebook'),
                      style: TextStyle(
                        fontFamily: state.fontFamily,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      state.t('Sermon notes and saved verses'),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class NotebookPage extends StatefulWidget {
  const NotebookPage({super.key, required this.state});
  final AppState state;
  @override
  State<NotebookPage> createState() => _NotebookPageState();
}

class _NotebookPageState extends State<NotebookPage> {
  final search = TextEditingController();
  final pages = PageController();
  int page = 0;
  String query = '';
  @override
  void dispose() {
    search.dispose();
    pages.dispose();
    super.dispose();
  }

  void filter(String value) {
    setState(() {
      query = value.trim().toLowerCase();
      page = 0;
    });
    if (pages.hasClients) pages.jumpToPage(0);
  }

  Future<void> edit([Json? entry]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => NotebookEditor(state: widget.state, entry: entry),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(state.t('Notebook'))),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final notes = state.notebooks.where((note) {
              final text = [
                field(note, 'title'),
                for (final block in records(note['blocks'])) ...[
                  field(block, 'heading'),
                  field(block, 'body'),
                  field(block, 'quote'),
                ],
              ].join(' ').toLowerCase();
              return query.isEmpty ||
                  query
                      .split(' ')
                      .where((part) => part.isNotEmpty)
                      .every(text.contains);
            }).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: TextField(
                    key: const ValueKey('notebook-search'),
                    controller: search,
                    onChanged: filter,
                    decoration: InputDecoration(
                      hintText: state.t('Search your notes'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: state.t('Clear search'),
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                search.clear();
                                filter('');
                              },
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (MediaQuery.textScalerOf(context).scale(16) <= 22)
                        Text(
                          notes.length == 1
                              ? state.t('1 note')
                              : state.t('{count} notes', {
                                  'count': notes.length,
                                }),
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 15,
                          ),
                        ),
                      FilledButton.icon(
                        onPressed: () => edit(),
                        icon: const Icon(Icons.add),
                        label: Text(state.t('New note')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: notes.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.menu_book_outlined,
                                    size: 56,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(height: 24),
                                  Text(
                                    state.t(
                                      query.isEmpty
                                          ? 'Your notebook starts here'
                                          : 'No matching notes',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: state.fontFamily,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    state.t(
                                      query.isEmpty
                                          ? 'Keep sermon notes and verse groups here.'
                                          : 'Try another word or clear the search.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(height: 1.6),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final scale =
                                MediaQuery.textScalerOf(context).scale(16) / 16;
                            if (constraints.maxHeight <
                                260 * math.min(scale, 1.2)) {
                              return ListView.separated(
                                padding: const EdgeInsets.all(20),
                                itemCount: notes.length,
                                separatorBuilder: (_, index) =>
                                    const SizedBox(height: 16),
                                itemBuilder: (context, index) => SizedBox(
                                  height: 220 * scale,
                                  child: _NotebookCard(
                                    state: state,
                                    note: notes[index],
                                    onTap: () => edit(notes[index]),
                                  ),
                                ),
                              );
                            }
                            final columns = scale > 1.35
                                ? 1
                                : constraints.maxWidth >= 900
                                ? 4
                                : constraints.maxWidth >= 600
                                ? 3
                                : 2;
                            final rows =
                                ((constraints.maxHeight - 90) /
                                        (180 * scale + 16))
                                    .floor()
                                    .clamp(1, 3);
                            final pageSize = rows * columns;
                            final count = (notes.length / pageSize).ceil();
                            final safePage = math.min(page, count - 1);
                            if (page != safePage) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && pages.hasClients) {
                                  pages.jumpToPage(safePage);
                                  setState(() => page = safePage);
                                }
                              });
                            }
                            return Column(
                              children: [
                                Expanded(
                                  child: PageView.builder(
                                    key: const ValueKey('notebook-pages'),
                                    controller: pages,
                                    itemCount: count,
                                    onPageChanged: (value) =>
                                        setState(() => page = value),
                                    itemBuilder: (context, index) {
                                      final section = notes
                                          .skip(index * pageSize)
                                          .take(pageSize)
                                          .toList();
                                      return LayoutBuilder(
                                        builder: (context, gridSpace) =>
                                            GridView.builder(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    20,
                                                    16,
                                                    20,
                                                    16,
                                                  ),
                                              physics:
                                                  const NeverScrollableScrollPhysics(),
                                              itemCount: section.length,
                                              gridDelegate:
                                                  SliverGridDelegateWithFixedCrossAxisCount(
                                                    crossAxisCount: columns,
                                                    crossAxisSpacing: 14,
                                                    mainAxisSpacing: 14,
                                                    mainAxisExtent:
                                                        (gridSpace.maxHeight -
                                                            32 -
                                                            14 * (rows - 1)) /
                                                        rows,
                                                  ),
                                              itemBuilder: (context, n) =>
                                                  _NotebookCard(
                                                    state: state,
                                                    note: section[n],
                                                    onTap: () =>
                                                        edit(section[n]),
                                                  ),
                                            ),
                                      );
                                    },
                                  ),
                                ),
                                if (count > 1)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      0,
                                      20,
                                      12,
                                    ),
                                    child: Column(
                                      children: [
                                        if (scale <= 1.35)
                                          Text(
                                            state.t('Swipe to see more notes'),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: colors.onSurfaceVariant,
                                              fontSize: 13,
                                            ),
                                          ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            IconButton.filledTonal(
                                              tooltip: state.t('Previous page'),
                                              icon: const Icon(
                                                Icons.chevron_left_rounded,
                                              ),
                                              onPressed: safePage == 0
                                                  ? null
                                                  : () => move(safePage - 1),
                                            ),
                                            Expanded(
                                              child: Text(
                                                state.t(
                                                  'Page {number} of {count}',
                                                  {
                                                    'number': safePage + 1,
                                                    'count': count,
                                                  },
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                            IconButton.filledTonal(
                                              tooltip: state.t('Next page'),
                                              icon: const Icon(
                                                Icons.chevron_right_rounded,
                                              ),
                                              onPressed: safePage + 1 >= count
                                                  ? null
                                                  : () => move(safePage + 1),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void move(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }
}

class _NotebookCard extends StatelessWidget {
  const _NotebookCard({
    required this.state,
    required this.note,
    required this.onTap,
  });
  final AppState state;
  final Json note;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final blocks = records(note['blocks']);
    final color = notebookColor(
      context,
      blocks.isEmpty ? 0 : number(blocks.first, 'color'),
    );
    final date = DateTime.tryParse(field(note, 'createdAt'))?.toLocal();
    final body = blocks
        .map((block) => field(block, 'body').trim())
        .where((text) => text.isNotEmpty)
        .firstOrNull;
    final preview =
        body ??
        blocks
            .map((block) => field(block, 'heading').trim())
            .where((text) => text.isNotEmpty)
            .join(' · ');
    return Card(
      key: ValueKey('notebook-card:${field(note, 'id')}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: color, width: 4)),
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date == null
                    ? state.t('Notebook')
                    : MaterialLocalizations.of(context).formatMediumDate(date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                notebookTitle(note, context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: state.fontFamily,
                  fontSize: 20,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Text(
                  preview,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, height: 1.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Block {
  _Block(Json data)
    : heading = TextEditingController(text: field(data, 'heading')),
      body = TextEditingController(text: field(data, 'body')),
      quote = field(data, 'quote'),
      source = data['source'] is Map
          ? Map<String, dynamic>.from(data['source'])
          : {},
      color = number(data, 'color').clamp(0, 3),
      bold = data['bold'] == true;
  final key = UniqueKey();
  final TextEditingController heading, body;
  final String quote;
  final Json source;
  int color;
  bool bold;
  Json get json => {
    'heading': heading.text,
    'body': body.text,
    'quote': quote,
    if (source.isNotEmpty) 'source': source,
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
      (p) => _Block({'heading': p['label'], 'quote': p['text'], 'source': p}),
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
      final discard = await confirm('Discard unsaved changes?', 'Discard');
      if (!discard) return;
    }
    if (mounted) {
      setState(() => leaving = true);
      Navigator.pop(context);
    }
  }

  Future<bool> confirm(String question, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(widget.state.t(question)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(widget.state.t('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(widget.state.t(action)),
            ),
          ],
        ),
      ) ==
      true;
  Future<void> save() async {
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    try {
      await widget.state.saveNotebook(entry);
      if (mounted) {
        setState(() => leaving = true);
        Navigator.pop(context);
      }
    } catch (_) {
      showSaveError();
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void showSaveError() {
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
  }

  Future<void> style(_Block block) async {
    FocusScope.of(context).unfocus();
    final remove = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          final state = widget.state;
          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.t('Heading color'),
                      style: TextStyle(
                        fontFamily: state.fontFamily,
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: notebookColor(
                          context,
                          block.color,
                        ).withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        block.heading.text.trim().isEmpty
                            ? state.t('Heading')
                            : block.heading.text,
                        key: const ValueKey('heading-color-preview'),
                        style: TextStyle(
                          fontFamily: state.fontFamily,
                          color: notebookColor(context, block.color),
                          fontSize: 24,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var i = 0; i < notebookColors.length; i++)
                          ChoiceChip(
                            key: ValueKey('heading-color-$i'),
                            selected: block.color == i,
                            showCheckmark: false,
                            avatar: Icon(
                              block.color == i
                                  ? Icons.check_circle_rounded
                                  : Icons.circle,
                              color: notebookColor(context, i),
                              size: 23,
                            ),
                            label: Text(state.t(notebookColorNames[i])),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            onSelected: (_) {
                              setState(() => block.color = i);
                              update(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(state.t('Bold notes')),
                      value: block.bold,
                      onChanged: (value) {
                        setState(() => block.bold = value);
                        update(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.pop(sheet),
                      child: Text(state.t('Done')),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => Navigator.pop(sheet, true),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(state.t('Remove section')),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (remove == true &&
        mounted &&
        await confirm('Remove this section?', 'Remove section')) {
      setState(() {
        blocks.remove(block);
        block.dispose();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: leaving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(state.t(widget.entry == null ? 'New note' : 'Edit note')),
          actions: [
            if (widget.entry != null)
              PopupMenuButton<String>(
                tooltip: state.t('More options'),
                onSelected: (_) async {
                  if (!await confirm('Delete note?', 'Delete note')) return;
                  try {
                    await state.deleteNotebook(id);
                    if (mounted) {
                      setState(() => leaving = true);
                      if (context.mounted) Navigator.pop(context);
                    }
                  } catch (_) {
                    showSaveError();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(state.t('Delete note')),
                  ),
                ],
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: FilledButton.icon(
              onPressed: saving ? null : save,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded, size: 20),
              label: Text(state.t('Save note'), textAlign: TextAlign.center),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const ValueKey('notebook-title'),
                      controller: title,
                      maxLines: null,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        fontFamily: state.fontFamily,
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                      decoration: InputDecoration(
                        hintText: state.t('Title (optional)'),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${state.t('Created')} · ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(created).toLocal())}',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            for (var i = 0; i < blocks.length; i++) ...[
              _section(blocks[i], i),
              const SizedBox(height: 20),
            ],
            OutlinedButton.icon(
              onPressed: saving
                  ? null
                  : () => setState(() => blocks.add(_Block({}))),
              icon: const Icon(Icons.add, size: 20),
              label: Text(state.t('Add heading'), textAlign: TextAlign.center),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                state.t('Saved on this device.'),
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(_Block block, int index) {
    final state = widget.state;
    final color = notebookColor(context, block.color);
    return Card(
      key: block.key,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(
                  state.t('Section {number}', {'number': index + 1}),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                TextButton.icon(
                  key: ValueKey('notebook-style-$index'),
                  onPressed: () => style(block),
                  icon: Icon(Icons.palette_outlined, color: color, size: 20),
                  label: Text(state.t('Style')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: ValueKey('notebook-heading-$index'),
              controller: block.heading,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                fontFamily: state.fontFamily,
                fontSize: 23,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: color,
              ),
              decoration: InputDecoration(
                hintText: state.t('Heading'),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: color),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
            if (block.quote.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 18),
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .06),
                  border: Border(left: BorderSide(color: color, width: 3)),
                ),
                child: SelectableText(
                  block.quote,
                  style: readingStyle(state).copyWith(height: 1.7),
                ),
              ),
            if (block.source['kind'] != null)
              TextButton.icon(
                onPressed: () => openSaved(context, state, block.source),
                icon: const Icon(Icons.open_in_new),
                label: Text(state.t('Open source passage')),
              ),
            const SizedBox(height: 12),
            TextField(
              key: ValueKey('notebook-body-$index'),
              controller: block.body,
              minLines: 5,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                fontFamily: state.fontFamily,
                fontSize: 18,
                height: 1.8,
                fontWeight: block.bold ? FontWeight.w700 : FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: state.t('Write your notes…'),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
