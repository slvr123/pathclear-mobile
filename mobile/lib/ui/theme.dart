import 'package:flutter/material.dart';

const ink = Color(0xff102d2a);
const paper = Color(0xfff1f7f5);
const yellow = Color(0xffd4ef9e);
const green = Color(0xff00695c);

ThemeData companionTheme({bool dark = false, bool highContrast = false}) {
  final onSurface = dark ? const Color(0xfff1f2f5) : const Color(0xff20232b);
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff465bb4),
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? const Color(0xffbdceec) : const Color(0xff334d73),
    onPrimary: dark ? const Color(0xff172a44) : Colors.white,
    surface: dark ? const Color(0xff171c23) : const Color(0xfff7f8fa),
    surfaceContainerLowest: dark ? const Color(0xff222932) : Colors.white,
    onSurface: onSurface,
    onSurfaceVariant: highContrast
        ? onSurface
        : dark
        ? const Color(0xffc7cbd4)
        : const Color(0xff4e545f),
    // High contrast: outline >= 4.5:1 and outlineVariant >= 3:1 on surface and card (ADR 0004).
    outline: !highContrast
        ? null
        : dark
        ? const Color(0xff92929b)
        : const Color(0xff6e6e77),
    outlineVariant: highContrast
        ? (dark ? const Color(0xff647487) : const Color(0xff7e8fa5))
        : dark
        ? const Color(0xff38414c)
        : const Color(0xffe8ebef),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: (dark ? ThemeData.dark() : ThemeData.light()).textTheme
        .copyWith(bodyMedium: const TextStyle(fontSize: 16, height: 1.45))
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 21,
        letterSpacing: -.7,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(56, 58),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: const Size(56, 52),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      // Kept from the old green theme so the fold changes no pixels; the WCAG pass decides its value.
      fillColor: dark ? const Color(0xff213532) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.all(18),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      // High contrast: >= 3:1 against both the bar and the selected icon on it.
      indicatorColor: highContrast
          ? (dark ? const Color(0xff5a7aa0) : const Color(0xff6b97c8))
          : dark
          ? const Color(0xff394d65)
          : const Color(0xffe4ecf5),
      height: 72,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
    ),
  );
}

ThemeData appTheme({bool dark = false}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: green,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? const Color(0xff8bd5c5) : green,
    surface: dark ? const Color(0xff132321) : paper,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: (dark ? ThemeData.dark() : ThemeData.light()).textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          bodyMedium: TextStyle(
            fontSize: 16,
            height: 1.45,
            color: scheme.onSurface,
          ),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(56, 60),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: const Size(56, 56),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xff213532) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.all(18),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: dark ? const Color(0xff28584e) : const Color(0xffc9eadf),
      height: 84,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
    ),
  );
}
