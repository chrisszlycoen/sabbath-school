import 'dart:async';
import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../state/ads_controller.dart';
import 'common.dart';
import 'home.dart';
import 'library.dart';
import 'readers.dart';
import 'settings.dart';
import 'study.dart';
import 'page_motion.dart';
import 'source_notice.dart';
import 'help.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});
  final AppState state;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int selected = 0;
  final contentKey = GlobalKey();
  Timer? expiry;
  final pages = PageController();

  @override
  void initState() {
    super.initState();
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
    pages.dispose();
    super.dispose();
  }

  void select(int index) {
    if (index == selected) return;
    AdsController.deactivateAll();
    if ((index - selected).abs() > 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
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
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final content = PageView.builder(
      key: contentKey,
      controller: pages,
      itemCount: labels.length,
      onPageChanged: (index) {
        AdsController.deactivateAll();
        setState(() => selected = index);
      },
      itemBuilder: (context, i) => _KeptPage(
        child: PageFade(
          controller: pages,
          index: i,
          child: TickerMode(
            enabled: selected == i,
            child: switch (i) {
              0 => HomePage(state: state, onSelect: select),
              1 => BiblePage(state: state),
              2 => HymnalPage(state: state),
              3 => StudyPage(state: state),
              _ => LibraryPage(state: state),
            },
          ),
        ),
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
            Flexible(
              child: Text(
                'SabbathLight',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: headingFont(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: state.t('Help & support'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => HelpPage(state: state)),
            ),
            icon: const Icon(Icons.help_outline_rounded),
          ),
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

class _KeptPage extends StatefulWidget {
  const _KeptPage({required this.child});
  final Widget child;
  @override
  State<_KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<_KeptPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
