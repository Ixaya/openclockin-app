/// Tokens de la casa (mismos valores que `web/app/assets/css/tokens.css`):
/// azul #2E4E6A, tinta #121B24, marfil #F5F3EE, papel #FDFCF9. El sitio es
/// cuadrado y sin sombras: aquí igual, radio de 2 px y líneas de 1 px.
library;

import 'package:material_ui/material_ui.dart';

abstract final class Brand {
  static const Color ink = Color(0xFF121B24);
  static const Color ivory = Color(0xFFF5F3EE);
  static const Color blue = Color(0xFF2E4E6A);
  static const Color paper = Color(0xFFFDFCF9);
  static const Color muted = Color(0xFF556069);
  static const Color attention = Color(0xFF7A4A00);
  static const Color rule = Color(0xFFD9D8D2);
  static const Color ruleStrong = Color(0xFF8C8B81);
  static const Color focus = Color(0xFF345F90);
  static const Color ok = Color(0xFF2C5E3F);
  static const Color danger = Color(0xFF8C2B20);

  /// Objetivo táctil mínimo (44 px, WCAG 2.2 AA).
  static const double tapTarget = 44;
  static const double radius = 2;
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Brand.blue,
      primary: Brand.blue,
      surface: Brand.paper,
      onSurface: Brand.ink,
      error: Brand.danger,
    ),
    scaffoldBackgroundColor: Brand.paper,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Brand.ink,
      displayColor: Brand.ink,
      fontFamilyFallback: const ['Roboto', 'Noto Sans'],
    ),
    dividerTheme: const DividerThemeData(color: Brand.rule, thickness: 1, space: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: Brand.paper,
      foregroundColor: Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: Brand.rule, width: 1)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.blue,
        foregroundColor: Brand.ivory,
        minimumSize: const Size.fromHeight(56),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        ),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.blue,
        minimumSize: const Size.fromHeight(Brand.tapTarget),
        side: const BorderSide(color: Brand.ruleStrong, width: 1),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Brand.ivory,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        borderSide: BorderSide(color: Brand.ruleStrong, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        borderSide: BorderSide(color: Brand.ruleStrong, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        borderSide: BorderSide(color: Brand.focus, width: 2),
      ),
      labelStyle: TextStyle(color: Brand.muted),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Brand.ink,
      contentTextStyle: TextStyle(color: Brand.ivory),
      behavior: SnackBarBehavior.floating,
    ),
    cardTheme: const CardThemeData(
      color: Brand.ivory,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Brand.radius)),
        side: BorderSide(color: Brand.rule, width: 1),
      ),
    ),
  );
}
