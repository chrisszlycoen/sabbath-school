import 'package:flutter/material.dart';

/// Clear whites in daylight, warm sepia paper, and layered plum after dark.
ThemeData appTheme(String appearance, {String? fontFamily}) {
  final dark = appearance == 'dark';
  final sepia = appearance == 'sepia';
  final paper = dark
      ? const Color(0xFF171417)
      : sepia
      ? const Color(0xFFF4EBDC)
      : const Color(0xFFF4F5F8);
  final surface = dark
      ? const Color(0xFF242024)
      : sepia
      ? const Color(0xFFFBF3E6)
      : const Color(0xFFFFFFFF);
  final raised = dark
      ? const Color(0xFF30292E)
      : sepia
      ? const Color(0xFFEFE1CD)
      : const Color(0xFFECEEF3);
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF7B2836),
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: dark ? const Color(0xFFF3B2BA) : const Color(0xFF7B2836),
        onPrimary: dark ? const Color(0xFF40121E) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF482C36)
            : sepia
            ? const Color(0xFFF0DDD2)
            : const Color(0xFFF3E3E8),
        onPrimaryContainer: dark
            ? const Color(0xFFFFDDE1)
            : const Color(0xFF5D202D),
        secondary: dark ? const Color(0xFFE6C9A0) : const Color(0xFF735A3A),
        surface: paper,
        surfaceContainerLowest: paper,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: raised,
        surfaceContainerHighest: raised,
        onSurface: dark ? const Color(0xFFF5EDEB) : const Color(0xFF29242D),
        onSurfaceVariant: dark
            ? const Color(0xFFCABEC2)
            : const Color(0xFF625966),
        outline: dark ? const Color(0xFF786A72) : const Color(0xFFB4A5A6),
        outlineVariant: dark
            ? const Color(0xFF3C3339)
            : sepia
            ? const Color(0xFFE0D1BD)
            : const Color(0xFFDDE0E8),
      );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(24),
    side: dark ? BorderSide.none : BorderSide(color: colors.outlineVariant),
  );
  final input = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide.none,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    extensions: [AppTypography(fontFamily)],
    colorScheme: colors,
    scaffoldBackgroundColor: paper,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 28),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: raised,
      border: input,
      enabledBorder: input,
      focusedBorder: input.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.all(16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        backgroundColor: raised,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      backgroundColor: surface,
      selectedColor: colors.primaryContainer,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      height: 78,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: paper,
      indicatorColor: colors.primaryContainer,
      selectedIconTheme: IconThemeData(color: colors.primary),
      unselectedIconTheme: IconThemeData(color: colors.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        fontFamily: fontFamily ?? 'Roboto',
        fontSize: 12,
        color: colors.primary,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: fontFamily ?? 'Roboto',
        fontSize: 12,
        color: colors.onSurfaceVariant,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: raised,
    ),
  );
}

@immutable
class AppTypography extends ThemeExtension<AppTypography> {
  const AppTypography(this.family);
  final String? family;
  @override
  AppTypography copyWith({String? family}) =>
      AppTypography(family ?? this.family);
  @override
  AppTypography lerp(covariant AppTypography? other, double t) =>
      t < .5 ? this : other ?? this;
}

String headingFont(BuildContext context) =>
    Theme.of(context).extension<AppTypography>()?.family ?? 'serif';
