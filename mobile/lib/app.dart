import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/rw_material.dart';
import 'state/app_state.dart';
import 'ui/shell.dart';
import 'ui/sabbath_welcome.dart';
import 'ui/app_theme.dart';
import 'ui/policy_banner.dart';

class RcaApp extends StatelessWidget {
  const RcaApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      return MaterialApp(
        title: 'SabbathLight',
        debugShowCheckedModeBanner: false,
        navigatorObservers: [adsRouteObserver],
        locale: Locale(state.language),
        supportedLocales: languageNames.keys.map(Locale.new).toList(),
        localizationsDelegates: const [
          RwMaterialDelegate(),
          RwCupertinoDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: appTheme(state.appearance, fontFamily: state.fontFamily),
        home: SabbathWelcome(
          state: state,
          child: HomeShell(state: state),
        ),
      );
    },
  );
}
