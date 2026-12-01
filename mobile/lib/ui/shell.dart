import 'dart:async';
import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'home.dart';
import 'library.dart';
import 'readers.dart';
import 'settings.dart';
import 'study.dart';
import 'source_notice.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});
  final AppState state;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int selected = 0;
  final visited = <int>{0};
  final contentKey = GlobalKey();
  Timer? expiry;
  late final AnimationController entrance;

  @override
  void initState() {
    super.initState();
    entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 1,
    );
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(scheduleExpiry);
    scheduleExpiry();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(showSourceNotice(context, widget.state));
    });
  }

  void scheduleExpiry() {
    expiry?.cancel();
    final remaining = widget.state.timeUntilHistoryExpiry;
    if (remaining != null) {
      expiry = Timer(remaining, () => unawaited(widget.state.pruneHistory()));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        widget.state.pruneHistory().then((_) {
          if (mounted) scheduleExpiry();
        }),
      );
      setState(() {});
    } else {
      expiry?.cancel();
    }
  }

  @override
  void dispose() {
    expiry?.cancel();
    widget.state.removeListener(scheduleExpiry);
    WidgetsBinding.instance.removeObserver(this);
    entrance.dispose();
    super.dispose();
  }

  void select(int index) {
    if (index == selected) return;
    setState(() {
      selected = index;
      visited.add(index);
    });
    if (!MediaQuery.disableAnimationsOf(context)) entrance.forward(from: 0);
  }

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
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final content = FadeTransition(
      key: contentKey,
      opacity: entrance.drive(CurveTween(curve: Curves.easeOut)),
      child: IndexedStack(
        index: selected,
        sizing: StackFit.expand,
        children: [
          for (var i = 0; i < labels.length; i++)
            if (!visited.contains(i))
              const SizedBox.shrink()
            else
              TickerMode(
                enabled: selected == i,
                child: switch (i) {
                  0 => HomePage(state: state, onSelect: select),
                  1 => BiblePage(state: state),
                  2 => HymnalPage(state: state),
                  3 => StudyPage(state: state),
                  _ => LibraryPage(state: state),
                },
              ),
        ],
      ),
    );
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
      body: SafeArea(
        top: false,
        bottom: false,
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        selectedIndex: selected,
                        onDestinationSelected: select,
                        labelType: NavigationRailLabelType.all,
                        groupAlignment: -1,
                        destinations: [
                          for (var i = 0; i < labels.length; i++)
                            NavigationRailDestination(
                              icon: Icon(icons[i]),
                              label: Text(state.t(labels[i])),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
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
