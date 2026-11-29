import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/rw_material.dart';
import 'state/app_state.dart';
import 'ui/shell.dart';

const burgundy = Color(0xFF7B2836);

class RcaApp extends StatelessWidget {
  const RcaApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final dark = state.appearance == 'dark';
      final paper = dark
          ? const Color(0xFF211B1D)
          : state.appearance == 'sepia'
          ? const Color(0xFFF5EDDD)
          : const Color(0xFFFAF9F7);
      final colors = ColorScheme.fromSeed(
        seedColor: burgundy,
        brightness: dark ? Brightness.dark : Brightness.light,
        surface: paper,
      );
      return MaterialApp(
        title: 'RCA SDA',
        debugShowCheckedModeBanner: false,
        locale: Locale(state.language),
        supportedLocales: languageNames.keys.map(Locale.new).toList(),
        localizationsDelegates: const [
          RwMaterialDelegate(),
          RwCupertinoDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: colors,
          scaffoldBackgroundColor: paper,
          appBarTheme: AppBarTheme(
            backgroundColor: paper,
            surfaceTintColor: Colors.transparent,
            centerTitle: false,
          ),
          cardTheme: CardThemeData(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colors.outlineVariant),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: colors.surfaceContainerLowest,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            contentPadding: const EdgeInsets.all(16),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          iconButtonTheme: IconButtonThemeData(
            style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
        home: HomeShell(state: state),
      );
    },
  );
}
