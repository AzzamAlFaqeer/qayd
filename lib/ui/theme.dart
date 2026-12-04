import 'package:material_ui/material_ui.dart';

class Palette {
  static const teal = Color(0xFF0E6B66);
  static const tealDark = Color(0xFF0A4E4A);
  static const terracotta = Color(0xFFD2693C);
  static const cream = Color(0xFFFAF6EE);
  static const sand = Color(0xFFF1E9D9);
  static const line = Color(0xFFE4DAC6);
  static const ink = Color(0xFF1E2B2A);
  static const muted = Color(0xFF6B7875);
  static const good = Color(0xFF2E8B57);
  static const bad = Color(0xFFC0392B);
  static const warn = Color(0xFFC98A12);
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.teal,
    brightness: b,
    primary: dark ? const Color(0xFF58C2BB) : Palette.teal,
    secondary: Palette.terracotta,
    surface: dark ? const Color(0xFF172325) : Colors.white,
  );
  final bg = dark ? const Color(0xFF0F1819) : Palette.cream;
  final line = dark ? const Color(0xFF2B3C3E) : Palette.line;
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Tajawal',
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    dividerColor: line,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Tajawal',
        fontWeight: FontWeight.w700,
        fontSize: 22,
        color: dark ? Colors.white : Palette.ink,
      ),
      iconTheme: IconThemeData(color: dark ? Colors.white : Palette.ink),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1B2A2C) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: line),
      ),
      labelStyle: TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w500, color: dark ? Colors.white : Palette.ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      backgroundColor: dark ? const Color(0xFF172325) : Colors.white,
      indicatorColor: dark ? const Color(0xFF244245) : const Color(0xFFD6ECE9),
      labelTextStyle: WidgetStatePropertyAll(
        const TextStyle(fontFamily: 'Tajawal', fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: dark ? const Color(0xFF172325) : Colors.white,
      indicatorColor: dark ? const Color(0xFF244245) : const Color(0xFFD6ECE9),
      labelType: NavigationRailLabelType.none,
    ),
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
  );
}
