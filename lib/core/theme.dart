import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

/// High-contrast colours: green for Lend (money coming to you), red for
/// Borrow (money you owe).
class AppColors {
  AppColors._();
  static const lend = Color(0xFF1B7F3B);
  static const lendSoft = Color(0xFFE3F4E8);
  static const borrow = Color(0xFFC62828);
  static const borrowSoft = Color(0xFFFCE4E4);
  static const seed = Color(0xFF0B6E4F);
  static const warning = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFFF4E0);

  static Color forDirection(LoanDirection d) => d == LoanDirection.lend ? lend : borrow;
  static Color softForDirection(LoanDirection d) => d == LoanDirection.lend ? lendSoft : borrowSoft;

  /// Positive = receivable (green), negative = payable (red).
  static Color forNet(int paise, ColorScheme scheme) =>
      paise > 0 ? lend : (paise < 0 ? borrow : scheme.onSurfaceVariant);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.seed);
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'NotoSans',
    fontFamilyFallback: const ['NotoSansDevanagari'],
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: scheme.surface,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
