import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const Color _inkPrimary = Color(0xFF0E6A66);
  static const Color _inkSecondary = Color(0xFF1A84A0);
  static const Color _surface = Color(0xFFF2F6FD);
  static const Color _surfaceCard = Color(0xFFFFFFFF);
  static const Color _success = Color(0xFF24A772);
  static const Color _warning = Color(0xFFF4B400);
  static const Color _error = Color(0xFFE84E58);
  static const Color _warningSurface = Color(0xFFFFF4E5);
  static const EdgeInsets _pagePadding = EdgeInsets.all(16);
  static const double _sectionGap = 12;
  static const double _contentGap = 8;
  static const double _cardRadius = 18;
  static const double _inputRadius = 14;

  static const Color successColor = _success;
  static const Color warningColor = _warning;
  static const Color warningSurfaceColor = _warningSurface;
  static const Color errorColor = _error;
  static const EdgeInsets pagePadding = _pagePadding;
  static const double sectionGap = _sectionGap;
  static const double contentGap = _contentGap;
  static const double cardRadius = _cardRadius;
  static const double inputRadius = _inputRadius;

  static const LinearGradient _pageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFEFF7FF), Color(0xFFF7F3FF), Color(0xFFE8FAF6)],
  );

  static BoxDecoration scaffoldBackground(BuildContext context) {
    return const BoxDecoration(gradient: _pageGradient);
  }

  static ThemeData light() {
    const seed = _inkPrimary;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.onSurface,
        scrolledUnderElevation: 0,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: _surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cardRadius),
        ),
        shadowColor: const Color(0x22000000),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFE),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: BorderSide(
            color: Colors.black.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        labelStyle: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.75),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(120, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(120, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.94),
        indicatorColor: colorScheme.primary.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: colorScheme.primary, size: 24);
          }
          return IconThemeData(
            color: Colors.black.withValues(alpha: 0.5),
            size: 21,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: Color(0xFF0F2A52),
            );
          }
          return const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Color(0xFF677289),
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.94),
        selectedIconTheme: IconThemeData(size: 24, color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(
          size: 21,
          color: Colors.black.withValues(alpha: 0.45),
        ),
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        showUnselectedLabels: true,
      ),
      chipTheme: const ChipThemeData(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
      dividerTheme: const DividerThemeData(
        thickness: 1,
        space: 20,
        color: Color(0xFFE6EAF0),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 4,
      ),
      colorScheme: colorScheme.copyWith(
        primary: _inkPrimary,
        secondary: _inkSecondary,
        surface: _surface,
        error: _error,
        onError: Colors.white,
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
        titleSmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: Color(0xFF1B2430),
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          height: 1.5,
          color: Color(0xFF1B2430),
        ),
      ),
      dividerColor: const Color(0xFFE6EAF0),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: 0.25),
        ),
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) {
            return _inkPrimary;
          }
          return Colors.white;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _inkSecondary,
        circularTrackColor: Color(0xFFE8EDF4),
      ),
    );
  }
}
