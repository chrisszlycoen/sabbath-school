import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'home.dart';
import 'library.dart';
import 'readers.dart';
import 'settings.dart';
import 'study.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});
  final AppState state;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int selected = 0;
  final visited = <int>{0};
  void select(int index) => setState(() {
    selected = index;
    visited.add(index);
  });
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    const labels = ['Home', 'Bible', 'Hymnal', 'Study', 'Library'];
    const icons = [
      Icons.home_outlined,
      Icons.menu_book_outlined,
      Icons.music_note_outlined,
      Icons.auto_stories_outlined,
      Icons.bookmarks_outlined,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_stories_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'RCA SDA',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: state.t('Choose your language'),
            onPressed: () => chooseLanguage(context, state),
            icon: const Icon(Icons.translate_rounded),
          ),
          IconButton(
            tooltip: state.t('Settings'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SettingsPage(state: state),
              ),
            ),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: IndexedStack(
            index: selected,
            children: [
              for (var i = 0; i < labels.length; i++)
                if (!visited.contains(i))
                  const SizedBox.shrink()
                else
                  switch (i) {
                    0 => HomePage(state: state, onSelect: select),
                    1 => BiblePage(state: state),
                    2 => HymnalPage(state: state),
                    3 => StudyPage(state: state),
                    _ => LibraryPage(state: state),
                  },
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: select,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (var i = 0; i < labels.length; i++)
            NavigationDestination(
              icon: Icon(icons[i]),
              label: state.t(labels[i]),
            ),
        ],
      ),
    );
  }
}
